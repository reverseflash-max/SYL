// Optional AI: answers from your notes, with receipts.
//
// A model that has read The Lord of the Rings in training knows how it ends,
// and telling it "ignore what you know" does not reliably stop it. So SYL
// does not trust the model to behave. It checks the answer instead:
//
//   1. The model only ever sees what you've put on the map yourself.
//   2. It must answer as sentences, each citing the notes it came from.
//   3. SYL drops every sentence that cites nothing, cites a note it was not
//      given, or names someone or something that its cited notes never name.
//
// What survives is, by construction, a rewording of your own notes.

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'cast.dart';
import 'model.dart';
import 'relations.dart';

class GroundedSentence {
  GroundedSentence(this.text, this.noteIds);
  final String text;
  final List<String> noteIds;
}

class GroundedAnswer {
  GroundedAnswer(this.sentences, this.dropped, this.refs);
  final List<GroundedSentence> sentences;

  /// How many sentences were thrown away because the notes didn't back them.
  final int dropped;

  /// Short ref ("N3") -> note.
  final Map<String, Note> refs;
}

class AiError implements Exception {
  AiError(this.message);
  final String message;
  @override
  String toString() => message;
}

const _system = '''
You help a reader remember a book they are partway through.
You are given their own notes, each with an id like N3.
Answer ONLY from those notes. Treat anything you know about the book from elsewhere as unknown: the reader has not got there yet, and telling them would spoil it.
If the notes do not answer the question, say so in one sentence that cites nothing.
Reply with JSON only, no prose around it:
{"sentences":[{"text":"...","cites":["N1","N4"]}]}
Every sentence that states a fact must cite the note ids it comes from. Keep it short: at most 5 sentences.''';

/// Which notes to send for a question. Notes about the entry first, then the
/// most recent ones, capped so small local models can cope.
List<Note> notesForQuestion(Cast cast, {String? personId, int cap = 60}) {
  final picked = <Note>[];
  // Descriptions and ties count as notes too: they are most of the map.
  final people = [...cast.people]..sort((a, b) =>
      (a.id == personId ? 0 : 1).compareTo(b.id == personId ? 0 : 1));
  for (final p in people) {
    if (p.about.isEmpty) continue;
    picked.add(Note(id: 'about_${p.id}', bookId: p.bookId, chapter: p.chapter, text: '${p.name}: ${p.about}', people: [p.id]));
  }
  for (final t in cast.ties) {
    final a = cast.person(t.tie.a), b = cast.person(t.tie.b);
    if (a == null || b == null || t.now.label == 'seen with') continue;
    if (personId != null && !t.tie.touches(personId)) continue;
    picked.add(Note(id: 'tie_${t.tie.id}', bookId: t.now.bookId, chapter: t.now.chapter, text: tieSentence(t.now.label, a.name, b.name), people: [a.id, b.id]));
  }
  if (picked.length > cap ~/ 2) picked.removeRange(cap ~/ 2, picked.length);
  if (personId != null) picked.addAll(cast.notesOf(personId));
  for (final n in cast.notes.reversed) {
    if (picked.length >= cap) break;
    if (!picked.contains(n)) picked.add(n);
  }
  return picked.take(cap).toList();
}

String buildUserPrompt(Cast cast, List<Note> notes, String question) {
  final b = StringBuffer()
    ..writeln('Book: ${cast.book.title}')
    ..writeln(
        'The reader has reached chapter ${cast.book.chapter}${cast.book.chapters != null ? ' of ${cast.book.chapters}' : ''}.')
    ..writeln()
    ..writeln('Notes:');
  for (var i = 0; i < notes.length; i++) {
    final n = notes[i];
    final bk = cast.lib.book(n.bookId);
    final where = bk != null && bk.id != cast.book.id
        ? '${bk.title}, ch. ${n.chapter}'
        : 'ch. ${n.chapter}';
    b.writeln('N${i + 1} ($where): ${n.text}');
  }
  b
    ..writeln()
    ..writeln('Question: $question');
  return b.toString();
}

/// Words that may start a sentence without being a name.
const _starters = {
  'the', 'a', 'an', 'he', 'she', 'they', 'it', 'his', 'her', 'their', 'its',
  'this', 'that', 'these', 'those', 'there', 'then', 'when', 'after',
  'before', 'later', 'in', 'on', 'at', 'by', 'with', 'from', 'to', 'of',
  'as', 'and', 'but', 'so', 'yes', 'no', 'not', 'nothing', 'none', 'your',
  'you', 'we', 'both', 'one', 'some', 'everyone', 'nobody', 'someone',
  'while', 'during', 'once', 'also', 'still', 'however', 'meanwhile', 'notes',
  'according', 'apparently', 'so far', 'here', 'what', 'who', 'why', 'how',
};

Set<String> _words(String text) => {
      for (final m in RegExp(r"[\p{L}\p{N}'’\-]+", unicode: true).allMatches(text))
        m.group(0)!.toLowerCase().replaceAll(RegExp(r"['’]s$"), '')
    };

/// The check in step 3. Public so it can be tested without a model.
GroundedAnswer verify(String raw, List<Note> notes) {
  final refs = {for (var i = 0; i < notes.length; i++) 'N${i + 1}': notes[i]};

  Map<String, Object?> data;
  try {
    var s = raw.trim();
    final start = s.indexOf('{');
    final end = s.lastIndexOf('}');
    if (start < 0 || end <= start) throw const FormatException();
    s = s.substring(start, end + 1);
    data = (jsonDecode(s) as Map).cast<String, Object?>();
  } catch (_) {
    throw AiError("The model's answer wasn't in the expected shape. "
        'Try again, or try a larger model.');
  }

  final kept = <GroundedSentence>[];
  var dropped = 0;
  for (final item in (data['sentences'] as List?) ?? const []) {
    if (item is! Map) continue;
    final text = (item['text'] as String?)?.trim() ?? '';
    if (text.isEmpty) continue;
    final rawCites = (item['cites'] as List?) ?? const [];
    final cites = <String>[
      for (final c in rawCites)
        if (c is String && refs.containsKey(c.trim().toUpperCase()))
          c.trim().toUpperCase()
    ];
    final invalidCite = rawCites
        .any((c) => c is! String || !refs.containsKey(c.trim().toUpperCase()));
    final names = namesIn(text);
    if (cites.isEmpty) {
      // A sentence with no receipts may only say that the notes don't
      // answer. Anything naming anyone is dropped.
      if (names.isEmpty && !invalidCite && text.length < 140) {
        kept.add(GroundedSentence(text, const []));
      } else {
        dropped++;
      }
      continue;
    }
    if (invalidCite) {
      dropped++;
      continue;
    }
    // Every name in the sentence must be in the notes it cites. A name from
    // anywhere else came from the model's memory of the book: that is how
    // spoilers leak.
    final source = _words(cites.map((c) => refs[c]!.text).join(' '));
    final leaks = names.where((w) => !source.contains(w.toLowerCase()));
    if (leaks.isNotEmpty) {
      dropped++;
      continue;
    }
    kept.add(GroundedSentence(text, cites));
  }
  return GroundedAnswer(kept, dropped, refs);
}

/// Every capitalised word, the first word of a sentence included, unless it
/// is an ordinary word that happens to start the sentence.
List<String> namesIn(String text) {
  final out = <String>[];
  final word = RegExp(r"[\p{L}][\p{L}'’\-]*", unicode: true);
  for (final m in word.allMatches(text)) {
    final w = m.group(0)!.replaceAll(RegExp(r"['’]s$"), '');
    if (w.isEmpty || w[0] == w[0].toLowerCase() || w == 'I') continue;
    var k = m.start - 1;
    while (k >= 0 && text[k] == ' ') {
      k--;
    }
    final sentenceStart = k < 0 || '.!?:;"“(—-'.contains(text[k]);
    if (sentenceStart && _starters.contains(w.toLowerCase())) continue;
    out.add(w);
  }
  return out;
}

Uri chatUri(String base) {
  var b = base.trim();
  if (!b.startsWith('http')) b = 'http://$b';
  while (b.endsWith('/')) {
    b = b.substring(0, b.length - 1);
  }
  if (b.endsWith('/chat/completions')) return Uri.parse(b);
  if (b.endsWith('/v1')) return Uri.parse('$b/chat/completions');
  return Uri.parse('$b/v1/chat/completions');
}

Future<GroundedAnswer> ask(
  Settings s,
  Cast cast,
  String question, {
  String? personId,
  http.Client? client,
}) async {
  final notes = notesForQuestion(cast, personId: personId);
  if (notes.isEmpty) {
    throw AiError('There are no notes to answer from yet.');
  }
  final c = client ?? http.Client();
  try {
    final res = await c
        .post(
          chatUri(s.aiUrl),
          headers: {
            'Content-Type': 'application/json',
            if (s.aiKey.trim().isNotEmpty)
              'Authorization': 'Bearer ${s.aiKey.trim()}',
          },
          body: jsonEncode({
            if (s.aiModel.trim().isNotEmpty) 'model': s.aiModel.trim(),
            'temperature': 0.1,
            'messages': [
              {'role': 'system', 'content': _system},
              {
                'role': 'user',
                'content': buildUserPrompt(cast, notes, question)
              },
            ],
          }),
        )
        .timeout(const Duration(seconds: 90));
    if (res.statusCode != 200) {
      throw AiError('The AI server answered ${res.statusCode}. '
          'Check the address, key and model in Settings.');
    }
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
    final content =
        ((body['choices'] as List).first as Map)['message']['content'] as String;
    return verify(content, notes);
  } on AiError {
    rethrow;
  } catch (e) {
    throw AiError("Couldn't reach the AI server. Check the address in "
        'Settings and that the server is running.');
  } finally {
    if (client == null) c.close();
  }
}

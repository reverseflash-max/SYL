// Optional AI: answers from your notes, with receipts.
//
// A model that has read The Lord of the Rings in training knows how it ends,
// and telling it "ignore what you know" does not reliably stop it. So SYL
// does not trust the model to behave. It checks the answer instead:
//
//   1. The model only ever sees notes the shield lets through (a Lens).
//   2. It must answer as sentences, each citing the notes it came from.
//   3. SYL drops every sentence that cites nothing, cites a note it was not
//      given, or names someone or something that its cited notes never name.
//
// What survives is, by construction, a rewording of your own notes.

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'model.dart';
import 'shield.dart';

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
List<Note> notesForQuestion(Lens lens, {String? entryId, int cap = 60}) {
  final picked = <Note>[];
  if (entryId != null) picked.addAll(lens.view(entryId)?.notes ?? const []);
  for (final n in lens.visibleNotes.reversed) {
    if (picked.length >= cap) break;
    if (!picked.contains(n)) picked.add(n);
  }
  if (picked.length > cap) return picked.sublist(picked.length - cap);
  return picked;
}

String buildUserPrompt(Lens lens, List<Note> notes, String question) {
  final b = StringBuffer()
    ..writeln('Book: ${lens.book.title}')
    ..writeln(
        'The reader has reached chapter ${lens.book.ribbon}${lens.book.chapters != null ? ' of ${lens.book.chapters}' : ''}.')
    ..writeln()
    ..writeln('Notes:');
  for (var i = 0; i < notes.length; i++) {
    final n = notes[i];
    final bk = lens.worldBooks[n.bookId];
    final where = bk != null && bk.id != lens.book.id
        ? '${bk.title}, ch. ${n.chapter}'
        : 'ch. ${n.chapter}';
    b.writeln('N${i + 1} ($where): ${n.text}');
  }
  b
    ..writeln()
    ..writeln('Question: $question');
  return b.toString();
}

final _properNoun = RegExp(r"(?<![\p{L}])(\p{Lu}[\p{L}'’\-]+)", unicode: true);

/// The check in step 3. Public so it can be tested without a model.
GroundedAnswer verify(String raw, List<Note> notes, Lens lens) {
  final refs = {for (var i = 0; i < notes.length; i++) 'N${i + 1}': notes[i]};
  final known = <String>{};
  for (final v in lens.entries) {
    for (final n in v.entry.allNames) {
      known.addAll(n.toLowerCase().split(RegExp(r'\s+')));
    }
  }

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
    final cites = [
      for (final c in (item['cites'] as List?) ?? const [])
        if (c is String && refs.containsKey(c.trim().toUpperCase()))
          c.trim().toUpperCase()
    ];
    final invalidCite = ((item['cites'] as List?) ?? const [])
        .any((c) => c is! String || !refs.containsKey(c.trim().toUpperCase()));
    if (cites.isEmpty) {
      // A sentence with no receipts is allowed only if it states nothing:
      // "Your notes don't say." Anything naming a name is dropped.
      final names = _namesIn(text);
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
    final source = cites.map((c) => refs[c]!.text.toLowerCase()).join(' ');
    final leaks = _namesIn(text)
        .where((w) => !source.contains(w.toLowerCase()) &&
            !known.contains(w.toLowerCase()))
        .toList();
    // A name the cited notes never mention, that isn't even in your Codex,
    // came from the model's memory of the book. That is how spoilers leak.
    if (leaks.isNotEmpty) {
      dropped++;
      continue;
    }
    kept.add(GroundedSentence(text, cites));
  }
  return GroundedAnswer(kept, dropped, refs);
}

/// Capitalised words that are not just starting a sentence.
List<String> _namesIn(String text) {
  final out = <String>[];
  for (final m in _properNoun.allMatches(text)) {
    var k = m.start - 1;
    while (k >= 0 && text[k] == ' ') {
      k--;
    }
    final sentenceStart = k < 0 || '.!?:;"“('.contains(text[k]);
    final w = m.group(1)!;
    if (sentenceStart) continue;
    if (w == 'I' || w.length < 2) continue;
    out.add(w.replaceAll(RegExp(r"['’]s$"), ''));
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
  Lens lens,
  String question, {
  String? entryId,
  http.Client? client,
}) async {
  final notes = notesForQuestion(lens, entryId: entryId);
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
                'content': buildUserPrompt(lens, notes, question)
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
    return verify(content, notes, lens);
  } on AiError {
    rethrow;
  } catch (e) {
    throw AiError("Couldn't reach the AI server. Check the address in "
        'Settings and that the server is running.');
  } finally {
    if (client == null) c.close();
  }
}

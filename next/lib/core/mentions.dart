// Finding names in notes.
//
// Links between notes and Codex entries are never stored. They are found in
// the text every time, so fixing a typo or adding an alias relinks
// everything at once and nothing can go stale.

import 'model.dart';

class Mention {
  const Mention(this.start, this.end, this.entryId);
  final int start;
  final int end;
  final String entryId;
}

/// A piece of a note's text, either plain or a link to an entry.
class Segment {
  const Segment(this.text, [this.entryId]);
  final String text;
  final String? entryId;
}

const _titles = {
  'lord', 'lady', 'king', 'queen', 'sir', 'mr', 'mrs', 'ms', 'master',
  'mistress', 'the', 'captain', 'prince', 'princess', 'uncle', 'aunt', 'old',
  'young', 'saint', 'st', 'father', 'mother', 'dr', 'doctor', 'brother',
  'sister', 'lieutenant', 'general', 'high', 'great', 'little', 'big',
};

/// Words that start sentences or are capitalised for other reasons. Never
/// offered as new names.
const _notNames = {
  'i', 'a', 'an', 'the', 'he', 'she', 'it', 'they', 'we', 'you', 'his', 'her',
  'their', 'its', 'our', 'my', 'this', 'that', 'these', 'those', 'there',
  'then', 'when', 'where', 'what', 'who', 'why', 'how', 'and', 'but', 'or',
  'so', 'if', 'in', 'on', 'at', 'to', 'of', 'for', 'with', 'from', 'by', 'as',
  'after', 'before', 'later', 'now', 'still', 'also', 'not', 'no', 'yes',
  'chapter', 'ch', 'book', 'part', 'maybe', 'apparently', 'turns', 'finally',
  'meanwhile', 'everyone', 'nobody', 'someone', 'wow', 'oh', 'ok', 'okay',
  'is', 'was', 'are', 'were', 'has', 'had', 'did', 'does', 'do', 'can',
  'could', 'would', 'should', 'will', 'just', 'only', 'even', 'very', 'all',
  'some', 'one', 'two', 'three', 'first', 'last', 'next', 'once', 'again',
  'while', 'until', 'because', 'since', 'though', 'although', 'both',
  'either', 'neither', 'each', 'every', 'many', 'most', 'much', 'more', 'less',
  'note', 'idea', 'theory', 'guess', 'wait', 'huh', 'hmm', 'here', 'like',
};

/// A first name that may stand in for the full name of a person,
/// "Frodo" for "Frodo Baggins". Titles ("Lord", "King") never count.
String? firstNameAlias(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'));
  if (words.length < 2) return null;
  final first = words.first;
  if (first.length < 3) return null;
  if (_titles.contains(first.toLowerCase().replaceAll('.', ''))) return null;
  return first;
}

final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

class NameMatcher {
  NameMatcher(Iterable<Entry> entries) {
    final map = <String, String>{};
    for (final e in entries) {
      for (final n in e.allNames) {
        final name = n.trim();
        if (name.length < 2) continue;
        map.putIfAbsent(name, () => e.id);
      }
    }
    _byName = map;
    if (map.isEmpty) {
      _re = null;
      return;
    }
    final names = map.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final alternation = names.map(RegExp.escape).join('|');
    _re = RegExp(
      '(?<![\\p{L}\\p{N}])($alternation)(?:[\'’]s)?(?![\\p{L}\\p{N}])',
      unicode: true,
    );
  }

  late final Map<String, String> _byName;
  late final RegExp? _re;

  List<Mention> find(String text) {
    final re = _re;
    if (re == null) return const [];
    return [
      for (final m in re.allMatches(text))
        Mention(m.start, m.start + m.group(1)!.length, _byName[m.group(1)!]!)
    ];
  }

  Set<String> idsIn(String text) => {for (final m in find(text)) m.entryId};

  List<Segment> segments(String text) {
    final out = <Segment>[];
    var at = 0;
    for (final m in find(text)) {
      if (m.start > at) out.add(Segment(text.substring(at, m.start)));
      out.add(Segment(text.substring(m.start, m.end), m.entryId));
      at = m.end;
    }
    if (at < text.length) out.add(Segment(text.substring(at)));
    return out;
  }
}

/// "@Tom Bombadil sings" -> names written with an @ in front: Tom Bombadil.
/// "@[the Witch-king]" keeps everything inside the brackets.
List<String> explicitNames(String text) {
  final out = <String>[];
  for (final m in RegExp(r'@\[([^\]]+)\]').allMatches(text)) {
    out.add(m.group(1)!.trim());
  }
  final word = RegExp(
      r"@((?:\p{Lu}[\p{L}\p{N}'’\-]*)(?:\s+(?:of\s+|the\s+|de\s+|van\s+)?\p{Lu}[\p{L}\p{N}'’\-]*)*)",
      unicode: true);
  for (final m in word.allMatches(text)) {
    out.add(m.group(1)!.trim());
  }
  return out.where((n) => n.isNotEmpty).toSet().toList();
}

/// The note as it should be stored: "@[Tom]" and "@Tom" become "Tom".
String stripMarkers(String text) => text
    .replaceAllMapped(RegExp(r'@\[([^\]]+)\]'), (m) => m.group(1)!)
    .replaceAllMapped(RegExp(r'@(?=\p{Lu})', unicode: true), (_) => '');

/// Capitalised words that look like names nobody has filed yet.
/// Used to offer "New here? Strider, Bree" after a note is saved.
List<String> unknownNames(String text, NameMatcher known, {int limit = 4}) {
  final covered = List<bool>.filled(text.length, false);
  for (final m in known.find(text)) {
    for (var i = m.start; i < m.end; i++) {
      covered[i] = true;
    }
  }
  final token = RegExp(r"[\p{L}][\p{L}\p{N}'’\-]*", unicode: true);
  final found = <String>[];
  final tokens = token.allMatches(text).toList();
  var i = 0;
  while (i < tokens.length) {
    final t = tokens[i];
    final w = t.group(0)!;
    final isCap = w[0] != w[0].toLowerCase() && w[0] == w[0].toUpperCase();
    if (!isCap || covered[t.start]) {
      i++;
      continue;
    }
    // Collect a run like "Tom Bombadil" or "Minas of the Tirith".
    var j = i;
    var end = t.end;
    while (j + 1 < tokens.length) {
      final next = tokens[j + 1];
      final gap = text.substring(end, next.start);
      if (gap.trim().isNotEmpty) break;
      final nw = next.group(0)!;
      final nCap =
          nw[0] != nw[0].toLowerCase() && nw[0] == nw[0].toUpperCase();
      if (!nCap || covered[next.start]) break;
      j++;
      end = next.end;
    }
    var run = text.substring(t.start, end).replaceAll(RegExp(r"['’]s$"), '');
    final words = run.split(RegExp(r'\s+'));
    // Drop leading words that are only capitalised because a sentence
    // starts there ("When Strider" -> "Strider").
    while (words.isNotEmpty && _notNames.contains(words.first.toLowerCase())) {
      words.removeAt(0);
    }
    run = words.join(' ');
    final atSentenceStart = _sentenceStart(text, t.start);
    final single = words.length == 1;
    if (run.length >= 2 &&
        !(single && _notNames.contains(run.toLowerCase())) &&
        !(single && atSentenceStart && words.length == run.split(' ').length &&
            _likelyOrdinaryWord(run)) &&
        !found.contains(run)) {
      found.add(run);
    }
    i = j + 1;
    if (found.length >= limit) break;
  }
  return found;
}

bool _sentenceStart(String text, int at) {
  var k = at - 1;
  while (k >= 0 && text[k].trim().isEmpty) {
    k--;
  }
  if (k < 0) return true;
  return '.!?:;"“'.contains(text[k]);
}

/// At the start of a sentence a capital means nothing. Without a dictionary
/// we only trust it when the word does not look like an everyday English
/// word ending (-ing, -ed, -ly ...).
bool _likelyOrdinaryWord(String w) {
  final l = w.toLowerCase();
  return l.endsWith('ing') ||
      l.endsWith('ed') ||
      l.endsWith('ly') ||
      l.endsWith('ness') ||
      l.endsWith('tion') ||
      l.length <= 3;
}

bool hasLetter(String s) => _letter.hasMatch(s);

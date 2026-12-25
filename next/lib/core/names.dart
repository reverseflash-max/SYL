// Finds the people in real prose: a photographed page, a shared passage, or
// the book itself, one chapter at a time.
//
// It works from how English uses capitals. A name is a word that keeps its
// capital in the middle of a sentence and doesn't turn up in lower case
// elsewhere. Who is a person and who is a place comes from the company the
// name keeps: people say things and have things, places are gone to.

import 'words.dart';

class Candidate {
  Candidate(this.name);
  String name;
  int count = 0;
  int personish = 0;
  int placeish = 0;

  /// The first sentence they turn up in.
  String snippet = '';
  bool get isPlace => placeish > personish && placeish * 3 >= count;

  Map<String, Object?> toJson() =>
      {'n': name, 'c': count, 'p': personish, 'l': placeish, 's': snippet};
  static Candidate fromJson(Map<String, Object?> j) => Candidate(j['n'] as String)
    ..count = (j['c'] as num).toInt()
    ..personish = (j['p'] as num).toInt()
    ..placeish = (j['l'] as num).toInt()
    ..snippet = (j['s'] as String?) ?? '';
}

class Scan {
  final Map<String, Candidate> names = {};

  /// "A\nB" (sorted) -> paragraphs they share.
  final Map<String, int> together = {};

  Map<String, Object?> toJson() =>
      {'names': [for (final c in names.values) c.toJson()], 'together': together};
  static Scan fromJson(Map<String, Object?> j) {
    final s = Scan();
    for (final c in (j['names'] as List)) {
      final x = Candidate.fromJson((c as Map).cast<String, Object?>());
      s.names[x.name] = x;
    }
    for (final e in (j['together'] as Map).entries) {
      s.together[e.key as String] = (e.value as num).toInt();
    }
    return s;
  }
}

const honorifics = {
  'mr', 'mrs', 'ms', 'miss', 'dr', 'sir', 'lady', 'lord', 'captain', 'colonel', 'king',
  'queen', 'prince', 'princess', 'professor', 'uncle', 'aunt', 'master', 'madame', 'major',
  'general', 'count', 'countess', 'baron', 'duke', 'duchess', 'father', 'mother', 'brother',
  'sister', 'inspector', 'sergeant', 'judge', 'monsieur', 'don', 'young', 'old',
};

const _never = {
  'god', 'lord', 'english', 'french', 'german', 'american', 'british', 'christian',
  'european', 'bible', 'chapter', 'book', 'part', 'gutenberg', 'project', 'copyright',
  'kindle', 'page', 'isbn', 'contents', 'christ', 'latin', 'greek', 'roman', 'spanish',
  'italian', 'russian', 'chinese', 'indian', 'african', 'jesus', 'prologue', 'epilogue', 'heaven', 'christmas', 'easter', 'irish', 'scottish',
  'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday',
  'january', 'february', 'march', 'april', 'june', 'july', 'august', 'september',
  'october', 'november', 'december', 'michaelmas',
};

final _run = RegExp(
    r"(?:(?:Mr|Mrs|Ms|Dr|St)\.\s+)?\p{Lu}[\p{L}\-]*(?:['’]\p{Lu}[\p{L}]+)?"
    r"(?:\s+(?:(?:of|de|du|van|von|la|the|of\s+the)\s+)?\p{Lu}[\p{L}\-]*(?:['’]\p{Lu}[\p{L}]+)?){0,3}",
    unicode: true);

const _speech =
    'said|says|asked|replied|cried|answered|whispered|shouted|muttered|added|exclaimed|continued|returned|observed|told|thought|smiled|nodded|laughed|sighed|looked|turned|shook|frowned|shrugged|grinned|stood|sat|knew|felt|wanted';
final _speechAfter = RegExp('^[,]?\\s+(?:\\w+ly\\s+)?(?:$_speech|was|had|is|has|could|would|did)\\b');
final _speechBefore = RegExp('(?:$_speech)\\s+\$');
final _placeBefore = RegExp(r'\b(?:in|at|from|to|near|into|towards?|through|of|reach(?:ed)?|leave|left|entered)\s+(?:the\s+)?$');
final _strongPlace = RegExp(r'\b(?:in|at|near|into|towards?|through|reached|entered|visit(?:ed)?)\s+(?:the\s+)?$');

/// Words seen in lower case, and words seen capitalised in mid-sentence,
/// over a whole book. Feeding the finder these makes it far surer, and gives
/// nothing away: only what's in the chapters you've read is ever shown.
class Habits {
  Habits();
  Habits.of(String text) {
    learn(text);
  }
  final lower = <String, int>{};
  final midCaps = <String, int>{};

  void learn(String text) {
    text = text.replaceAll(RegExp('--+|—|–'), ' , ');
    for (final m in RegExp(r"(?<![\p{L}'’])\p{Ll}[\p{L}\-]+", unicode: true).allMatches(text)) {
      final w = m.group(0)!;
      lower[w] = (lower[w] ?? 0) + 1;
    }
    for (final m in RegExp(r"(?<=[\p{Ll},]\s)\p{Lu}[\p{L}\-]*", unicode: true).allMatches(text)) {
      final w = m.group(0)!;
      midCaps[w] = (midCaps[w] ?? 0) + 1;
    }
  }
}

String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').replaceAll('_', '').trim();

Scan scanText(String text, {Habits? habits}) {
  final h = habits ?? Habits.of(text);
  final out = Scan();
  text = text.replaceAll(RegExp('--+|—|–'), ' , ');
  for (var para in text.split(RegExp(r'\n\s*\n'))) {
    para = para.replaceAll('_', '');
    // A shouted line ("KELSIER") carries no capitals to go on.
    final letters = para.replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');
    if (letters.length > 12 && letters == letters.toUpperCase()) continue;
    final here = <String>{};
    for (final m in _run.allMatches(para)) {
      var words = _clean(m.group(0)!).split(' ');
      var start = m.start;
      final before0 = para.substring(0, start);
      final trimmed = before0.trimRight();
      final sentenceStart =
          trimmed.isEmpty || RegExp('[.!?:"“”\'‘—-]\$').hasMatch(trimmed);

      bool ordinary(String w) {
        final l = w.toLowerCase().replaceAll('.', '');
        if (l.length < 2 || _never.contains(l)) return true;
        final low = h.lower[l] ?? 0, caps = h.midCaps[w] ?? 0;
        if (low > 0 && low >= caps) return true;
        return commonWords.contains(l) && caps < 2;
      }

      // Trim ordinary words off both ends: "When Darcy", "Strider The".
      while (words.isNotEmpty) {
        final l = words.first.toLowerCase().replaceAll('.', '');
        if (words.length > 1 && honorifics.contains(l) && !(sentenceStart && (l == 'old' || l == 'young'))) break;
        if (!ordinary(words.first)) break;
        start += words.first.length + 1;
        words = words.sublist(1);
      }
      while (words.isNotEmpty &&
          (ordinary(words.last) || {'of', 'the', 'de', 'la'}.contains(words.last))) {
        if (words.length > 1 && !words.last.contains(RegExp(r'^\p{Ll}', unicode: true)) &&
            (h.midCaps[words.last] ?? 0) > (h.lower[words.last.toLowerCase()] ?? 0)) {
          break;
        }
        words = words.sublist(0, words.length - 1);
      }
      if (words.isEmpty) continue;
      if (words.length == 1 && honorifics.contains(words.first.toLowerCase().replaceAll('.', ''))) continue;
      final name = words.join(' ');
      if (name.length < 2 || name == name.toUpperCase() && name.length < 3) continue;
      if (sentenceStart && words.length == 1 && habits != null && (h.midCaps[name] ?? 0) == 0) continue;

      final c = out.names.putIfAbsent(name, () => Candidate(name));
      c.count++;
      here.add(name);
      final before = para.substring(0, start.clamp(0, para.length));
      final after = para.substring(m.end.clamp(0, para.length));
      final titled = words.length > 1 && honorifics.contains(words.first.toLowerCase().replaceAll('.', ''));
      if (titled || _speechAfter.hasMatch(after) || _speechBefore.hasMatch(before)) c.personish += titled ? 2 : 1;
      if (_placeBefore.hasMatch(before) && !titled) c.placeish += _strongPlace.hasMatch(before) ? 2 : 1;
      if (c.snippet.isEmpty) c.snippet = _sentenceAt(para, start);
    }
    final l = here.toList()..sort();
    if (l.length > 1 && l.length < 9) {
      for (var i = 0; i < l.length; i++) {
        for (var j = i + 1; j < l.length; j++) {
          final k = '${l[i]}\n${l[j]}';
          out.together[k] = (out.together[k] ?? 0) + 1;
        }
      }
    }
  }
  return out;
}

String _sentenceAt(String para, int at) {
  final p = para;
  var s = at.clamp(0, p.length), e = s;
  bool stop(int i) =>
      '.!?'.contains(p[i]) && !RegExp(r'\b(?:Mr|Mrs|Ms|Dr|St)$').hasMatch(p.substring(0, i));
  while (s > 0 && !stop(s - 1)) {
    s--;
  }
  while (e < p.length && !stop(e)) {
    e++;
  }
  var t = _clean(p.substring(s, e < p.length ? e + 1 : e));
  t = t.replaceAll(RegExp(r'^["”’\s]+'), '');
  if (t.length > 150) {
    final rel = (at - s).clamp(0, t.length);
    final from = rel > 90 ? t.indexOf(' ', rel - 60) + 1 : 0;
    var cut = t.substring(from);
    if (cut.length > 150) cut = '${cut.substring(0, cut.lastIndexOf(' ', 145))}…';
    t = from > 0 ? '…$cut' : cut;
  }
  return t;
}

/// One person, under all the names a text used for them.
class Found {
  Found(this.name);
  String name;
  final Set<String> alsoCalled = {};
  int count = 0;
  bool isPlace = false;
  String snippet = '';
  final Map<String, int> with_ = {};
}

String _bare(String n) => n
    .split(' ')
    .where((w) => !honorifics.contains(w.toLowerCase().replaceAll('.', '')))
    .join(' ');

bool _hasTitle(String n) =>
    n.contains(' ') && honorifics.contains(n.split(' ').first.toLowerCase().replaceAll('.', ''));

/// Joins "Elizabeth", "Elizabeth Bennet" and "Miss Elizabeth" into one, but
/// keeps "Mr. Bennet" and "Mrs. Bennet" apart. When a short form could be two
/// people it is left on its own.
List<Found> gather(Iterable<Scan> scans) {
  final all = <String, Candidate>{};
  final together = <String, int>{};
  for (final s in scans) {
    for (final c in s.names.values) {
      final m = all.putIfAbsent(c.name, () => Candidate(c.name)..snippet = c.snippet);
      m.count += c.count;
      m.personish += c.personish;
      m.placeish += c.placeish;
    }
    s.together.forEach((k, v) => together[k] = (together[k] ?? 0) + v);
  }
  final full = all.keys.toList();
  // "Miss Alice" said once doesn't rename Alice.
  bool weighty(String long, String short) =>
      all[long]!.count * 20 >= all[short]!.count;
  final home = <String, String>{};
  for (final n in full) {
    final bare = _bare(n);
    final titled = _hasTitle(n);
    final bareWords = bare.split(' ');
    String? target;
    if (titled) {
      // "Mr. Darcy" with a plain "Darcy" about, and no other titled Darcy.
      final rivals = full.where((o) => o != n && _hasTitle(o) && _bare(o) == bare).toList();
      if (rivals.isEmpty && bareWords.length == 1) {
        final owners = full.where((o) => !_hasTitle(o) && o.split(' ').length > 1 && o.split(' ').contains(bare)).toList();
        if (owners.length == 1 && owners.first.split(' ').first == bare) target = owners.first;
      } else if (bareWords.length > 1 && all.containsKey(bare)) {
        target = bare;
      }
      if (target == null && rivals.isEmpty && all.containsKey(bare) && !weighty(n, bare)) target = bare;
    } else if (bareWords.length == 1) {
      final longer = full.where((o) => o != n && !_hasTitle(o) && o.split(' ').length > 1 && o.split(' ').contains(n) && weighty(o, n)).toList();
      final titledOnes = full.where((o) => _hasTitle(o) && _bare(o) == n && weighty(o, n)).toList();
      final firsts = longer.where((o) => o.split(' ').first == n).toList();
      if (firsts.length == 1) {
        target = firsts.first;
      } else if (firsts.isEmpty && titledOnes.length == 1) {
        target = titledOnes.first;
      } else if (firsts.isEmpty && titledOnes.length > 1) {
        titledOnes.sort((a, b) => all[b]!.count.compareTo(all[a]!.count));
        final men = titledOnes.where((o) => !RegExp(r'^(?:Mrs|Miss|Ms|Lady)').hasMatch(o)).toList();
        target = men.isNotEmpty ? men.first : titledOnes.first;
      } else if (firsts.isEmpty && longer.length == 1 && titledOnes.isEmpty) {
        target = longer.first;
      }
    }
    if (target != null) home[n] = target;
  }
  String root(String n) {
    var r = n;
    for (var i = 0; i < 5 && home[r] != null && home[r] != r; i++) {
      r = home[r]!;
    }
    return r;
  }

  final out = <String, Found>{};
  for (final n in full) {
    final r = root(n);
    final f = out.putIfAbsent(r, () => Found(r));
    final c = all[n]!;
    f.count += c.count;
    if (n != r) f.alsoCalled.add(n);
    if (f.snippet.isEmpty || n == r) f.snippet = c.snippet.isEmpty ? f.snippet : c.snippet;
  }
  for (final f in out.values) {
    var p = 0, l = 0;
    for (final n in {f.name, ...f.alsoCalled}) {
      p += all[n]!.personish;
      l += all[n]!.placeish;
    }
    f.isPlace = l > p && l * 3 >= f.count;
  }
  together.forEach((k, v) {
    final ab = k.split('\n');
    final a = root(ab[0]), b = root(ab[1]);
    if (a == b) return;
    out[a]!.with_[b] = (out[a]!.with_[b] ?? 0) + v;
    out[b]!.with_[a] = (out[b]!.with_[a] ?? 0) + v;
  });
  return out.values.toList()..sort((a, b) => b.count.compareTo(a.count));
}

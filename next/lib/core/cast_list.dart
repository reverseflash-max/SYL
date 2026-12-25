// A list of characters someone already wrote down: a table from a
// spreadsheet, the cast from the front of a play, notes from a chat. Every
// line ends up as a person, a connection, a fact about the book, or in
// [CastList.unread], so nothing is dropped without saying so.

import 'dart:convert';

import 'words.dart';

class ListedPerson {
  ListedPerson(this.name, {this.group = '', this.about = '', this.chapter});
  final String name;
  String group, about;

  /// Null when the list doesn't say.
  int? chapter;
}

class ListedTie {
  ListedTie(this.a, this.b, this.label);
  final String a, b, label;
}

class CastList {
  String title = '', author = '';
  int? chapters;
  final people = <ListedPerson>[];
  final ties = <ListedTie>[];

  /// Lines that looked like part of the list but made no sense.
  final unread = <String>[];

  /// People who only turned up in the connections.
  final onlyInTies = <String>[];

  Set<String> get groups => {for (final p in people) if (p.group.isNotEmpty) p.group};
  int get lastChapter => people.fold(0, (n, p) => (p.chapter ?? 0) > n ? p.chapter! : n);

  /// Enough of a list to offer it unasked, when a file or a message is opened.
  bool get convincing => people.length >= 3 && _sure && unread.length * 4 <= people.length + ties.length;
  bool _sure = false;
}

enum _Col { name, group, chapter, about, a, b, label, skip }

enum _Part { top, people, ties }

final _bookKey = RegExp(r'^(book|title|novel|series|story)$');
final _authorKey = RegExp(r'^(author|by|written by)$');
final _chaptersKey = RegExp(r'^(chapters?|number of chapters|total chapters|chapter count)$');
final _noteKey = RegExp(r'^(notes?|source|version|date|spoilers?|key|legend|total|people total|count)$');
final _peopleHead = RegExp(
    r'^(the )?(main |full |minor |other |supporting )?(people|characters?|cast|cast list|cast of characters|character list|list of characters|dramatis person(?:ae|æ)|who.s who|names)$');
final _tiesHead = RegExp(r'^(the )?(connections?|relationships?|relations?|links?|ties|how they are connected|who knows who|who.s connected)$');
final _chapterCell = RegExp(r'^(?:(?:first )?(?:chapters?|chap|ch|c)\.?\s*)?#?(\d{1,4})$', caseSensitive: false);
final _chapterIn = RegExp(r'[\s,;(\[|–—-]*\b(?:first (?:seen|met|appears) in |from |since |in )?(?:chapter|chap|ch)\.?\s*(\d{1,4})\b[)\]]?', caseSensitive: false);

String _clean(String s) => s
    .replaceAll(RegExp(r'\*\*|__|`'), '')
    .replaceFirst(RegExp(r'^\s*(?:[-*•‣◦·+]|\d{1,3}[.)])\s+'), '')
    .trim();
String _plain(String s) => _clean(s).toLowerCase().replaceAll(RegExp(r'[#:=*_\s]+$|^[#=\s*_]+'), '').trim();

_Col? _column(String cell) {
  final c = _plain(cell);
  if (RegExp(r'^(name|full name|names|character|characters|character name|person|people|who)$').hasMatch(c)) return _Col.name;
  if (RegExp(r'^(group|groups|faction|house|family|clan|team|side|crew|belongs (?:with|to)|affiliation|allegiance|organi[sz]ation|location|place)$').hasMatch(c)) {
    return _Col.group;
  }
  if (RegExp(r'\b(chapter|chap|ch|appears|appearance|first seen|introduced|first met|met)\b').hasMatch(c) && c.length < 30) return _Col.chapter;
  if (RegExp(r'^(one[- ]line|about|description|details?|notes?|bio|role|summary|what|info|who (?:they|he|she) (?:are|is)|one[- ]liner|traits?|job|occupation)$').hasMatch(c)) {
    return _Col.about;
  }
  return null;
}

_Col? _tieColumn(String cell) {
  final c = _plain(cell);
  if (RegExp(r'^(from|person a|person 1|a|character 1|character a|source|first|who|name|name 1)$').hasMatch(c)) return _Col.a;
  if (RegExp(r'^(to|person b|person 2|b|character 2|character b|target|second|whom|with|other|connected to|name 2)$').hasMatch(c)) return _Col.b;
  if (RegExp(r'^(relationship|relation|connection|label|type|how|link|tie|description|notes?)$').hasMatch(c)) return _Col.label;
  return null;
}

/// Splits on [by], minding quotes the way a spreadsheet writes them.
List<String> _cells(String line, String by) {
  final out = <String>[];
  final now = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"' && (quoted || now.toString().trim().isEmpty)) {
      if (quoted && i + 1 < line.length && line[i + 1] == '"') {
        now.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (ch == by && !quoted) {
      out.add(_clean(now.toString()));
      now.clear();
    } else {
      now.write(ch);
    }
  }
  out.add(_clean(now.toString()));
  if (by == '|') {
    // Markdown tables have a bar at both ends too.
    if (line.trimLeft().startsWith('|')) out.removeAt(0);
    if (line.trimRight().endsWith('|') && out.isNotEmpty) out.removeLast();
  }
  return out;
}

/// Names are kept as they were written, minus stray punctuation.
String _name(String s) => _clean(s).replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[@"“”]+|["“”,;:]+$'), '').trim();

CastList readCastList(String source) {
  final list = CastList();
  final lines = const LineSplitter().convert(source.replaceAll('\u0000', '').replaceFirst('\uFEFF', '').replaceAll('\u00A0', ' '));
  var part = _Part.top, sawPeople = false, sawTies = false;
  String? by;
  List<_Col>? cols;
  var heading = '';
  String? first;
  final rows = <({List<String> cells, List<_Col>? cols, String heading, String raw})>[];
  final tieLines = <({String raw, List<String>? cells, List<_Col>? cols})>[];

  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    // Rules drawn under a heading, or between the rows of a table.
    if (RegExp(r'^[\s|:=+*_~-]+$').hasMatch(line)) continue;
    final plain = _plain(line);

    final head = !line.contains('|') && !line.contains('\t') && plain.length < 60;
    final counted = plain.replaceFirst(RegExp(r'\s*\(?\d+( total| people)?\)?$'), '');
    if (head && _peopleHead.hasMatch(counted)) {
      part = _Part.people;
      sawPeople = true;
      by = null;
      cols = null;
      heading = '';
      continue;
    }
    if (head && _tiesHead.hasMatch(counted)) {
      part = _Part.ties;
      sawTies = true;
      by = null;
      cols = null;
      continue;
    }

    if (part != _Part.ties) {
      final kv = RegExp(r'^#*\s*([A-Za-z ]{2,24}?)\s*[:=]\s*(.*)$').firstMatch(_clean(line));
      if (kv != null && _noteKey.hasMatch(kv[1]!.toLowerCase().trim())) continue;
      if (kv != null && rows.isEmpty) {
        final k = kv[1]!.toLowerCase().trim(), v = kv[2]!.trim();
        if (_bookKey.hasMatch(k) && v.isNotEmpty) {
          list.title = v.replaceAll(RegExp(r'^["“]|["”]$'), '');
          continue;
        }
        if (_authorKey.hasMatch(k)) {
          list.author = v;
          continue;
        }
        if (_chaptersKey.hasMatch(k) && RegExp(r'^\d+').hasMatch(v)) {
          list.chapters = int.tryParse(RegExp(r'^\d+').stringMatch(v)!);
          continue;
        }
      }
    }

    // A row of column names says how the rest is laid out.
    final marks = by != null ? [by] : ['|', '\t', ';', ','];
    var isHeader = false;
    for (final d in marks) {
      if (!line.contains(d)) continue;
      final cells = _cells(line, d);
      final named = [for (final c in cells) _column(c)], tied = [for (final c in cells) _tieColumn(c)];
      final forTies = tied.contains(_Col.a) && tied.contains(_Col.b) && tied.every((c) => c != null);
      if (forTies && (part != _Part.people || !named.contains(_Col.name))) {
        part = _Part.ties;
        sawTies = true;
        by = d;
        cols = [for (final c in tied) c ?? _Col.skip];
        isHeader = true;
      } else if (named.contains(_Col.name) && named.whereType<_Col>().length >= 2) {
        part = _Part.people;
        sawPeople = list._sure = true;
        by = d;
        cols = [for (final (i, c) in named.indexed) c != null && named.indexOf(c) == i ? c : (c == null ? _Col.about : _Col.skip)];
        isHeader = true;
      }
      if (isHeader) break;
    }
    if (isHeader) continue;

    if (part == _Part.ties) {
      tieLines.add((raw: line, cells: by == null || !line.contains(by) ? null : _cells(line, by), cols: cols));
      continue;
    }

    // "## Ferry crew", or "Ferry crew:" on its own, gathers who comes next.
    final title = RegExp(r'^#+\s*(.+?):?$').firstMatch(line)?[1] ?? RegExp(r'^([^|,;\t]{2,40}):$').firstMatch(_clean(line))?[1];
    if (title != null) {
      if (part == _Part.top && list.title.isEmpty && line.startsWith('# ')) {
        list.title = _clean(title);
      } else {
        heading = _clean(title);
      }
      continue;
    }

    final d = by ?? ['|', '\t', ';'].where(line.contains).firstOrNull;
    if (part == _Part.top && d == null && rows.isEmpty && !RegExp(r'[,:–—]| - |\(').hasMatch(line)) {
      // The first bare line may be what the list is called.
      if (list.title.isEmpty && first == null && !line.startsWith(RegExp(r'[-*•]'))) {
        first = line;
        continue;
      }
    }
    rows.add((cells: d == null || !line.contains(d) ? [_clean(line)] : _cells(line, d), cols: d == by ? cols : null, heading: heading, raw: line));
  }

  if (first != null) {
    final plainNames = !sawPeople && rows.every((r) => r.cells.length == 1 && !RegExp(r'[,:–—(]| - ').hasMatch(r.raw));
    if (plainNames) {
      rows.insert(0, (cells: [_clean(first)], cols: null, heading: '', raw: first));
    } else {
      list.title = _clean(first);
    }
  }
  _people(list, rows);
  _ties(list, tieLines);
  if (sawPeople && sawTies) list._sure = true;
  return list;
}

void _people(CastList list, List<({List<String> cells, List<_Col>? cols, String heading, String raw})> rows) {
  // Unlabelled columns: whichever repeats from row to row is the group.
  final loose = [for (final r in rows) if (r.cols == null && r.cells.length > 1) r.cells];
  int? groupAt;
  if (loose.length > 2) {
    final widest = loose.fold(0, (n, r) => r.length > n ? r.length : n);
    var best = .67;
    for (var i = 1; i < widest; i++) {
      final v = [for (final r in loose) if (i < r.length && r[i].isNotEmpty && !_chapterCell.hasMatch(r[i])) r[i]];
      if (v.length < loose.length * .5 || v.any((s) => s.split(' ').length > 5)) continue;
      final spread = v.toSet().length / v.length;
      if (spread < best) {
        best = spread;
        groupAt = i;
      }
    }
  }
  final byName = <String, ListedPerson>{};
  for (final r in rows) {
    var name = '', group = r.heading, about = <String>[];
    int? chapter;
    if (r.cols case final cols?) {
      for (final (i, cell) in r.cells.indexed) {
        if (cell.isEmpty) continue;
        switch (i < cols.length ? cols[i] : _Col.about) {
          case _Col.name:
            name = cell;
          case _Col.group:
            group = cell;
          case _Col.chapter:
            chapter = int.tryParse(RegExp(r'\d+').stringMatch(cell) ?? '');
          case _Col.about:
            about.add(cell);
          default:
        }
      }
    } else if (r.cells.length > 1) {
      name = r.cells.first;
      for (final (i, cell) in r.cells.indexed.skip(1)) {
        if (cell.isEmpty) continue;
        final m = _chapterCell.firstMatch(cell);
        if (m != null && chapter == null) {
          chapter = int.parse(m[1]!);
        } else if (i == groupAt) {
          group = cell;
        } else {
          about.add(cell);
        }
      }
    } else {
      // "Mara Venn (Ferry crew), ch. 1 - carries secret letters"
      var s = r.cells.single;
      final m = _chapterIn.firstMatch(s);
      if (m != null) {
        chapter = int.parse(m[1]!);
        s = '${s.substring(0, m.start)}${s.substring(m.end)}'.trim();
      }
      final cut = RegExp(r'\s*[:–—]\s*|\s+-+\s+|\s*,\s+|\s*(?=\()').firstMatch(s);
      name = cut == null ? s : s.substring(0, cut.start);
      if (cut != null) {
        var rest = s.substring(cut.end).trim();
        final paren = RegExp(r'^\(([^)]{2,40})\)\s*[:,–—-]*\s*').firstMatch(rest);
        if (paren != null) {
          rest = rest.substring(paren.end);
          group = paren[1]!;
        }
        if (rest.isNotEmpty) about.add(rest);
      }
      // A sentence isn't a name.
      final words = name.trim().split(RegExp(r'\s+'));
      final small = words.where((w) => w.isNotEmpty && commonWords.contains(w.toLowerCase()) && w[0] == w[0].toLowerCase()).length;
      if (words.length > 7 || small * 2 > words.length || RegExp(r'[.!?]$').hasMatch(s) && cut == null && words.length > 3) {
        list.unread.add(r.raw);
        continue;
      }
    }
    name = _name(name);
    if (name.isEmpty || !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(name)) {
      list.unread.add(r.raw);
      continue;
    }
    if (chapter != null && chapter < 1) chapter = 1;
    final had = byName[name.toLowerCase()];
    final what = about.join('. ');
    if (had != null) {
      // The same name twice is one person, with everything said about them.
      if (had.about.isEmpty) {
        had.about = what;
      } else if (what.isNotEmpty && !had.about.contains(what)) {
        had.about = '${had.about}. $what';
      }
      if (had.group.isEmpty) had.group = group;
      if (chapter != null && (had.chapter == null || chapter < had.chapter!)) had.chapter = chapter;
      continue;
    }
    list.people.add(byName[name.toLowerCase()] = ListedPerson(name, group: group.trim(), about: what, chapter: chapter));
  }
}

void _ties(CastList list, List<({String raw, List<String>? cells, List<_Col>? cols})> lines) {
  final names = {for (final p in list.people) p.name.toLowerCase(): p.name};
  // "Ilya" is enough for Captain Ilya Sorin, if only one person has it.
  final parts = <String, Set<String>>{};
  for (final p in list.people) {
    for (final w in p.name.split(' ')) {
      if (w.length > 2) (parts[w.toLowerCase()] ??= {}).add(p.name);
    }
  }
  String? known(String s) {
    final l = _name(s).toLowerCase();
    if (names[l] case final n?) return n;
    final p = parts[l];
    if (p != null) return p.length == 1 ? p.single : null;
    // "Ilya Sorin", without the title.
    final near = {for (final n in list.people) if (' ${n.name.toLowerCase()} '.contains(' $l ')) n.name};
    return l.contains(' ') && near.length == 1 ? near.single : null;
  }

  final longest = [...names.keys, for (final e in parts.entries) if (e.value.length == 1) e.key]..sort((a, b) => b.length.compareTo(a.length));
  bool edge(String s, int i) => i <= 0 || i >= s.length || !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(s[i]);

  /// A name at the start of [s], and what follows it.
  (String, String)? starts(String s) {
    final l = s.toLowerCase();
    for (final n in longest) {
      if (l.startsWith(n) && edge(l, n.length)) return (names[n] ?? parts[n]!.single, s.substring(n.length));
    }
    return null;
  }

  final gap = RegExp(r'^\s*(?:<?[-–—=]+>?|→|↔|⇄|/|\||&|\+|,|;|\band\b|\bx\b)\s*');
  final then = RegExp(r'^\s*[-:–—=,;|(]+\s*');
  String label(String s) => _clean(s).replaceFirst(then, '').replaceFirst(RegExp(r'[\s.;,]+$'), '').replaceFirstMapped(RegExp(r'^([^(]*)\)$'), (m) => m[1]!).trim();

  String stranger(String s) {
    final n = _name(s);
    names[n.toLowerCase()] = n;
    list.people.add(ListedPerson(n));
    list.onlyInTies.add(n);
    return n;
  }

  void add(String a, String b, String how) {
    if (a != b && !list.ties.any((t) => t.a == a && t.b == b && t.label == how)) list.ties.add(ListedTie(a, b, how));
  }

  /// "Mara works for Odette", "Mara is Tomas's sister".
  bool sentence(String a, String rest) {
    final l = rest.toLowerCase();
    for (final n in longest) {
      final i = l.indexOf(RegExp('\\b${RegExp.escape(n)}\\b'));
      final b = names[n] ?? parts[n]!.single;
      if (i < 0 || b == a) continue;
      final before = label(rest.substring(0, i)), after = rest.substring(i + n.length);
      final owned = RegExp(r"^['’]s?\s+(.+)$").firstMatch(after);
      final how = owned != null ? label(owned[1]!) : '$before ${label(after)}'.trim();
      add(a, b, how.replaceFirst(RegExp(r'^is (?=the |a |an )', caseSensitive: false), ''));
      return true;
    }
    return false;
  }

  for (final t in lines) {
    if (t.cells case final cells? when cells.length > 1) {
      String at(_Col c, int otherwise) {
        final i = t.cols?.indexOf(c) ?? otherwise;
        return i >= 0 && i < cells.length ? cells[i] : '';
      }

      final a = at(_Col.a, 0), b = at(_Col.b, 1);
      if (_ok(a) && _ok(b)) {
        add(known(a) ?? stranger(a), known(b) ?? stranger(b), at(_Col.label, 2));
        continue;
      }
    }
    final line = _clean(t.raw);
    final first = starts(line);
    if (first != null) {
      final (a, rest) = first;
      final g = gap.firstMatch(rest);
      if (g != null) {
        final second = starts(rest.substring(g.end));
        if (second != null) {
          add(a, second.$1, label(second.$2));
          continue;
        }
      } else if (sentence(a, rest)) {
        continue;
      }
    }
    // Someone here isn't among the people. They count too.
    final m = RegExp(r'^(.+?)\s*(?:\s<?[-–—]+>?\s|→|↔|\s/\s|\s&\s|\sand\s|\|)\s*(.+?)\s*(?:[:|(]|\s[-–—]\s)\s*(.+)$').firstMatch(line);
    if (m != null && _ok(m[1]!) && _ok(m[2]!)) {
      final a = known(m[1]!), b = known(m[2]!);
      final vague = [if (a == null) m[1]!, if (b == null) m[2]!].any((s) => (parts[_name(s).toLowerCase()]?.length ?? 0) > 1);
      if (!vague) {
        add(a ?? stranger(m[1]!), b ?? stranger(m[2]!), label(m[3]!));
        continue;
      }
    }
    list.unread.add(t.raw);
  }
}

bool _ok(String s) {
  final n = _name(s);
  return n.isNotEmpty && n.length < 60 && n.split(' ').length < 8 && RegExp(r'\p{L}', unicode: true).hasMatch(n);
}

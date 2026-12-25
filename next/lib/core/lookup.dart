// Looks a book up by its name, so the name is all anyone has to type.
//
// Only facts from the outside of a book come in: title, author, cover, its
// place in a series, and the names of its chapters. No plot summaries, no
// descriptions and no lists of characters, because none of those know how
// far you've read. Chapter names stay hidden until you reach them.
//
// Books, covers and chapters: Open Library. Series: Wikidata.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class FoundBook {
  const FoundBook(this.key, this.title, {this.author = '', this.year, this.coverId});

  /// Open Library's id of the work, "/works/OL27513W".
  final String key;
  final String title, author;
  final int? year, coverId;
}

class BookFacts {
  const BookFacts({this.chapters = const [], this.series, this.number});
  final List<String> chapters;
  final String? series;
  final int? number;
}

class LookupError implements Exception {
  const LookupError();
}

class Lookup {
  Lookup({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Future<Map<String, Object?>> _get(Uri u) async {
    try {
      Future<http.Response> ask() => _client
          .get(u, headers: kIsWeb ? null : const {'User-Agent': 'SYL (reading companion app)'})
          .timeout(const Duration(seconds: 12));
      var r = await ask();
      if (r.statusCode == 429) {
        // Asked to slow down: wait as long as they say, and try once more.
        final wait = int.tryParse(r.headers['retry-after'] ?? '') ?? 5;
        if (wait > 10) throw const LookupError();
        await Future<void>.delayed(Duration(seconds: wait));
        r = await ask();
      }
      if (r.statusCode != 200) throw const LookupError();
      return (jsonDecode(utf8.decode(r.bodyBytes)) as Map).cast<String, Object?>();
    } catch (_) {
      throw const LookupError();
    }
  }

  static Iterable<Map<String, Object?>> _maps(Object? list) =>
      (list is List ? list : const []).whereType<Map>().map((m) => m.cast<String, Object?>());

  Future<List<FoundBook>> search(String words) async {
    final j = await _get(Uri.https('openlibrary.org', '/search.json', {
      'q': words.trim(),
      'limit': '12',
      'lang': 'en',
      'fields': 'key,title,author_name,first_publish_year,cover_i,editions,editions.title',
    }));
    final out = <FoundBook>[];
    final seen = <String>{};
    for (final d in _maps(j['docs'])) {
      final key = d['key'];
      var title = d['title'];
      if (key is! String || title is! String) continue;
      // Books are filed under their first title. Someone looking for The
      // Alchemist shouldn't be handed O Alquimista.
      final typed = words.toLowerCase().split(RegExp(r'\W+')).where((w) => w.length > 2 && w != 'the').toSet();
      bool says(String t) => t.toLowerCase().split(RegExp(r'\W+')).any(typed.contains);
      final edition = _maps((d['editions'] as Map?)?['docs']).firstOrNull?['title'];
      if (edition is String && !says(title) && says(edition)) title = edition;
      final by = d['author_name'];
      final author = by is List && by.isNotEmpty ? '${by.first}' : '';
      // The same book is often listed several times over.
      if (!seen.add('${title.toLowerCase()}|${author.toLowerCase()}')) continue;
      out.add(FoundBook(key, title,
          author: author, year: (d['first_publish_year'] as num?)?.toInt(), coverId: (d['cover_i'] as num?)?.toInt()));
    }
    // A book somebody bothered to scan the cover of is usually the one meant.
    final ranked = [...out.where((b) => b.coverId != null), ...out.where((b) => b.coverId == null)];
    return ranked.take(6).toList();
  }

  /// Chapters and series. Whatever can't be found is simply left out.
  Future<BookFacts> facts(FoundBook b) async {
    final work = b.key.split('/').last;
    final got = await Future.wait([
      _chapters(work, b.title).then<Object?>((v) => v).catchError((Object _) => null),
      _series(work, b).then<Object?>((v) => v).catchError((Object _) => null),
    ]);
    final s = got[1] as (String, int?)?;
    return BookFacts(chapters: (got[0] as List<String>?) ?? const [], series: s?.$1, number: s?.$2);
  }

  Future<List<String>> _chapters(String work, String title) async {
    final j = await _get(Uri.https('openlibrary.org', '/works/$work/editions.json', {'limit': '100'}));
    var best = const <String>[];
    final loose = <List<String>>[];
    for (final e in _maps(j['entries'])) {
      // A translation has its chapters in another language.
      final tongues = [for (final l in _maps(e['languages'])) '${l['key']}'];
      if (tongues.isEmpty ? _plain('${e['title'] ?? ''}') != _plain(title) : !tongues.contains('/languages/eng')) continue;
      final c = tidyChapters([
        for (final t in _maps(e['table_of_contents'])) ('${t['label'] ?? ''}', '${t['title'] ?? ''}')
      ]);
      if (!c.numbered) {
        if (c.names.isNotEmpty) loose.add(c.names);
      } else if (c.names.length > best.length) {
        best = c.names;
      }
    }
    if (best.isNotEmpty) return best;
    // Without numbers, a list counts once two editions agree on it.
    for (final a in loose) {
      if (loose.any((b) => !identical(a, b) && a.length == b.length)) return a;
    }
    return const [];
  }

  static String _plain(String s) => s.toLowerCase().replaceFirst(RegExp(r'^(the|an?) '), '').replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

  Future<(String, int?)?> _series(String work, FoundBook b) async {
    Uri api(Map<String, String> q) =>
        Uri.https('www.wikidata.org', '/w/api.php', {...q, 'format': 'json', 'origin': '*'});
    Future<List<String>> ids(String q) async => [
          for (final r in _maps(((await _get(api({'action': 'query', 'list': 'search', 'srsearch': q, 'srlimit': '8'})))['query'] as Map?)?['search']))
            if (r['title'] is String) r['title'] as String
        ];
    Future<Map> items(List<String> ids, String props) async =>
        ((await _get(api({'action': 'wbgetentities', 'ids': ids.join('|'), 'props': props, 'languages': 'en', 'languagefallback': '1'})))['entities'] as Map?) ?? const {};
    String? label(Object? item) => ((((item as Map?)?['labels'] as Map?)?['en']) as Map?)?['value'] as String?;
    String? target(Map c) {
      final v = ((c['mainsnak'] as Map?)?['datavalue'] as Map?)?['value'];
      return v is Map && v['id'] is String ? v['id'] as String : null;
    }

    // By its number if Wikidata has it, otherwise by title and author. Films
    // and games of the same name have no author, or another one.
    final sure = await ids('haswbstatement:P648=$work');
    for (final list in [sure, if (b.author.isNotEmpty) await ids('${b.title} haswbstatement:P179 haswbstatement:P50')]) {
      if (list.isEmpty) continue;
      final found = await items(list, 'claims|labels');
      for (final id in list) {
        final item = found[id] as Map?;
        final claims = item?['claims'] as Map?;
        String? series;
        int? number;
        for (final c in _maps(claims?['P179'])) {
          final to = target(c);
          if (to == null) continue;
          final ord = _maps((c['qualifiers'] as Map?)?['P1545']).firstOrNull?['datavalue'];
          final n = ord is Map ? int.tryParse('${ord['value']}') : null;
          // A series that numbers its books beats a loose "same universe".
          if (series == null || number == null && n != null) {
            series = to;
            number = n;
          }
        }
        if (series == null) continue;
        final by = [for (final c in _maps(claims?['P50'])) ?target(c)];
        if (!identical(list, sure) && _plain(label(item) ?? '') != _plain(b.title)) continue;
        final named = await items([series, ...by.take(4)], 'labels');
        if (!identical(list, sure)) {
          final last = _plain(b.author.split(' ').last);
          if (!by.any((a) => _plain(label(named[a]) ?? '').endsWith(last))) continue;
        }
        final name = label(named[series]);
        // "Harry Potter" rather than "Harry Potter series".
        if (name != null) return (name.replaceFirst(RegExp(r' (book |novel )?(series|trilogy)$'), ''), number);
      }
    }
    return null;
  }

  Future<Uint8List?> cover(int id, {bool small = false}) async {
    try {
      final r = await _client
          .get(Uri.https('covers.openlibrary.org', '/b/id/$id-${small ? 'M' : 'L'}.jpg', {'default': 'false'}))
          .timeout(const Duration(seconds: 20));
      return r.statusCode == 200 && r.bodyBytes.length > 500 ? r.bodyBytes : null;
    } catch (_) {
      return null;
    }
  }
}

final _notChapter = RegExp(
  r'^(contents|table of contents|title page|cover|copyright|dedication|epigraph|acknowledge?ments?|maps?|index|'
  r'glossary|appendix.*|appendices|notes?( (on|to) .*)?|about the author|also by.*|foreword.*|preface.*|introduction.*|'
  r'afterword.*|prologue.*|prelude.*|interlude.*|epilogue.*|bibliography|'
  r'(book|part|volume) (the )?(\d+|[ivxlc]+|one|two|three|four|five|six|seven|eight|nine|ten|first|second|third|fourth|fifth)\b.*)$',
  caseSensitive: false,
);

const _words = [
  'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'thirteen', //
  'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen', 'twenty',
];

int? _number(String s) {
  final t = s.toLowerCase();
  if (int.tryParse(t) case final n?) return n;
  if (_words.contains(t)) return _words.indexOf(t) + 1;
  if (!RegExp(r'^[ivxlc]+$').hasMatch(t)) return null;
  const v = {'i': 1, 'v': 5, 'x': 10, 'l': 50, 'c': 100};
  var n = 0;
  for (var i = 0; i < t.length; i++) {
    final a = v[t[i]]!, b = i + 1 < t.length ? v[t[i + 1]]! : 0;
    n += a < b ? -a : a;
  }
  return n;
}

final _front = RegExp(r'^(?:(chapter)\s+([\divxlc]+|[a-z]+)|(\d+)(?=[\s.:)\-–—]|$)|([ivxlc]+)(?=[.:)]|$))\s*[.:)\-–—]*\s*', caseSensitive: false);

/// The chapters in a printed table of contents, given as (label, title):
/// without the parts that aren't chapters, and without the numbers SYL shows
/// anyway. A wrong list is worse than none, so a doubtful one comes back empty.
({List<String> names, bool numbered}) tidyChapters(List<(String, String)> raw) {
  final all = <String>[], counted = <String>[];
  var last = 0;
  for (final (label, title) in raw) {
    var t = title.replaceAll(RegExp(r'\s+'), ' ').trim();
    int? n = _number(label.toLowerCase().replaceAll('chapter', '').replaceAll(RegExp(r'[\s.:)]'), ''));
    final m = _front.firstMatch(t);
    if (m != null) {
      final own = _number(m[2] ?? m[3] ?? m[4] ?? '');
      if (own != null) {
        n ??= own;
        t = t.substring(m.end).trim();
      }
    }
    if (n == null && (t.isEmpty || _notChapter.hasMatch(t))) continue;
    if (t.length > 3 && t == t.toUpperCase()) {
      t = t.toLowerCase().split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
    }
    all.add(t);
    // Counting may start over in the second part of a book.
    if (n != null && (n == last + 1 || n == 1)) {
      counted.add(t);
      last = n;
    }
  }
  if (counted.length >= 5 && counted.length >= all.length * .6) return (names: counted, numbered: true);
  // A few names with no numbers are the parts of a book, not its chapters.
  return (names: all.length < 10 || all.any((t) => t.isEmpty) ? const [] : all, numbered: false);
}

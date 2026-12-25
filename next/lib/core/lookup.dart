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
      final r = await _client
          .get(u, headers: kIsWeb ? null : const {'User-Agent': 'SYL (reading companion app)'})
          .timeout(const Duration(seconds: 12));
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
      'fields': 'key,title,author_name,first_publish_year,cover_i',
    }));
    final out = <FoundBook>[];
    final seen = <String>{};
    for (final d in _maps(j['docs'])) {
      final key = d['key'], title = d['title'];
      if (key is! String || title is! String) continue;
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
      _chapters(work).then<Object?>((v) => v).catchError((Object _) => null),
      _series(work).then<Object?>((v) => v).catchError((Object _) => null),
    ]);
    final s = got[1] as (String, int?)?;
    return BookFacts(chapters: (got[0] as List<String>?) ?? const [], series: s?.$1, number: s?.$2);
  }

  Future<List<String>> _chapters(String work) async {
    final j = await _get(Uri.https('openlibrary.org', '/works/$work/editions.json', {'limit': '100'}));
    var best = const <String>[];
    for (final e in _maps(j['entries'])) {
      final names = tidyChapters([for (final t in _maps(e['table_of_contents'])) '${t['title'] ?? ''}']);
      if (names.length > best.length) best = names;
    }
    // Three entries are the parts of a book, not its chapters.
    return best.length < 5 ? const [] : best;
  }

  Future<(String, int?)?> _series(String work) async {
    Uri api(Map<String, String> q) =>
        Uri.https('www.wikidata.org', '/w/api.php', {...q, 'format': 'json', 'origin': '*'});
    final hit = await _get(api({'action': 'query', 'list': 'search', 'srsearch': 'haswbstatement:P648=$work', 'srlimit': '1'}));
    final id = _maps((hit['query'] as Map?)?['search']).firstOrNull?['title'];
    if (id is! String) return null;
    final item = await _get(api({'action': 'wbgetentities', 'ids': id, 'props': 'claims'}));
    final claims = ((item['entities'] as Map?)?[id] as Map?)?['claims'] as Map?;
    String? series;
    int? number;
    for (final c in _maps(claims?['P179'])) {
      final v = ((c['mainsnak'] as Map?)?['datavalue'] as Map?)?['value'];
      if (v is! Map || v['id'] is! String) continue;
      final ord = _maps((c['qualifiers'] as Map?)?['P1545']).firstOrNull?['datavalue'];
      final n = ord is Map ? int.tryParse('${ord['value']}') : null;
      // A series that numbers its books beats a loose "same universe".
      if (series == null || number == null && n != null) {
        series = v['id'] as String;
        number = n;
      }
    }
    if (series == null) return null;
    final named = await _get(api({'action': 'wbgetentities', 'ids': series, 'props': 'labels', 'languages': 'en'}));
    final label = ((((named['entities'] as Map?)?[series] as Map?)?['labels'] as Map?)?['en'] as Map?)?['value'];
    return label is String ? (label, number) : null;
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
  r'glossary|appendix.*|appendices|notes?|about the author|also by.*|foreword.*|preface.*|introduction.*|afterword.*|'
  r'bibliography|(book|part|volume) (\d+|[ivxlc]+|one|two|three|four|five|six|seven|eight|nine|ten)\b.*)$',
  caseSensitive: false,
);

/// A printed table of contents without the parts that aren't chapters, and
/// without the numbers SYL shows anyway.
List<String> tidyChapters(List<String> raw) {
  final out = <String>[];
  for (final r in raw) {
    var t = r.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (t.isEmpty || _notChapter.hasMatch(t)) continue;
    t = t.replaceFirst(
        RegExp(r'^(?:chapter\s+)?(?:\d+|[ivxlc]+(?=[.:)]))\s*[.:)\-–—]*\s*', caseSensitive: false), '').trim();
    if (t.length > 3 && t == t.toUpperCase()) {
      t = t.toLowerCase().split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
    }
    // "Chapter 7" with nothing after it still counts as one.
    out.add(RegExp(r'^chapter( \w+)?$', caseSensitive: false).hasMatch(t) ? '' : t);
  }
  return out;
}

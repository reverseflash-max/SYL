// Asks the real Open Library and Wikidata for a few well-known books, to see
// that the lookup still understands their answers. Needs a connection, so it
// isn't part of the test suite: flutter test tools/live_lookup.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:syl_next/core/lookup.dart';

class _Watch extends http.BaseClient {
  _Watch(this.odd);
  final List<String> odd;
  final _in = http.Client();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    final s = await _in.send(r);
    if (s.statusCode != 200) odd.add('${s.statusCode} ${r.url.host}');
    return s;
  }
}

void main() {
  for (final title in ['the final empire', 'fellowship of the ring', 'dune', 'gone girl', 'harry potter azkaban', 'the hobbit', 'way of kings', 'a game of thrones', 'the alchemist', 'words of radiance']) {
    test(title, () async {
      // Real people add one book at a time.
      await Future<void>.delayed(const Duration(seconds: 6));
      final odd = <String>[];
      final l = Lookup(client: _Watch(odd));
      final hits = await l.search(title);
      final b = hits.first;
      final f = await l.facts(b);
      final cover = b.coverId == null ? null : await l.cover(b.coverId!);
      // ignore: avoid_print
      print('LOOKUP $title: ${hits.length} hits, first "${b.title}" by ${b.author} (${b.year}), '
          'cover ${cover?.length ?? 0} bytes, series ${f.series} #${f.number}, '
          '${f.chapters.length} chapters ${[...f.chapters.take(3), if (f.chapters.isNotEmpty) f.chapters.last]} $odd');
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}

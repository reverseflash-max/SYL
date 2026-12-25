// Asks the real Open Library and Wikidata for a few well-known books, to see
// that the lookup still understands their answers. Needs a connection, so it
// isn't part of the test suite: flutter test tools/live_lookup.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/lookup.dart';

void main() {
  for (final title in ['the final empire', 'fellowship of the ring', 'dune', 'gone girl', 'harry potter azkaban', 'the hobbit', 'way of kings', 'a game of thrones', 'the alchemist', 'words of radiance']) {
    test(title, () async {
      final l = Lookup();
      final hits = await l.search(title);
      final b = hits.first;
      final f = await l.facts(b);
      final cover = b.coverId == null ? null : await l.cover(b.coverId!);
      // ignore: avoid_print
      print('LOOKUP $title: ${hits.length} hits, first "${b.title}" by ${b.author} (${b.year}), '
          'cover ${cover?.length ?? 0} bytes, series ${f.series} #${f.number}, '
          '${f.chapters.length} chapters ${[...f.chapters.take(3), if (f.chapters.isNotEmpty) f.chapters.last]}');
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}

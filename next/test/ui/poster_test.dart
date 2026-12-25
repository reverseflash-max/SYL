import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/ui/map_plan.dart';
import 'package:syl_next/ui/poster.dart';
import 'package:syl_next/ui/theme.dart';

import '../fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  testWidgets('a poster of a big cast leaves nobody out', (t) async {
    final s = Store(persist: false);
    await s.load();
    final book = s.lib.books.firstWhere((b) => b.title.startsWith('The Fellowship'));
    s.arrange(book);
    final cast = s.cast(book);
    expect(cast.people.length, greaterThan(12));
    final home = {for (final p in cast.people) p.id: Offset(p.x ?? 0, p.y ?? 0)};
    // Far away the screen shows the groups, a poster everybody.
    expect(cast.people.where((p) => MapPlan(cast, home, 0).of(p).alpha == 0), isNotEmpty);
    expect(cast.people.every((p) => MapPlan(cast, home, 1).of(p).alpha == 1), isTrue);
    await t.runAsync(() async {
      final png = await drawPoster(cast, Paper(book.hue, dark: false));
      expect(png.length, greaterThan(50000));
      final out = Platform.environment['POSTER'];
      if (out != null) File(out).writeAsBytesSync(png);
    });
  });
}

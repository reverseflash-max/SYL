// Eighty people on one map: nobody hidden behind anybody, quick enough to
// use, and the crowd thins as you go back through the chapters.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syl_next/core/lookup.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/main.dart';
import 'package:syl_next/ui/widgets.dart';

import '../big_book.dart';
import '../fake_library.dart';
import '../fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  final pictures = Platform.environment['PICTURES'];

  testWidgets('a map of eighty people', (t) async {
    t.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> shot(String n) async {
      if (pictures != null) await expectLater(find.byType(SylApp), matchesGoldenFile('$pictures/$n.png'));
    }

    final s = Store(persist: false, lookup: Lookup(client: fakeLibrary()));
    await s.load();
    s.removeSamples();
    s.updateSettings((x) => x.dark = Dark.never);
    final clock = Stopwatch()..start();
    final b = bigBook(s, 84);
    final perPerson = clock.elapsedMilliseconds / 84;
    debugPrint('adding one person: $perPerson ms');
    expect(perPerson, lessThan(400));

    void apart(String when) {
      final at = [for (final p in s.cast(b).people) Offset(p.x!, p.y!)];
      for (var i = 0; i < at.length; i++) {
        for (var j = 0; j < i; j++) {
          final d = at[i] - at[j];
          expect(d.dx.abs() > 92 || d.dy.abs() > 110, isTrue, reason: '$when, $i and $j at $d');
        }
      }
    }

    apart('added one by one');
    await t.pumpWidget(SylApp(store: s));
    await t.pumpAndSettle();
    await t.tap(find.text(b.title).last);
    await t.pumpAndSettle();
    await shot('now');

    // Going back a chapter keeps everyone, and offers the map as it was.
    await t.tap(find.byWidgetPredicate((w) => w is Slab && (w.semantics ?? '').startsWith('You are on chapter')));
    await t.pumpAndSettle();
    final slider = find.byType(Slider);
    await t.tapAt(t.getTopLeft(slider) + Offset(24 + (t.getSize(slider).width - 48) * 6 / 42, t.getSize(slider).height / 2));
    await t.pumpAndSettle();
    await t.tap(find.byWidgetPredicate((w) => w is Slab && w.label.startsWith("I've read chapter")));
    await t.pumpAndSettle();
    expect(b.chapter, lessThan(10));
    expect(s.cast(b).people.length, 84);
    await shot('offer');
    await t.tap(find.text('See it as it was'));
    await t.pumpAndSettle();
    await shot('early');
    final counts = [for (final c in [2, 6, 12, 24, 41]) s.cast(b, asOf: c).people.length];
    debugPrint('people at chapters 2, 6, 12, 24, 41: $counts');
    expect(counts, orderedEquals([...counts]..sort()));
    expect(counts.first, lessThan(12));

    final back = find.byType(Slider);
    for (final c in [24, 12, 2]) {
      await t.tapAt(t.getTopLeft(back) + Offset(24 + (t.getSize(back).width - 48) * (c - 1) / 40, t.getSize(back).height / 2));
      await t.pumpAndSettle();
      await shot('back-$c');
    }
    clock.reset();
    s.tidy(b);
    debugPrint('tidying everyone: ${clock.elapsedMilliseconds} ms');
    expect(clock.elapsedMilliseconds, lessThan(3000));
    apart('tidied');
    await t.tap(find.text('Back to now'));
    await t.pumpAndSettle();
    await shot('tidy');
    expect(t.takeException(), isNull);
  });
}

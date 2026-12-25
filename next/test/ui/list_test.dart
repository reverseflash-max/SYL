// A whole cast brought in at once, through the screens a reader uses.
// PICTURES=folder saves what it looks like.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syl_next/core/cast_list.dart';
import 'package:syl_next/core/lookup.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/main.dart';
import 'package:syl_next/ui/map_view.dart';
import 'package:syl_next/ui/widgets.dart';

import '../fake_library.dart';
import '../fonts.dart';

Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Field && w.label == label), matching: find.byType(TextField));
Finder slab(String label) => find.byWidgetPredicate((w) => w is Slab && w.label == label);

void main() {
  setUpAll(loadAppFonts);
  final pictures = Platform.environment['PICTURES'];
  final raw = File('test/fixtures/cast_pipes.txt').readAsStringSync();

  Future<void> shot(WidgetTester t, String name) async {
    if (pictures == null) return;
    await t.runAsync(() async {
      final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
      final img = await layer.toImage(t.binding.renderViews.first.paintBounds);
      await File('$pictures/$name.png').writeAsBytes((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Future<Store> start(WidgetTester t, {Dark dark = Dark.never}) async {
    t.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = Store(persist: false, lookup: Lookup(client: fakeLibrary()));
    await s.load();
    s.removeSamples();
    s.updateSettings((x) => x.dark = dark);
    await t.pumpWidget(SylApp(store: s));
    await t.pumpAndSettle();
    return s;
  }

  testWidgets('eighty people, from Add a book to looking back', (t) async {
    final s = await start(t);
    await t.tap(slab('Add a book'));
    await t.pumpAndSettle();
    await shot(t, 'list-1-add-a-book');
    await t.scrollUntilVisible(slab('Bring in the list'), 200, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(slab('Bring in the list'));
    await t.pumpAndSettle();
    await shot(t, 'list-2-empty');
    await t.enterText(field('The list'), raw);
    await t.pumpAndSettle();
    expect(find.text('80 people'), findsOneWidget);
    expect(find.textContaining('81 connections'), findsOneWidget);
    await shot(t, 'list-3-read');
    await t.tap(slab('Put 80 people on the map'));
    await t.pumpAndSettle();
    expect(find.text('80 people added, 81 connections'), findsOneWidget);
    await shot(t, 'list-4-map');

    // Every line of the list is on the map as written.
    final l = readCastList(raw);
    final b = s.lib.books.single;
    expect((b.title, b.chapters, b.chapter), ('The Salt Meridian', 60, l.lastChapter));
    final now = s.cast(b);
    expect([for (final p in now.people) (p.name, p.group, p.chapter, p.about)], [for (final p in l.people) (p.name, p.group, p.chapter, p.about)]);
    expect([for (final x in now.ties) (now.person(x.tie.a)!.name, now.person(x.tie.b)!.name, x.now.label)], [for (final x in l.ties) (x.a, x.b, x.label)]);
    expect(s.lib.notes, isEmpty);
    // Nobody stands on anybody else.
    for (final p in now.people) {
      for (final q in now.people) {
        if (p.id.compareTo(q.id) < 0) expect((Offset(p.x!, p.y!) - Offset(q.x!, q.y!)).distance, greaterThan(100), reason: '${p.name}, ${q.name}');
      }
    }
    final m = t.state<MapViewState>(find.byType(MapView));
    expect(m.unseen, isEmpty);

    // Back to chapter two, and every other chapter.
    for (var c = 1; c <= 60; c++) {
      final then = s.cast(b, asOf: c);
      expect(then.people.length, l.people.where((p) => p.chapter! <= c).length);
      expect(then.ties.length, l.ties.where((x) => l.people.where((p) => p.name == x.a || p.name == x.b).every((p) => p.chapter! <= c)).length);
    }
    expect([for (final p in s.cast(b, asOf: 2).people) p.name], ['Mara Venn', 'Tomas Venn', 'Odette Rell', 'Harlan Rell']);
    await t.pump(const Duration(seconds: 9));
    await t.tap(slab('Chapter ${b.now}'));
    await t.pumpAndSettle();
    await t.tap(slab('Look back'));
    await t.pumpAndSettle();
    final slider = t.getRect(find.byType(Slider));
    await t.dragFrom(Offset(slider.right - 26, slider.center.dy), Offset(-slider.width, 0));
    await t.pumpAndSettle();
    expect(find.text('After chapter 1'), findsOneWidget);
    await t.dragFrom(Offset(slider.left + 24, slider.center.dy), Offset(slider.width / 40, 0));
    await t.pumpAndSettle();
    t.widget<Slider>(find.byType(Slider)).onChanged!(2);
    await t.pumpAndSettle();
    expect(find.text('After chapter 2'), findsOneWidget);
    await shot(t, 'list-5-chapter-2');
    await t.tap(find.text('Back to now'));
    await t.pumpAndSettle();
    final mara = now.people.first;
    m.fit();
    await t.pumpAndSettle();
    await t.tapAt(m.toScreen(Offset(mara.x!, mara.y!)));
    await t.pumpAndSettle();
    await shot(t, 'list-6-mara');
    expect(t.takeException(), isNull);
  });

  testWidgets('twice does nothing, and all of it can be undone', (t) async {
    final s = await start(t, dark: Dark.always);
    Future<void> bring() async {
      await t.scrollUntilVisible(slab('Add a book'), 200, scrollable: find.byType(Scrollable).first);
      await t.tap(slab('Add a book'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(slab('Bring in the list'), 200, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(slab('Bring in the list'));
      await t.pumpAndSettle();
      await t.enterText(field('The list'), raw);
      await t.pumpAndSettle();
    }

    await bring();
    // Leaving now keeps the list.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Go back to it'));
    await t.pumpAndSettle();
    await t.tap(slab('Put 80 people on the map'));
    await t.pumpAndSettle();
    expect(s.lib.people.length, 80);
    await shot(t, 'list-7-dark');
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect((s.lib.books.length, s.lib.people.length, s.lib.ties.length), (0, 0, 0));
    expect(slab('Add a book'), findsOneWidget);

    await bring();
    await t.tap(slab('Put 80 people on the map'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await bring();
    expect(find.textContaining('80 of them are on the map already'), findsOneWidget);
    await t.tap(slab('Open the map'));
    await t.pumpAndSettle();
    expect((s.lib.books.length, s.lib.people.length, s.lib.ties.length), (1, 80, 81));
    expect(find.text('Everyone was already there'), findsOneWidget);
    await t.pump(const Duration(seconds: 9));
  });
}

// People don't use an app the way it was meant. Empty boxes, odd names,
// double taps, the back button halfway, a camera hole in the screen.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syl_next/core/lookup.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/main.dart';
import 'package:syl_next/ui/map_view.dart';
import 'package:syl_next/ui/shelf_screen.dart';
import 'package:syl_next/ui/widgets.dart';

import '../fake_library.dart';
import '../fonts.dart';

Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Field && w.label == label), matching: find.byType(TextField));
Finder slab(String label) => find.byWidgetPredicate((w) => w is Slab && w.label == label);
Finder said(String s) => find.byWidgetPredicate((w) => w is Slab && (w.semantics ?? '').startsWith(s));

void main() {
  setUpAll(loadAppFonts);

  Future<Store> start(WidgetTester t, {Size size = const Size(390, 844), FakeViewPadding? edges, double text = 1}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    if (edges != null) {
      t.view
        ..padding = edges
        ..viewPadding = edges;
    }
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final s = Store(persist: false, lookup: Lookup(client: fakeLibrary()));
    await s.load();
    s.removeSamples();
    s.updateSettings((x) => x.dark = Dark.never);
    await t.pumpWidget(SylApp(store: s));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> open(WidgetTester t, Book b) async {
    await t.pumpAndSettle();
    await t.tap(find.text(b.title).last);
    await t.pumpAndSettle();
  }

  /// Taps twice, as fast as a nervous thumb.
  Future<void> twice(WidgetTester t, Finder f) async {
    final at = t.getCenter(f);
    await t.tapAt(at);
    await t.pump(const Duration(milliseconds: 40));
    await t.tapAt(at);
    await t.pumpAndSettle();
  }

  for (final (name, size, edges) in const [
    ('camera hole and gesture bar', Size(390, 844), FakeViewPadding(top: 52, bottom: 34)),
    ('three-button bar', Size(360, 640), FakeViewPadding(top: 28, bottom: 48)),
    ('sideways, with a notch', Size(844, 390), FakeViewPadding(left: 48, right: 48, bottom: 21)),
  ]) {
    testWidgets('fits a phone with $name', (t) async {
      final s = await start(t, size: size, edges: edges);
      final b = s.addBook(title: 'The Long Way to a Small, Angry Planet', chapters: 20, chapter: 3);
      final a = s.addPerson(b, 'Rosemary'), c = s.addPerson(b, 'Ashby');
      s.connect(b, a, c, TieType.serves, 'clerk');
      s.arrange(b);
      final safe = Rect.fromLTRB(edges.left, edges.top, size.width - edges.right, size.height - edges.bottom);

      void inside(String where) {
        for (final f in [find.byType(Slab), find.byType(IconButton), find.byType(TextField), find.byType(Pick)]) {
          for (final e in f.hitTestable().evaluate()) {
            final r = t.getRect(find.byWidget(e.widget));
            // A list may scroll under the bars, but nothing is stuck there.
            if (Scrollable.maybeOf(e) != null) continue;
            expect(r.left >= safe.left - 13 && r.right <= safe.right + 1 && r.top >= safe.top - 1 && r.bottom <= safe.bottom + 1, isTrue,
                reason: '$where: ${e.widget} at $r, safe $safe');
          }
        }
        expect(t.takeException(), isNull, reason: where);
      }

      inside('shelf');
      await t.scrollUntilVisible(slab('Add a book'), 200, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      expect(t.getRect(slab('Add a book')).bottom, lessThanOrEqualTo(safe.bottom + 1));
      await t.tap(slab('Add a book'));
      await t.pumpAndSettle();
      inside('add a book');
      // With the keyboard up the button is still there.
      t.view.viewInsets = FakeViewPadding(bottom: size.height * .4);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text(b.title).last, -200, scrollable: find.byType(Scrollable).first);
      await open(t, b);
      inside('map');
      final m = t.state<MapViewState>(find.byType(MapView));
      for (final p in [a, c]) {
        expect(safe.contains(m.toScreen(Offset(p.x!, p.y!))), isTrue, reason: '${p.name} is off the map');
      }
      for (final page in ['The story so far', 'Find someone']) {
        await t.tap(find.byTooltip(page));
        await t.pumpAndSettle();
        inside(page);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      for (final page in ['Someone new', '']) {
        await t.tap(page.isEmpty ? said('Something happened') : slab(page));
        await t.pumpAndSettle();
        inside(page.isEmpty ? 'something happened' : page);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      await t.tap(said('You are on chapter'));
      await t.pumpAndSettle();
      inside('chapter');
      await t.tap(slab('Look back'));
      await t.pumpAndSettle();
      inside('looking back');
      await t.tap(find.text('Back to now'));
      await t.pumpAndSettle();
      await t.tapAt(m.toScreen(Offset(a.x!, a.y!)));
      await t.pumpAndSettle();
      expect(slab('Connect'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('odd things typed into every box', (t) async {
    final s = await start(t);
    await t.tap(slab('Add a book'));
    await t.pumpAndSettle();
    await t.enterText(field('Title'), '   ');
    await t.pumpAndSettle();
    await t.tap(slab('Start the map'));
    await t.pumpAndSettle();
    expect(s.lib.books, isEmpty);
    for (final (title, chapter, now) in const [('It', '', 0), ('Emma', '0', 0), ('Dune', '-4', 0), ('Ulysses', '12abc', 0), ('Persuasion', '99999999999999999999', 0), ('🐉', '7', 7)]) {
      if (field('Title').evaluate().isEmpty) {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await t.scrollUntilVisible(slab('Add a book'), 200, scrollable: find.byType(Scrollable).first);
        await t.pumpAndSettle();
        await t.tap(slab('Add a book'));
        await t.pumpAndSettle();
      }
      await t.enterText(field('Title'), title);
      await t.enterText(field('Which chapter are you on?'), chapter);
      await t.pumpAndSettle();
      await t.tap(slab('Start the map'));
      await t.pumpAndSettle();
      final b = s.lib.books.singleWhere((b) => b.title == title);
      expect(b.chapter, now, reason: title);
      expect(t.takeException(), isNull, reason: title);
    }

    final b = s.lib.books.last;
    for (final name in ['   ', '...', 'x', '🐲', 'J.R.', 'Daenerys Stormborn of House Targaryen, the First of Her Name, Queen of the Andals and the First Men', 'राम', "O'Brien-Smythe"]) {
      await t.tap(slab('Someone new'));
      await t.pumpAndSettle();
      await t.enterText(field('Name'), name);
      await t.enterText(field('What do you know so far?'), ' , ,, ');
      await t.pumpAndSettle();
      final n = s.cast(b).people.length;
      await t.tap(find.byWidgetPredicate((w) => w is Slab && w.label.startsWith('Put ')));
      await t.pumpAndSettle();
      if (name == '...' || name.trim().isEmpty) {
        expect(s.cast(b).people.length, n);
      } else {
        expect(s.cast(b).people.length, n + 1, reason: name);
      }
      expect(t.takeException(), isNull, reason: name);
      // Leave the page, or the panel, and be back on the map.
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }
    // Nothing typed, nothing saved.
    await t.tap(said('Something happened'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '  \n ');
    await t.pumpAndSettle();
    await t.tap(slab('Put it on the map'));
    await t.pumpAndSettle();
    expect(s.lib.notes, isEmpty);
  });

  testWidgets('double taps do things once', (t) async {
    final s = await start(t);
    await twice(t, slab('Add a book'));
    await t.enterText(field('Title'), 'Emma');
    await t.pumpAndSettle();
    await twice(t, slab('Start the map'));
    expect(s.lib.books.length, 1);
    expect(find.byType(MapView), findsOneWidget);
    await twice(t, slab('Someone new'));
    await t.enterText(field('Name'), 'Harriet');
    await t.pumpAndSettle();
    await twice(t, slab('Put Harriet on the map'));
    expect(s.lib.people.length, 1);
    expect(find.byType(MapView), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(said('You are on chapter'));
    await t.pumpAndSettle();
    await twice(t, slab('Finished chapter 2'));
    expect(s.lib.books.single.chapter, 2);
    expect(find.byType(MapView), findsOneWidget);
    await t.pump(const Duration(seconds: 9));
  });

  testWidgets('leaving halfway loses nothing', (t) async {
    final s = await start(t);
    final b = s.addBook(title: 'Emma');
    await open(t, b);
    await t.tap(slab('Someone new'));
    await t.pumpAndSettle();
    await t.enterText(field('Name'), 'Mr. Knightley');
    await t.enterText(field('What do you know so far?'), 'neighbour, tall');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(s.lib.people, isEmpty);
    await t.tap(find.text('Go back to it'));
    await t.pumpAndSettle();
    expect(find.text('Mr. Knightley'), findsOneWidget);
    expect(find.text('neighbour, tall'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 8));

    await t.tap(said('Something happened'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'the picnic goes badly');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Go back to it'));
    await t.pumpAndSettle();
    expect(find.text('the picnic goes badly'), findsOneWidget);
  });

  testWidgets('finishing by mistake can be undone', (t) async {
    final s = await start(t);
    final b = s.addBook(title: 'Emma', chapters: 55, chapter: 4);
    await open(t, b);
    await t.tap(said('You are on chapter'));
    await t.pumpAndSettle();
    await t.tap(slab('Finished the book'));
    await t.pumpAndSettle();
    // Nothing has happened yet: it asks how the book was first.
    expect(b.isFinished, isFalse);
    await t.tap(slab('Awful'));
    await t.pumpAndSettle();
    expect(b.isFinished, isTrue);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    final now = s.lib.books.single;
    expect((now.isFinished, now.chapter, now.rating), (false, 4, null));
  });

  testWidgets('every other slip has an Undo', (t) async {
    final s = await start(t);
    final b = s.addBook(title: 'Emma', chapters: 55, chapter: 4);
    final e = s.addPerson(b, 'Emma'), h = s.addPerson(b, 'Harriet');
    s.connect(b, e, h, TieType.friend, 'friend');
    s.arrange(b);
    await open(t, b);
    Library lib() => s.lib;
    Future<void> undo() async {
      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    final m = t.state<MapViewState>(find.byType(MapView));
    Offset at(String name) {
      final p = lib().people.singleWhere((p) => p.name == name);
      return m.toScreen(Offset(p.x!, p.y!));
    }

    // Dragging someone without meaning to.
    final was = (lib().people.first.x, lib().people.first.y);
    final g = await t.startGesture(at('Emma'));
    await t.pump(const Duration(milliseconds: 700));
    await g.moveBy(const Offset(40, 60));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect((lib().people.first.x, lib().people.first.y), isNot(was));
    await undo();
    expect((lib().people.first.x, lib().people.first.y, lib().people.first.pinned), (was.$1, was.$2, false));

    // Taking a connection away, or getting it wrong.
    await t.tapAt(at('Emma'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Change how they are connected'));
    await t.pumpAndSettle();
    await t.tap(slab('Remove'));
    await t.pumpAndSettle();
    expect(lib().ties, isEmpty);
    await undo();
    expect(lib().ties.single.states.single.label, 'friend');
    await t.tap(find.byTooltip('Change how they are connected'));
    await t.pumpAndSettle();
    await t.tap(find.text('Enemies'));
    await t.pumpAndSettle();
    await t.tap(slab('Save'));
    await t.pumpAndSettle();
    expect(lib().ties.single.states.last.type, TieType.enemy);
    await undo();
    expect(lib().ties.single.states.last.type, TieType.friend);

    // Changing someone, then thinking better of it halfway, then saving.
    await t.tap(slab('Edit'));
    await t.pumpAndSettle();
    await t.enterText(field('Name'), 'Emmma');
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Close').last);
    await t.pumpAndSettle();
    expect(lib().people.map((p) => p.name), contains('Emma'));
    await t.tap(find.text('Go back to it'));
    await t.pumpAndSettle();
    expect(find.text('Emmma'), findsOneWidget);
    await t.tap(slab('Save'));
    await t.pumpAndSettle();
    expect(lib().people.map((p) => p.name), contains('Emmma'));
    await undo();
    expect(lib().people.map((p) => p.name), contains('Emma'));

    // Adding someone who shouldn't be there.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(slab('Someone new'));
    await t.pumpAndSettle();
    await t.enterText(field('Name'), 'Nobody');
    await t.enterText(field('What do you know so far?'), "Harriet's sister, hates Emma");
    await t.pumpAndSettle();
    await t.tap(slab('Put Nobody on the map'));
    await t.pumpAndSettle();
    expect((lib().people.length, lib().ties.length), (3, 3));
    await undo();
    expect((lib().people.length, lib().ties.length), (2, 1));

    // A chapter too far.
    await t.tap(said('You are on chapter'));
    await t.pumpAndSettle();
    await t.tap(slab('Finished chapter 5'));
    await t.pumpAndSettle();
    expect(lib().books.single.chapter, 5);
    await undo();
    expect(lib().books.single.chapter, 4);
  });

  testWidgets('a book left half added is still there', (t) async {
    final s = await start(t);
    await t.tap(slab('Add a book'));
    await t.pumpAndSettle();
    await t.enterText(field('Title'), 'Middlemarch');
    await t.enterText(field('Which chapter are you on?'), '12');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Go back to it'));
    await t.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
    await t.tap(slab('Start the map'));
    await t.pumpAndSettle();
    expect((s.lib.books.single.title, s.lib.books.single.chapter), ('Middlemarch', 12));
    // Nothing typed, nothing asked.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.scrollUntilVisible(slab('Add a book'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(slab('Add a book'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Go back to it'), findsNothing);
  });

  testWidgets('nobody without a group goes missing', (t) async {
    final s = await start(t);
    final b = s.addBook(title: 'Crowd', chapters: 30, chapter: 9);
    for (var i = 0; i < 30; i++) {
      s.addPerson(b, 'Extra$i', group: i < 24 ? 'Army ${i % 3}' : '');
      s.arrange(b);
    }
    await open(t, b);
    await t.tap(slab('Someone new'));
    await t.pumpAndSettle();
    await t.enterText(field('Name'), 'Jesus');
    await t.pumpAndSettle();
    await t.tap(slab('Put Jesus on the map'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    final m = t.state<MapViewState>(find.byType(MapView))..fit();
    await t.pumpAndSettle();
    final p = s.lib.people.singleWhere((p) => p.name == 'Jesus');
    expect(p.group, isEmpty);
    expect(m.sees(p), isTrue);
    // And everyone is either in sight or counted on their patch.
    expect(m.unseen, isEmpty);
    // In the list, in the story, and on a poster too.
    await t.tap(find.byTooltip('Find someone'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'jes');
    await t.pumpAndSettle();
    expect(find.text('Jesus'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('The story so far'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Jesus'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Jesus'), findsOneWidget);
    expect(find.byType(ShelfScreen), findsNothing);
  });
}

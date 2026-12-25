// The five things a first-time reader has to manage without being told how,
// on a small phone, a normal one, and one with large text.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
Finder said(String s) => find.byWidgetPredicate((w) => w is Slab && w.semantics == s);

Offset faceOf(WidgetTester t, Store s, String name) {
  final p = s.lib.people.lastWhere((p) => p.name == name);
  final m = t.state<MapViewState>(find.byType(MapView));
  return t.getTopLeft(find.byType(MapView)) + m.toScreen(Offset(p.x!, p.y!));
}

void main() {
  setUpAll(loadAppFonts);

  Future<Store> start(WidgetTester t, Size size, double scale, Dark dark) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final s = Store(persist: false, lookup: Lookup(client: fakeLibrary()));
    await s.load();
    s.updateSettings((x) => x.dark = dark);
    await t.pumpWidget(SylApp(store: s));
    await t.pumpAndSettle();
    return s;
  }

  for (final (name, size, scale, dark) in const [
    ('small phone', Size(320, 568), 1.0, Dark.never),
    ('phone', Size(390, 844), 1.0, Dark.always),
    ('large text', Size(360, 720), 1.6, Dark.never),
    ('tablet', Size(900, 1200), 1.0, Dark.never),
  ]) {
    testWidgets('first run, $name', (t) async {
      final s = await start(t, size, scale, dark);

      // Add a book.
      await t.scrollUntilVisible(slab('Add a book'), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(slab('Add a book'));
      await t.pumpAndSettle();
      await t.tap(slab('Add a book'));
      await t.pumpAndSettle();
      // The name is all you type.
      await t.enterText(field('Title'), 'final empire');
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('The Final Empire').last);
      await t.tap(find.text('The Final Empire').last);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pumpAndSettle();
      expect(find.text('Book 1 of Mistborn'), findsOneWidget);
      expect(find.text('6 chapters'), findsOneWidget);
      await t.tap(slab('Start the map'));
      await t.pumpAndSettle();
      expect(s.lib.books.last.author, 'Brandon Sanderson');
      expect(find.text('Who have you met so far?'), findsOneWidget);
      final b = s.lib.books.last;

      // Someone new, from a sentence with no capitals.
      await t.tap(slab('Someone new'));
      await t.pumpAndSettle();
      await t.enterText(field('Name'), 'vin');
      await t.enterText(field('What do you know so far?'), "thief, red hair, works for camon");
      await t.pumpAndSettle();
      expect(find.text('Vin works for Camon'), findsOneWidget);
      await t.tap(slab('Put Vin on the map'));
      await t.pumpAndSettle();
      expect(s.cast(b).people.map((p) => p.name).toSet(), {'Vin', 'Camon'});
      expect(find.text('Vin'), findsWidgets);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();

      // Just a name.
      await t.tap(slab('Someone new'));
      await t.pumpAndSettle();
      await t.enterText(field('Name'), 'Kelsier');
      await t.pumpAndSettle();
      await t.tap(slab('Put Kelsier on the map'));
      await t.pumpAndSettle();

      // Connect the two by tapping the other one's face.
      await t.tap(slab('Connect'));
      await t.pumpAndSettle();
      await t.tapAt(faceOf(t, s, 'Vin'));
      await t.pumpAndSettle();
      expect(slab('Connect them'), findsOneWidget);
      await t.ensureVisible(find.widgetWithText(Pick, 'Work'));
      await t.tap(find.widgetWithText(Pick, 'Work'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.widgetWithText(Pick, 'mentor'));
      await t.tap(find.widgetWithText(Pick, 'mentor'));
      await t.pumpAndSettle();
      await t.tap(slab('Connect them'));
      await t.pumpAndSettle();
      final vin = s.lib.people.lastWhere((p) => p.name == 'Vin'), kel = s.lib.people.lastWhere((p) => p.name == 'Kelsier');
      expect(s.tieBetween(vin.id, kel.id)!.states.single.label, 'mentor');

      // Later it changes, and the earlier state is kept.
      s.setChapter(b, 5);
      await t.pumpAndSettle();
      final edit = find.byTooltip('Change how they are connected');
      await t.scrollUntilVisible(edit, 60, scrollable: find.byType(Scrollable).last);
      await t.pumpAndSettle();
      await t.tap(edit.first);
      await t.pumpAndSettle();
      await t.ensureVisible(find.widgetWithText(Pick, 'Enemies'));
      await t.tap(find.widgetWithText(Pick, 'Enemies'));
      await t.pumpAndSettle();
      await t.tap(slab('Save'));
      await t.pumpAndSettle();
      expect(s.tieBetween(vin.id, kel.id)!.states.map((x) => x.type), [TieType.serves, TieType.enemy]);

      // Look someone up in the full library.
      for (var i = 0; i < 6 && find.byTooltip('Settings').evaluate().isEmpty; i++) {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      await t.scrollUntilVisible(find.text('The Fellowship of the Ring').last, -200, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(find.text('The Fellowship of the Ring').last);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Find someone'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'innkeeper');
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Barliman Butterbur'));
      await t.pumpAndSettle();
      expect(find.text('Fat bald innkeeper. Forgets letters'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('every screen opens with large text on a small phone', (t) async {
    final s = await start(t, const Size(320, 600), 1.8, Dark.always);
    Future<void> back() async {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }

    await t.tap(find.text('Everyone you met'));
    await t.pumpAndSettle();
    expect(find.textContaining('people in'), findsOneWidget);
    await back();
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.widgetWithText(Pick, 'On'), 200, scrollable: find.byType(Scrollable).last);
    await t.tap(find.widgetWithText(Pick, 'On'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Good to know'), 200, scrollable: find.byType(Scrollable).first);
    await back();
    await t.tap(find.text('Pride and Prejudice').last);
    await t.pumpAndSettle();

    // Finishing a chapter finds who was new in it.
    await t.tap(said('You are on chapter 2. Change'));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(slab('Finished chapter 3'));
      for (var i = 0; i < 60 && find.text('New in chapter 3').evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await t.pump(const Duration(milliseconds: 50));
      }
    });
    await t.pumpAndSettle();
    expect(find.text('Mr. Darcy'), findsOneWidget);
    await t.tap(find.textContaining('to the map'));
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(s.lib.people.any((p) => p.name == 'Mr. Darcy'), isTrue);

    // Say what happened, in your own words.
    await t.tap(said('Something happened'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'darcy insults lizzy at the ball');
    await t.pumpAndSettle();
    await t.tap(slab('Put it on the map'));
    await t.pumpAndSettle();
    expect(s.lib.notes.last.people.length, 2);

    // Edit, look back.
    await t.drag(find.byTooltip('Close'), const Offset(0, -300));
    await t.pumpAndSettle();
    await t.tap(slab('Edit'));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pumpAndSettle();
    await back();
    await back();
    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Look back through the chapters'));
    await t.pumpAndSettle();
    expect(find.textContaining('After chapter'), findsOneWidget);
    await t.tap(find.text('Back to now'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('the contents page and the guide to faces', (t) async {
    final s = await start(t, const Size(320, 600), 1.6, Dark.never);
    await t.tap(find.text('The Fellowship of the Ring').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('The story so far'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('See the map after chapter 1'));
    await t.pumpAndSettle();
    expect(find.text('After chapter 1'), findsOneWidget);
    await t.tap(find.text('Back to now'));
    await t.pumpAndSettle();

    // Tap words, watch the face, take the words back to the new person.
    await t.tap(slab('Someone new'));
    await t.pumpAndSettle();
    await t.enterText(field('Name'), 'Halbarad');
    await t.enterText(field('What do you know so far?'), 'friend of strider, black hair');
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('See which words draw what'));
    await t.pumpAndSettle();
    await t.tap(find.text('See which words draw what'));
    await t.pumpAndSettle();
    for (final w in ['grey hair', 'stubble']) {
      await t.scrollUntilVisible(find.text(w), 120, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
      await t.pumpAndSettle();
      await t.tap(find.text(w));
      await t.pumpAndSettle();
    }
    await t.tap(slab('Use this face'));
    await t.pumpAndSettle();
    expect(find.text('friend of strider, grey hair, stubble'), findsOneWidget);
    await t.tap(slab('Put Halbarad on the map'));
    await t.pumpAndSettle();
    final who = s.lib.people.singleWhere((p) => p.name == 'Halbarad');
    expect(who.about, 'friend of strider, grey hair, stubble');
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 9));
  });

  testWidgets('a cover can be found for a book you already have', (t) async {
    final s = await start(t, const Size(390, 800), 1, Dark.never);
    final b = s.addBook(title: 'Final Empire', author: 'Me', chapters: 40);
    final v = s.addPerson(b, 'Vin');
    await t.pumpAndSettle();
    await t.runAsync(() async => s.setCover(b, 77, null));
    await t.pumpAndSettle();
    expect(s.lib.person(v.id), isNotNull);
    expect(b.chapters, 40);
    expect(t.takeException(), isNull);
  });

  testWidgets('a message stays with its screen', (t) async {
    final s = await start(t, const Size(390, 800), 1, Dark.never);
    await t.tap(find.text('The Fellowship of the Ring').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tidy the map'));
    await t.pump(const Duration(milliseconds: 900));
    expect(find.text('Everyone has a new place.'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Everyone has a new place.'), findsNothing);
    await t.pumpAndSettle();

    // One shown as its page closes belongs to the screen underneath.
    final b = s.addBook(title: 'Gone Soon');
    await t.pumpAndSettle();
    await t.tap(find.text('Gone Soon').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Book details'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(slab('Delete this book and its map'), 200,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await t.tap(slab('Delete this book and its map'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 800));
    expect(find.text('Gone Soon is gone.'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(s.lib.book(b.id), isNotNull);
  });

  testWidgets('the same book twice', (t) async {
    final s = await start(t, const Size(390, 800), 1, Dark.never);
    final a = s.addBook(title: 'Red Rising', chapter: 3), b = s.addBook(title: 'Red rising!', chapter: 9, author: 'Pierce Brown');
    final darrow = s.addPerson(a, 'Darrow', about: 'a miner'), eo = s.addPerson(a, 'Eo');
    final twin = s.addPerson(b, 'Darrow', about: 'red hair'), mustang = s.addPerson(b, 'Mustang');
    s.connect(a, darrow, eo, TieType.love, 'husband');
    s.connect(b, twin, mustang, TieType.friend, 'friend');
    s.addPerson(a, 'Sevro');
    expect(s.sameBook('RED RISING', except: a.id), b);

    final keep = s.joinBooks(b, a);
    expect(s.lib.books.where((x) => x.title.toLowerCase().startsWith('red rising')), [keep]);
    expect(keep.chapter, 9);
    expect(keep.author, 'Pierce Brown');
    final cast = s.cast(keep);
    expect(cast.people.map((p) => p.name).toSet(), {'Darrow', 'Eo', 'Mustang', 'Sevro'});
    final d = cast.people.singleWhere((p) => p.name == 'Darrow');
    expect(d.about, allOf(contains('miner'), contains('red hair')));
    expect(cast.tiesOf(d.id).length, 2);
    s.undo();
    expect(s.lib.books.where((x) => x.title.toLowerCase().startsWith('red rising')).length, 2);
    expect(s.lib.people.where((p) => p.name == 'Darrow').length, 2);

    // Adding it again opens the one you have.
    await t.pumpAndSettle();
    await t.scrollUntilVisible(slab('Add a book'), 200, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(slab('Add a book'));
    await t.pumpAndSettle();
    final n = s.lib.books.length;
    await t.enterText(field('Title'), 'red rising');
    await t.pumpAndSettle();
    await t.tap(slab('Open it'));
    await t.pumpAndSettle();
    expect(s.lib.books.length, n);
    expect(find.byType(MapView), findsOneWidget);
  });
}

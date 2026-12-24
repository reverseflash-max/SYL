// Release checks: every main screen at large text on a small phone, the
// first run from an empty shelf, a book with no chapter count, and a big
// library.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/sample.dart';
import 'package:syl_next/core/shield.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/main.dart';

import 'fonts.dart';

Future<Store> _pump(WidgetTester t, Store store,
    {Size size = const Size(360, 740), double text = 1.0, ThemeChoice theme = ThemeChoice.ink}) async {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  store.lib.settings.theme = theme;
  await t.pumpWidget(SylApp(store: store));
  await t.pumpAndSettle();
  return store;
}

Future<void> _tapLabel(WidgetTester t, String label) async {
  await t.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}')).first);
  await t.pumpAndSettle();
}

Future<void> _tapText(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  for (final scale in [1.0, 1.35]) {
    for (final theme in [ThemeChoice.ink, ThemeChoice.paper]) {
      testWidgets('every screen fits a small phone, text x$scale, ${theme.name}', (t) async {
        final store = await _pump(t, Store(library: sampleLibrary(), persist: false),
            text: scale, theme: theme);
        await t.drag(find.byType(CustomScrollView), const Offset(0, -900));
        await t.pumpAndSettle();
        await t.drag(find.byType(CustomScrollView), const Offset(0, 900));
        await t.pumpAndSettle();

        await _tapLabel(t, 'Your year in reading');
        await t.drag(find.byType(ListView).first, const Offset(0, -900));
        await t.pumpAndSettle();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();

        await _tapLabel(t, 'Settings');
        await t.scrollUntilVisible(find.byType(Switch), 200,
            scrollable: find.byType(Scrollable).first);
        await t.tap(find.byType(Switch));
        await t.pumpAndSettle();
        await t.drag(find.byType(ListView).first, const Offset(0, -900));
        await t.pumpAndSettle();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();

        await _tapText(t, 'Open the margin');
        await t.tapAt(const Offset(20, 20));
        await t.pumpAndSettle();
        await t.tap(find.textContaining('Codex'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField).first, 'Stri');
        await t.pumpAndSettle();
        await t.tap(find.text('Strider').first);
        await t.pumpAndSettle();
        await t.drag(find.byType(ListView).first, const Offset(0, -1200));
        await t.pumpAndSettle();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();

        // Sheets: chapter picker, finish, ask, note editor.
        await _tapLabel(t, 'Chapter 12');
        await t.tapAt(const Offset(20, 20));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('More'));
        await t.pumpAndSettle();
        await t.tap(find.text('I finished it'));
        await t.pumpAndSettle();
        expect(find.text('Mark it finished'), findsOneWidget);
        await t.tapAt(const Offset(20, 20));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('More'));
        await t.pumpAndSettle();
        await t.tap(find.text('Edit book'));
        await t.pumpAndSettle();
        expect(find.text('Edit book'), findsOneWidget);
        expect(store.lib.books.length, 5);
      });
    }
  }

  testWidgets('first run: empty shelf to first note', (t) async {
    final store = await _pump(t, Store(persist: false), text: 1.35);
    expect(find.text('How SYL works'), findsOneWidget);
    await _tapText(t, 'Add the book you\'re reading');
    await t.enterText(find.widgetWithText(TextField, 'Title'), 'The Name of the Wind');
    await t.enterText(find.widgetWithText(TextField, 'Author'), 'Patrick Rothfuss');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Add to the shelf'), 200,
        scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Add to the shelf'));
    await t.pumpAndSettle();
    expect(store.lib.books.single.chapters, isNull);

    await _tapText(t, 'Open the margin');
    expect(find.text('An empty margin.'), findsOneWidget);
    expect(find.text('Start ch. 1'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '@Kvothe tells his story at the Waystone');
    await t.pump();
    await t.tap(find.bySemanticsLabel('Save note'));
    await t.pumpAndSettle();
    final b = store.lib.books.single;
    expect(b.ribbon, 1);
    expect(store.lib.entries.single.name, 'Kvothe');
    // No chapter count: the ribbon can keep going.
    await t.tap(find.text('Read ch. 2'));
    await t.pumpAndSettle();
    expect(b.ribbon, 2);
    expect(find.text('New here?'), findsOneWidget);
    await t.tap(find.text('Waystone'));
    await t.pumpAndSettle();
    await t.tap(find.text('Place'));
    await t.pumpAndSettle();
    expect(store.lib.entries.map((e) => e.name), contains('Waystone'));
  });

  test('a big library stays fast', () {
    final lib = sampleLibrary();
    final b = lib.book('b_fellowship')!..chapters = 400..ribbon = 300;
    for (var i = 0; i < 300; i++) {
      lib.entries.add(Entry(
          id: 'x$i', world: b.world, name: 'Person$i Surname', aliases: ['Person$i'],
          bookId: b.id, chapter: 1 + i));
    }
    for (var i = 0; i < 3000; i++) {
      lib.notes.add(Note(
          id: 'y$i', bookId: b.id, chapter: 1 + i % 400,
          text: 'Person${i % 300} meets Person${(i * 7) % 300} near Bree, and Frodo watches.'));
    }
    final sw = Stopwatch()..start();
    final lens = Lens(lib, b);
    lens.recentEntries();
    lens.companions('x1');
    Recap.build(lens);
    sw.stop();
    expect(lens.visibleNotes.length, greaterThan(2000));
    // Generous for CI machines; on a phone this is a few frames.
    expect(sw.elapsedMilliseconds, lessThan(1500), reason: '${sw.elapsedMilliseconds} ms');
    // ignore: avoid_print
    print('Lens over 3,000 notes and 300 entries: ${sw.elapsedMilliseconds} ms');
  });

  testWidgets('tapping a name suggestion completes it', (t) async {
    final store = await _pump(t, Store(library: sampleLibrary(), persist: false));
    await _tapText(t, 'Open the margin');
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    await t.tap(find.byType(TextField).last);
    await t.enterText(find.byType(TextField).last, 'Then Glor');
    await t.pumpAndSettle();
    await t.tap(find.text('Glorfindel').last);
    await t.pumpAndSettle();
    final field = t.widget<TextField>(find.byType(TextField).last);
    expect(field.controller!.text, 'Then Glorfindel ');
    expect(store.lib.books.isNotEmpty, isTrue);
  });

  test('a book moved into a series takes its Codex along', () {
    final st = Store(persist: false);
    final b = st.addBook(title: 'Alone');
    st.setRibbon(b, 1);
    final e = st.addEntry(b, 'Kaladin', EntryKind.person);
    st.updateBook(b, (x) => x.series = 'Stormlight');
    expect(e.world, b.world);
    expect(st.lens(b).view(e.id), isNotNull);
  });

  test('a file that is not a SYL backup is refused', () {
    final st = Store(persist: false);
    expect(() => st.importJson('{"books": []}'), throwsFormatException);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/models.dart';
import 'package:mobile/state/library_store.dart';
import 'package:mobile/theme/syl_theme.dart';
import 'package:mobile/ui/entity_screen.dart';
import 'package:mobile/ui/home_shell.dart';
import 'package:mobile/ui/map_screen.dart';
import 'package:mobile/ui/sheets.dart';
import 'package:provider/provider.dart';

const meta = EntityMeta(firstSeen: '2026-10-01', lastUpdated: '2026-10-01T10:00:00');
Fact f(String t, int ch) => Fact(id: '$t$ch', text: t, chapter: ch, timestamp: '2026-10-01T10:00:00');
Entity e(String name, {String type = 'Character', String? book = 'Mistborn', int from = 1, List<Fact> facts = const [], Lore lore = const Lore()}) =>
    Entity(id: slugify(name), name: name, type: type, book: book, discoveryChapter: from, facts: facts, lore: lore, meta: meta);
Relationship link(String a, String b, String type, [int? ch]) =>
    Relationship(source: a, target: b, type: type, chapter: ch, createdAt: '2026-10-01T10:00:00');

/// Mistborn, read up to chapter 5; Elend first appears in chapter 8.
LibraryStore library({Lore lore = const Lore()}) => LibraryStore.memory(
      entities: [
        e('Vin', facts: [f('A thief', 1), f('Hears about Elend', 4)], lore: lore),
        e('Kelsier', from: 2, facts: [f('Trains Vin', 2)]),
        e('Elend', from: 8, facts: [f('Meets Vin', 8)]),
      ],
      relationships: [link('kelsier', 'vin', 'Mentor', 2), link('elend', 'vin', 'Friend')],
      settings: const AppSettings(currentBook: 'Mistborn'),
      books: const [Book(id: 'mistborn', title: 'Mistborn', chapter: 5, totalChapters: 6)],
    );

Future<void> show(WidgetTester tester, LibraryStore store, Widget home) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider<LibraryStore>.value(
    value: store,
    child: MaterialApp(theme: Syl.theme(googleFonts: false), home: home),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('an entry past your chapter is not linked, mentioned or listed', () async {
    final store = library();
    final vin = store.byId('vin')!;
    expect(store.linksFor('vin').map((r) => r.type), ['Mentor']);
    expect(store.mentionsIn(vin), isEmpty);
    expect(store.mentionedBy(vin).map((x) => x.name), ['Kelsier']);
    expect(store.visibleEntities.map((x) => x.name), isNot(contains('Elend')));

    await store.setChapter('Mistborn', 8);
    expect(store.linksFor('vin').length, 2);
    expect(store.mentionsIn(vin).map((x) => x.name), ['Elend']);
  });

  test('lore written from later chapters is hidden, and its tags are not searched', () async {
    final store = library(lore: const Lore(description: 'A rising noble', tags: ['noble'], spoilerLimitChapter: 9));
    expect(store.loreFor(store.byId('vin')!).isEmpty, isTrue);
    expect(store.search('noble'), isEmpty);
    await store.setChapter('Mistborn', 9);
    expect(store.loreFor(store.byId('vin')!).description, 'A rising noble');
    expect(store.search('noble').single.name, 'Vin');
  });

  test('removing a book keeps the shield on its entries, also after a reload or adding it again', () async {
    final store = library();
    await store.deleteBook('mistborn');
    expect(store.isHidden(store.byId('elend')!), isTrue);
    await store.tidyBooks();
    expect(store.bookList, isEmpty); // it stays removed
    expect(AppSettings.fromJson(store.settings.toJson()).removedBooks, {'mistborn': 5});

    await store.addBook(title: 'Mistborn', status: 'want');
    expect(store.chapterFor('Mistborn'), 5);
    expect(store.settings.removedBooks, isEmpty);
  });

  test('names are found in any alphabet, and "the" is nobody\'s name', () {
    final notes = e('Notes', facts: [
      f('Éowyn rode with the king to see Manwë', 1),
      f('Samwise saw Minas Morgul', 1),
      f('Vinegar was served', 1),
    ]);
    final store = LibraryStore.memory(entities: [
      notes,
      e('Éowyn'), e('Manwë'), e('Samwise Gamgee'), e('Vin'), e('King Dain'),
      e('The One Ring', type: 'Item'), e('Minas Tirith', type: 'Location'),
    ]);
    expect(store.mentionsIn(notes).map((x) => x.name), unorderedEquals(['Éowyn', 'Manwë', 'Samwise Gamgee']));
  });

  testWidgets('the map, the entry page and the fact sheet never name it either', (tester) async {
    final store = library(lore: const Lore(description: 'A rising noble', spoilerLimitChapter: 9));
    await show(tester, store, const Scaffold(body: MapScreen()));
    expect(find.text('Vin'), findsWidgets);
    expect(find.text('Elend'), findsNothing);
    expect(find.text('1 link still below'), findsOneWidget);

    await show(tester, store, const EntityScreen(entityId: 'vin'));
    expect(find.text('Lore from later chapters'), findsOneWidget);
    expect(find.text('A rising noble'), findsNothing);
    expect(find.text('Elend'), findsNothing);

    await show(tester, store, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showQuickAdd(c), child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'About'), 'el');
    await tester.pumpAndSettle();
    expect(find.text('Kelsier'), findsOneWidget);
    expect(find.text('Elend'), findsNothing);
  });

  testWidgets('Wikidata\'s description and other names wait behind a tap until the book is finished', (tester) async {
    final store = library();
    await store.updateEntity(store.byId('kelsier')!.copyWith(
        facts: [], external: const ExternalData(description: 'the Survivor', aliases: ['Lord of Scars'])));
    expect(store.search('scars'), isEmpty);
    expect(store.search('lord of scars').single.name, 'Kelsier');

    await show(tester, store, const EntityScreen(entityId: 'kelsier'));
    expect(find.text('The Survivor'), findsNothing);
    expect(find.textContaining('Lord of Scars'), findsNothing);
    await tester.tap(find.text('Wikidata description (may spoil)'));
    await tester.pumpAndSettle();
    expect(find.text('The Survivor'), findsOneWidget);
    expect(find.text('Also: Lord of Scars'), findsOneWidget);
    await tester.tap(find.text('Hide Wikidata description'));
    await tester.pumpAndSettle();
    expect(find.text('The Survivor'), findsNothing);

    await show(tester, store, const HomeShell());
    expect(find.text('the Survivor'), findsNothing);

    await store.finishBook(store.currentBook!);
    await show(tester, store, const EntityScreen(entityId: 'kelsier'));
    expect(find.text('The Survivor'), findsOneWidget);
    expect(find.text('Wikidata description (may spoil)'), findsNothing);
    expect(store.search('scars').single.name, 'Kelsier');
  });

  testWidgets('finishing the last chapter finishes the book, and Undo takes it back', (tester) async {
    final store = library();
    await show(tester, store, const HomeShell());
    await tester.tap(find.text('I finished ch. 5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I finished the book'));
    await tester.pumpAndSettle();
    expect(store.currentBook!.status, 'finished');
    expect(store.currentBook!.finishedAt, isNotNull);
    expect(store.currentBook!.chapter, 6);
    expect(store.readingStats.readToday, isTrue);
    expect(find.text('Pick your next book'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.currentBook!.status, 'reading');
    expect(store.currentBook!.finishedAt, isNull);
    expect(find.text('I finished the book'), findsOneWidget);
  });
}

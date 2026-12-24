import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syl_next/core/sample.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/main.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<Store> pumpApp(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final store = Store(library: sampleLibrary(), persist: false);
    await t.pumpWidget(SylApp(store: store));
    await t.pumpAndSettle();
    return store;
  }

  testWidgets('shelf, book, entry and codex open; folded notes never show', (t) async {
    final store = await pumpApp(t);
    expect(find.text('The Fellowship of the Ring'), findsWidgets);
    await t.tap(find.text('Open the margin'));
    await t.pumpAndSettle();
    // The recap appears: last opened yesterday.
    expect(find.text('PREVIOUSLY'), findsOneWidget);
    await t.tapAt(const Offset(20, 20)); // close the recap
    await t.pumpAndSettle();
    expect(find.textContaining('folded away'), findsOneWidget);
    expect(find.textContaining('Moria'), findsNothing);
    expect(find.textContaining('council'), findsNothing);

    // Turn the page.
    await t.tap(find.text('Read ch. 13'));
    await t.pumpAndSettle();
    expect(store.lib.book('b_fellowship')!.ribbon, 13);

    // Codex.
    await t.tap(find.textContaining('Codex'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'Ara');
    await t.pumpAndSettle();
    await t.tap(find.text('Strider').first);
    await t.pumpAndSettle();
    expect(find.textContaining('Also Aragorn'), findsOneWidget);
    expect(find.text('IN A LINE · PINNED'), findsOneWidget);
  });

  testWidgets('writing a note with @ adds to the codex', (t) async {
    final store = await pumpApp(t);
    await t.tap(find.text('Open the margin'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(20, 20)); // close the recap
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Elrond says @Arwen is near');
    await t.pump();
    await t.tap(find.bySemanticsLabel('Save note'));
    await t.pumpAndSettle();
    expect(store.lib.entries.any((e) => e.name == 'Arwen'), isTrue);
    expect(find.text('New here?'), findsOneWidget);
    expect(find.text('Elrond'), findsOneWidget);
  });

  testWidgets('year and settings screens render', (t) async {
    await pumpApp(t);
    await t.tap(find.bySemanticsLabel('Your year in reading'));
    await t.pumpAndSettle();
    expect(find.text('YOUR YEAR IN READING'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Settings'));
    await t.pumpAndSettle();
    expect(find.text('Ask your notes'), findsOneWidget);
  });
}

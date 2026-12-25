// Runs on a real Android in CI: the app's own first launch, saving, reopening,
// and the parts that only exist on a phone (reading a photographed page).

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/main.dart';
import 'package:syl_next/platform/page_reader.dart';
import 'package:syl_next/ui/widgets.dart';

Finder _field(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Field && w.label == label), matching: find.byType(TextField));
Finder _slab(String label) => find.byWidgetPredicate((w) => w is Slab && w.label == label);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t) => t.pumpAndSettle(const Duration(milliseconds: 100));
  Future<void> shot(WidgetTester t, String name) async {
    await settle(t);
    await binding.takeScreenshot(name);
  }

  testWidgets('add someone, close the app, find them again', (t) async {
    final store = Store();
    await store.load();
    expect(store.hasSamples, isTrue);
    await t.pumpWidget(SylApp(store: store));
    await binding.convertFlutterSurfaceToImage();
    await shot(t, '1-shelf');
    await t.tap(find.text('The Fellowship of the Ring').last);
    await shot(t, '2-map');
    await t.tap(_slab('Someone new'));
    await settle(t);
    await t.enterText(_field('Name'), 'halbarad');
    await t.enterText(_field('What do you know so far?'), 'ranger, dark hair, friend of strider');
    await shot(t, '3-someone-new');
    await t.tap(_slab('Put Halbarad on the map'));
    await shot(t, '4-on-the-map');
    await store.flush();
    expect(store.saveError, isNull);

    // A second start reads the same file.
    final again = Store();
    await again.load();
    final who = again.lib.people.singleWhere((p) => p.name == 'Halbarad');
    expect(again.lib.ties.where((x) => x.touches(who.id)).single.touches('s_strider'), isTrue);
  });

  testWidgets('reads names off a photographed page', (t) async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..drawColor(const Color(0xFFFFFFFF), BlendMode.src);
    (TextPainter(
      text: const TextSpan(
          text: 'The rain had stopped when Marla came in.\n“Sit down,” said Tobin Vane, and\nMarla sat down without a word.',
          style: TextStyle(color: Color(0xFF000000), fontSize: 44)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 1000))
        .paint(c, const Offset(40, 60));
    final img = await rec.endRecording().toImage(1080, 500);
    final f = File('${(await getTemporaryDirectory()).path}/page.png');
    await f.writeAsBytes((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    final page = await readPage(f.path);
    expect(page, contains('Marla'));
    final store = Store(persist: false);
    final found = store.newcomersIn(store.addBook(title: 'x'), page);
    expect(found.map((n) => n.name), containsAll(['Marla', 'Tobin Vane']));
  });
}

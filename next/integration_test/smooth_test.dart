// How long frames take on a real Android with a crowd on the map: panning,
// zooming, opening someone, and dragging back through the chapters. Built in
// profile mode, so this is the speed readers get. An emulator draws without a
// real graphics chip, so only the "work" half says anything about a phone.

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syl_next/core/store.dart';
import 'package:syl_next/main.dart';
import 'package:syl_next/ui/map_view.dart';
import 'package:syl_next/ui/widgets.dart';

import '../test/big_book.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('frames on a map of 84', (t) async {
    final s = Store(persist: false);
    await s.load();
    s.removeSamples();
    final b = bigBook(s, 84);
    await t.pumpWidget(SylApp(store: s));
    await t.pumpAndSettle();
    await t.tap(find.text(b.title).last);
    await t.pumpAndSettle();
    final map = t.state<MapViewState>(find.byType(MapView));
    final box = t.getRect(find.byType(MapView));

    final seen = <FrameTiming>[];
    void note(List<FrameTiming> l) => seen.addAll(l);
    SchedulerBinding.instance.addTimingsCallback(note);
    Future<void> time(String what, Future<void> Function() doing) async {
      await t.pump(const Duration(milliseconds: 1200));
      seen.clear();
      await doing();
      // Timings arrive up to a second late.
      await t.pump(const Duration(milliseconds: 1200));
      String ms(Iterable<Duration> d) {
        final l = [for (final x in d) x.inMicroseconds / 1000]..sort();
        if (l.isEmpty) return 'none';
        String at(double q) => l[((l.length - 1) * q).round()].toStringAsFixed(1);
        return 'half under ${at(.5)} ms, 95% under ${at(.95)} ms, worst ${at(1)} ms';
      }

      // ignore: avoid_print
      print('SMOOTH $what: ${seen.length} frames. Work: ${ms(seen.map((f) => f.buildDuration))}. '
          'Drawing: ${ms(seen.map((f) => f.rasterDuration))}.');
    }

    Future<void> pan() async {
      for (final by in const [Offset(-160, -120), Offset(200, 90), Offset(-120, 160), Offset(90, -140)]) {
        await t.timedDragFrom(box.center, by, const Duration(milliseconds: 600), frequency: 120);
      }
    }

    Future<void> pinch(double from, double to) async {
      final a = await t.startGesture(box.center - Offset(from, 0), pointer: 7);
      final c = await t.startGesture(box.center + Offset(from, 0), pointer: 8);
      for (var i = 1; i <= 60; i++) {
        final x = from + (to - from) * i / 60;
        await a.moveTo(box.center - Offset(x, 0));
        await c.moveTo(box.center + Offset(x, 0));
        await t.pump(const Duration(milliseconds: 10));
      }
      await a.up();
      await c.up();
    }

    await time('zooming in', () => pinch(40, 170));
    await time('panning close up', pan);
    await time('zooming out', () => pinch(170, 40));
    map.fit();
    await t.pumpAndSettle();
    await time('panning everyone', pan);
    final one = s.cast(b).people.first;
    map.fit();
    await t.pumpAndSettle();
    await time('opening someone', () async {
      await t.tapAt(map.toScreen(Offset(one.x!, one.y!)));
      await t.pumpAndSettle();
    });
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byWidgetPredicate((w) => w is Slab && (w.semantics ?? '').startsWith('You are on chapter')));
    await t.pumpAndSettle();
    await t.tap(find.byWidgetPredicate((w) => w is Slab && w.label == 'Look back'));
    await t.pumpAndSettle();
    final bar = t.getRect(find.byType(Slider));
    await time('dragging back to chapter 2', () => t.timedDragFrom(
        Offset(bar.right - 26, bar.center.dy), Offset(-bar.width + 60, 0), const Duration(milliseconds: 1500), frequency: 120));
    SchedulerBinding.instance.removeTimingsCallback(note);
    expect(t.takeException(), isNull);
  });
}

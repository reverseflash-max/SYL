// Draws the launcher icon, web icons and store graphics with the app's own
// scissors. Run from next/: flutter test tools/draw_art.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syl_next/core/cast.dart';
import 'package:syl_next/core/looks.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/sample.dart';
import 'package:syl_next/ui/face.dart';
import 'package:syl_next/ui/theme.dart';

import '../test/fonts.dart';

const _ground = Color(0xFFF3B73E);

/// Three people from a book. [unit] is the width of the whole group.
void _trio(Canvas c, Offset middle, double unit) {
  Look look(String name, String words, int cloth, [int? skin]) =>
      buildLook(name, Kind.person, words, {'clothes': cloth, 'skin': ?skin});
  void put(Look l, double x, double y, double k) {
    c.save();
    c.translate(middle.dx + x * unit, middle.dy + y * unit);
    c.scale(unit / 100 * k);
    c.drawPicture(lookPicture(l, Kind.person));
    c.restore();
  }

  put(look('Gandalf', 'old wizard, long grey beard', 0, 0), -.25, -.07, .58);
  put(look('Alice', 'long black hair', 4, 3), .25, -.03, .56);
  put(look('Vin', 'thief, red hair', 1, 1), 0, .12, .68);
}

Future<void> _save(String path, int w, int h, void Function(Canvas) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final img = await rec.endRecording().toImage(w, h);
  final d = await img.toByteData(format: ui.ImageByteFormat.png);
  await (File(path)..createSync(recursive: true)).writeAsBytes(d!.buffer.asUint8List());
}

void main() {
  testWidgets('art', (t) async {
    await t.runAsync(() async {
      await loadAppFonts();
      Future<void> square(String path, int px, double share, {bool ground = true}) => _save(path, px, px, (c) {
            if (ground) c.drawColor(_ground, BlendMode.src);
            _trio(c, Offset(px / 2, px / 2), px * share);
          });
      const res = 'android/app/src/main/res';
      for (final (d, k) in const [('mdpi', 1.0), ('hdpi', 1.5), ('xhdpi', 2.0), ('xxhdpi', 3.0), ('xxxhdpi', 4.0)]) {
        await square('$res/mipmap-$d/ic_launcher.png', (48 * k).round(), .92);
        // Launchers crop this to a circle, a squircle or whatever they like.
        await square('$res/mipmap-$d/ic_launcher_foreground.png', (108 * k).round(), .62, ground: false);
      }
      await square('web/favicon.png', 32, .98);
      for (final px in const [192, 512]) {
        await square('web/icons/Icon-$px.png', px, .92);
        await square('web/icons/Icon-maskable-$px.png', px, .74);
      }
      await square('store/icon-512.png', 512, .92);

      final lib = sampleLibrary();
      await _save('store/feature-graphic.png', 1024, 500, (c) {
        final p = Paper(0, dark: false);
        c.drawColor(p.ground, BlendMode.src);
        void put(String s, TextStyle st, Offset o) =>
            (TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr)..layout()).paint(c, o);
        put('Who is this again?', sign(104, color: p.ink), const Offset(52, 44));
        put('SYL keeps a map of everyone in your book.', text(34, weight: FontWeight.w700, color: p.ink), const Offset(56, 164));
        final book = lib.books.first;
        final cast = Cast(lib, book);
        final row = [for (final x in cast.find('')) if (x.kind == Kind.person) x].take(18).toList();
        for (var r = 0; r < 2; r++) {
          for (var i = 0; i < 9; i++) {
            c.save();
            c.translate(60.0 + i * 113 + (r == 0 ? 0 : 0) + (r.isOdd ? 0 : 28), 322.0 + r * 112);
            c.scale(1.38);
            c.drawPicture(lookPicture(cast.look(row[r * 9 + i]), Kind.person));
            c.restore();
          }
        }
      });
    });
  });
}

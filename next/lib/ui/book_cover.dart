// A book seen from the front: its real cover if SYL has it, or one cut from
// its own paper with its own people on it.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/model.dart';
import 'face.dart';
import 'theme.dart';
import 'widgets.dart';

class BookCover extends StatelessWidget {
  const BookCover(this.book, {super.key, required this.width});
  final Book book;
  final double width;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final art = store.cover(book);
    return DrawnCover(
      title: book.title,
      author: book.author,
      hue: book.hue,
      width: width,
      bytes: art,
      cast: art == null ? store.cast(book) : null,
    );
  }
}

class DrawnCover extends StatelessWidget {
  const DrawnCover({super.key, required this.title, this.author = '', required this.hue, required this.width, this.bytes, this.cast});
  final String title, author;
  final int hue;
  final double width;
  final Uint8List? bytes;
  final Cast? cast;

  @override
  Widget build(BuildContext context) {
    final p = Paper(hue, dark: false);
    final h = width * 1.5;
    final people = [
      if (cast != null)
        for (final x in cast!.find('')) if (x.kind == Kind.person) x
    ].take(1).toList();
    Widget drawn() => Stack(fit: StackFit.expand, children: [
          ColoredBox(color: p.ground),
          Positioned(left: 0, right: 0, bottom: 0, height: h * .4, child: ClipPath(clipper: const _Hill(), child: ColoredBox(color: p.land))),
          for (final x in people)
            Positioned(
              left: width * .14,
              bottom: 0,
              child: Face(cast!.look(x), size: width * .76),
            ),
          Positioned(
            left: width * .12,
            right: width * .07,
            top: h * .06,
            height: h * .44,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width * .81,
                child: Text(title,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: sign(width * (title.length > 18 ? .15 : .19), color: p.ink)),
              ),
            ),
          ),
        ]);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: h,
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: Cut(title.length + 3, 2.5)),
          child: Stack(fit: StackFit.expand, children: [
            if (bytes case final b?)
              Image.memory(b, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => drawn())
            else
              drawn(),
            // The crease where a cover folds.
            Positioned(left: width * .045, top: 0, bottom: 0, width: 2, child: const ColoredBox(color: Color(0x30000000))),
          ]),
        ),
      ),
    );
  }
}

class _Hill extends CustomClipper<Path> {
  const _Hill();
  @override
  Path getClip(Size s) => Path()
    ..addPolygon([Offset(0, s.height * .3), Offset(s.width * .4, 0), Offset(s.width, s.height * .42), Offset(s.width, s.height), Offset(0, s.height)], true);
  @override
  bool shouldReclip(_Hill o) => false;
}

/// The paper closest to a cover, so a book opens in its own colour.
Future<int?> paperFor(Uint8List cover) async {
  try {
    final codec = await ui.instantiateImageCodec(cover, targetWidth: 24, targetHeight: 36);
    final image = (await codec.getNextFrame()).image;
    final px = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
    codec.dispose();
    const hues = [40.0, 12.0, 192.0, 95.0, 342.0];
    final score = List.filled(5, 0.0);
    var colour = 0.0;
    final n = px.lengthInBytes ~/ 4;
    for (var i = 0; i < n; i++) {
      final c = HSVColor.fromColor(
          Color.fromARGB(255, px.getUint8(i * 4), px.getUint8(i * 4 + 1), px.getUint8(i * 4 + 2)));
      final w = c.saturation * c.value;
      if (w < .15) continue;
      colour += w;
      var best = 0;
      var bestD = 999.0;
      for (var k = 0; k < 5; k++) {
        final d = (c.hue - hues[k]).abs();
        final around = d > 180 ? 360 - d : d;
        if (around < bestD) {
          bestD = around;
          best = k;
        }
      }
      score[best] += w;
    }
    // A black and white cover gets slate.
    if (colour < n * .07) return 5;
    return score.indexOf(score.reduce((a, b) => a > b ? a : b));
  } catch (_) {
    return null;
  }
}

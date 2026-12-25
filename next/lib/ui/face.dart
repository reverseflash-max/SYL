// Portraits in cut paper.
//
// Every shape is a polygon with a few straight snips instead of a smooth
// curve, the way scissors leave it, and each face is lit from one side so
// the shadow's edge draws the nose. Nothing here is an image: it is all
// drawn from a Look, at any size.

import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/looks.dart';
import '../core/model.dart';

const skinPaper = [
  Color(0xFFF0C69A), Color(0xFFF2AE9B), Color(0xFFC97F4E), Color(0xFF8A5537), //
  Color(0xFF5A3A2C), Color(0xFFE9E6DF), Color(0xFF9DB06A), Color(0xFFA9B4BC),
];
const _skinShade = [
  Color(0xFFDDA272), Color(0xFFDD8A75), Color(0xFFAA643A), Color(0xFF6C3F27), //
  Color(0xFF422820), Color(0xFFC6C3BD), Color(0xFF7A8E4B), Color(0xFF87939C),
];
const hairPaper = [
  Color(0xFF231E22), Color(0xFF6B3F24), Color(0xFFC8451F), Color(0xFFE9B73C), //
  Color(0xFF9A9A98), Color(0xFFF4F2EC), Color(0xFF2F6FA8), Color(0xFF4E8B4A),
];
const clothPaper = [
  Color(0xFF1F5566), Color(0xFFB8402A), Color(0xFFE0A526), //
  Color(0xFF3E6B47), Color(0xFF6A3F63), Color(0xFF34343E),
];
const _white = Color(0xFFFBFAF5);
const _dark = Color(0xFF1C191B);
const _gold = Color(0xFFEDB62F);

Color _shade(Color c, [double k = .82]) => Color.from(alpha: c.a, red: c.r * k, green: c.g * k, blue: c.b * k);

Path _poly(List<double> p) {
  final path = Path()..moveTo(p[0], p[1]);
  for (var i = 2; i < p.length; i += 2) {
    path.lineTo(p[i], p[i + 1]);
  }
  return path..close();
}

/// An oval as scissors would cut it.
Path _snip(double cx, double cy, double rx, double ry, int n, Random r, [double jit = .05, double turn = 0]) {
  final path = Path();
  for (var i = 0; i < n; i++) {
    final a = turn + (i + r.nextDouble() * .3) / n * 2 * pi;
    final k = 1 + (r.nextDouble() - .5) * 2 * jit;
    final x = cx + cos(a) * rx * k, y = cy + sin(a) * ry * k;
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  return path..close();
}

Path _mirror(Path p) => p.transform((Matrix4.identity()..scaleByDouble(-1, 1, 1, 1)).storage);

typedef _Bit = (Path, Color);

/// Draws a face in a box from (-50,-62) to (50,50). [edge] is the paper
/// border that lifts it off the map.
void paintLook(Canvas canvas, Look l, Kind kind, {Color edge = _white, bool border = true, Color? cloth}) {
  final under = <_Bit>[], over = <_Bit>[];
  Path? head;
  if (kind == Kind.person) {
    head = _person(l, under, over, cloth ?? clothPaper[l.clothes]);
  } else {
    _sign(l, kind, over);
  }
  if (border) {
    final e = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 2;
    for (final b in [...under, if (head != null) (head, edge), ...over]) {
      canvas.drawPath(b.$1, e);
    }
  }
  final f = Paint();
  for (final b in under) {
    canvas.drawPath(b.$1, f..color = b.$2);
  }
  if (head != null) _features(canvas, l, head);
  for (final b in over) {
    canvas.drawPath(b.$1, f..color = b.$2);
  }
  if (head != null) _extras(canvas, l);
}

/// Fills [under] with what sits behind the face and [over] with what sits on
/// top. Returns the head.
Path _person(Look l, List<_Bit> under, List<_Bit> over, Color cloth) {
  final r = Random(l.seed);
  final hc = hairPaper[l.hairColor], hs = _shade(hc);
  final skin = _skinShade[l.skin];

  final head = switch (l.shape) {
    Shape.oval => _poly([-12, -27, 3, -29, 15, -24, 21, -12, 21, 4, 16, 17, 7, 27, -5, 28, -15, 19, -21, 5, -21, -12]),
    Shape.round => _poly([-13, -25, 2, -27, 16, -23, 24, -11, 25, 4, 20, 17, 9, 25, -7, 26, -19, 18, -25, 5, -24, -11]),
    Shape.long => _poly([-11, -28, 4, -29, 14, -24, 18, -11, 18, 7, 13, 22, 5, 32, -5, 32, -13, 22, -18, 7, -18, -12]),
    Shape.square => _poly([-17, -26, 2, -28, 18, -25, 22, -13, 22, 8, 19, 20, 11, 27, -10, 27, -19, 20, -22, 8, -22, -13]),
    Shape.heart => _poly([-15, -26, 3, -28, 17, -24, 23, -11, 20, 4, 12, 18, 3, 28, -3, 28, -13, 17, -21, 4, -23, -11]),
  };

  // Behind the head.
  switch (l.hair) {
    case Hair.long:
      under.add((_poly([-24, -22, -10, -34, 12, -34, 25, -22, 30, 4, 32, 36, 18, 41, -17, 41, -32, 37, -30, 5]), hs));
    case Hair.waves:
      under.add((_poly([-22, -26, 0, -36, 22, -27, 31, -14, 27, -2, 34, 10, 28, 20, 33, 31, 17, 35, -16, 35, -33, 31, -28, 20, -34, 9, -27, -2, -31, -14]), hs));
    case Hair.bob:
      under.add((_poly([-23, -26, 0, -35, 23, -26, 30, -8, 31, 19, 19, 23, -19, 23, -31, 19, -30, -8]), hs));
    case Hair.bun:
      under.add((_snip(5, -38, 11, 10, 8, r), hs));
    case Hair.braids:
      final braid = _poly([-21, 4, -31, 9, -27, 16, -33, 22, -28, 29, -33, 36, -26, 45, -19, 40, -22, 33, -17, 27, -21, 20, -16, 13]);
      under.add((braid, hs));
      under.add((_mirror(braid), hs));
    case Hair.curls:
      for (final p in const [(-22, -14), (-26, 0), (-22, 13), (22, -14), (26, 0), (22, 13)]) {
        under.add((_snip(p.$1.toDouble(), p.$2.toDouble(), 10, 10, 7, r, .08), hs));
      }
    default:
  }
  if (l.head == Head.hood) {
    under.add((_poly([-6, -46, 9, -44, 27, -28, 34, -2, 36, 30, 42, 50, -42, 50, -36, 30, -34, -2, -27, -26]), _shade(cloth, .72)));
  }
  if (l.head == Head.bonnet) {
    under.add((_poly([-14, -38, 12, -39, 29, -26, 33, -6, 27, 12, -27, 12, -33, -6, -28, -25]), _white));
  }

  // Shoulders and collar.
  under.add((_poly([-40, 50, -34, 36, -13, 27, 13, 27, 34, 35, 40, 50]), cloth));
  switch (l.seed % 4) {
    case 0:
      under.add((_poly([-14, 26, 0, 45, 14, 26, 9, 24, -9, 24]), _white));
    case 1:
      under.add((_poly([-15, 27, -4, 41, 0, 32, 4, 41, 15, 27, 8, 23, -8, 23]), _shade(cloth, .7)));
    case 2:
      under.add((_poly([-13, 28, 0, 34, 13, 28, 11, 22, -11, 22]), _shade(cloth, .74)));
    default:
      under.add((_poly([4, 50, 9, 29, 14, 27, 20, 30, 13, 50]), clothPaper[(l.clothes + 2) % 6]));
  }
  under.add((_poly([-8, 18, 8, 18, 9, 31, 0, 36, -9, 31]), _shade(skin, .9)));
  final ear = l.ears
      ? _poly([-17, -6, -36, -17, -25, 4, -18, 8])
      : _poly([-18, -7, -25, -7, -27, 0, -23, 8, -17, 7]);
  under.add((ear, skinPaper[l.skin]));
  under.add((_mirror(ear), skin));

  // Beard, over the face.
  switch (l.beard) {
    case Beard.short:
      over.add((_poly([-22, 3, -15, 11, -7, 13, 0, 11, 7, 13, 15, 11, 22, 3, 21, 18, 12, 31, 2, 35, -11, 31, -21, 19]), hc));
    case Beard.long:
      over.add((_poly([-22, 2, -14, 11, -6, 12, 0, 10, 6, 12, 14, 11, 22, 2, 23, 21, 17, 36, 9, 44, 3, 57, -4, 47, -12, 42, -19, 32, -23, 18]), hc));
    case Beard.goatee:
      over.add((_poly([-7, 20, 0, 18, 7, 20, 6, 29, 0, 38, -6, 29]), hc));
    case Beard.moustache:
      over.add((_poly([0, 9, 9, 8, 19, 15, 9, 15, 0, 13, -9, 15, -19, 14, -9, 8]), hc));
    default:
  }
  if (l.beard == Beard.short || l.beard == Beard.long) {
    over.add((_poly([-7, 16, 0, 14.5, 7, 16, 4, 20, -4, 20]), const Color(0xFF7A2A22)));
    over.add((_poly([0, 7, 9, 9, 15, 14, 5, 15, 0, 12, -5, 15, -15, 14, -9, 9]), hs));
  }

  // Hair over the forehead.
  switch (l.hair) {
    case Hair.bald:
      break;
    case Hair.crop:
      over.add((_poly([-23, -3, -24, -20, -14, -32, 3, -35, 17, -30, 24, -18, 23, -3, 18, -14, 8, -19, -10, -18, -18, -13]), hc));
    case Hair.side:
      over.add((_poly([-22, 0, -25, -18, -17, -32, 0, -37, 17, -32, 25, -19, 22, 0, 18, -13, 4, -15, -7, -23, -12, -15, -19, -11]), hc));
    case Hair.fringe:
      over.add((_poly([-23, 5, -26, -15, -17, -32, 2, -36, 18, -31, 26, -14, 23, 5, 19, -9, 12, -11, 7, -8, 1, -12, -5, -8, -11, -12, -19, -8]), hc));
    case Hair.spikes:
      over.add((_poly([-23, -2, -31, -14, -24, -18, -29, -31, -17, -29, -14, -42, -4, -33, 5, -45, 10, -32, 22, -38, 20, -27, 31, -24, 24, -16, 27, -5, 21, -4, 16, -15, 4, -17, -10, -16, -18, -12]), hc));
    case Hair.curls:
      for (final p in const [(-17, -20), (-8, -29), (4, -31), (15, -26), (22, -16), (-22, -10), (-1, -21), (10, -20)]) {
        over.add((_snip(p.$1.toDouble(), p.$2.toDouble(), 9, 9, 7, r, .08), hc));
      }
    case Hair.bob:
      over.add((_poly([-24, 12, -28, -10, -18, -31, 1, -36, 19, -31, 28, -10, 24, 12, 21, -7, 13, -14, -3, -15, -14, -9, -20, 0]), hc));
    case Hair.bun:
      over.add((_poly([-22, 0, -24, -18, -13, -32, 3, -35, 18, -29, 24, -17, 22, 0, 18, -11, 3, -23, -14, -15]), hc));
    case Hair.long || Hair.braids || Hair.waves:
      over.add((_poly([-22, 14, -28, 2, -27, -16, -16, -32, 0, -37, 17, -32, 27, -16, 28, 2, 22, 14, 21, -4, 13, -17, 1, -26, -11, -17, -20, -5]), hc));
  }

  switch (l.head) {
    case Head.crown:
      over.add((_poly([-22, -20, -25, -44, -13, -33, -6, -49, 2, -34, 10, -49, 15, -33, 26, -43, 22, -20, 8, -23, -8, -23]), _gold));
      over.add((_poly([-3, -29, 1, -33, 5, -29, 1, -25]), const Color(0xFFB8402A)));
    case Head.circlet:
      over.add((_poly([-23, -15, -9, -20, 0, -16, 9, -20, 23, -15, 23, -19, 9, -24, 0, -21, -9, -24, -23, -19]), _gold));
      over.add((_poly([0, -24, 3.6, -18, 0, -12, -3.6, -18]), _white));
    case Head.pointed:
      over.add((_poly([-38, -13, -17, -21, -12, -40, 3, -66, 9, -57, 17, -55, 13, -45, 18, -21, 38, -15, 22, -10, 0, -14, -22, -9]), _shade(cloth, .8)));
      over.add((_poly([-17, -21, -15, -27, 16, -27, 18, -21, 0, -20]), _gold));
    case Head.hood:
      over.add((_poly([-31, 30, -34, -3, -25, -29, -5, -46, 10, -43, 28, -26, 34, 0, 31, 30, 25, 14, 22, -11, 12, -25, 0, -29, -13, -25, -22, -10, -25, 14]), cloth));
    case Head.helmet:
      over.add((_poly([-26, 9, -27, -14, -17, -33, 0, -40, 17, -33, 27, -14, 26, 9, 19, 5, 18, -9, 4, -12, 3, 6, -3, 6, -4, -12, -18, -9, -19, 5]), const Color(0xFF8E9AA3)));
      over.add((_poly([-3, -40, 3, -40, 5, -12, -5, -12]), const Color(0xFF66727B)));
    case Head.cap:
      over.add((_poly([-25, -13, -26, -24, -14, -35, 6, -37, 22, -30, 26, -17, 36, -12, 24, -11, 0, -15]), cloth));
      over.add((_poly([-25, -13, 0, -19, 26, -17, 40, -10, 22, -10, 0, -14]), _shade(cloth, .7)));
    case Head.topHat:
      over.add((_poly([-32, -17, -19, -21, -21, -56, -8, -59, 20, -57, 18, -21, 33, -19, 28, -14, 0, -17, -28, -12]), _dark));
      over.add((_poly([-19, -21, -20, -29, 18.5, -29, 18, -21]), const Color(0xFFB8402A)));
    case Head.bonnet:
      over.add((_poly([-28, -4, -30, -18, -17, -35, 1, -40, 19, -35, 30, -18, 28, -4, 21, -16, 8, -23, -9, -23, -21, -15]), _white));
      over.add((_poly([-28, -5, -30, -11, -20, -19, -9, -26, 9, -26, 21, -19, 30, -11, 28, -5, 20, -14, 8, -21, -8, -21, -20, -14]), cloth));
    case Head.none:
      break;
  }
  return head;
}

void _features(Canvas c, Look l, Path head) {
  final p = Paint()..color = skinPaper[l.skin];
  c.drawPath(head, p);
  // The shadow side, whose edge is the nose.
  c.save();
  c.clipPath(head);
  final tip = 6.0 + l.nose * 2.4, drop = 5.0 + l.nose;
  c.drawPath(
      _poly([1, -60, 0, -14, tip, drop - 1, tip - 1, drop + 3, 1, drop + 4, 3, 15, 0, 22, 3, 60, 60, 60, 60, -60]),
      p..color = _skinShade[l.skin]);
  if (l.beard == Beard.stubble) {
    c.drawPath(_poly([-30, 7, -13, 13, 0, 11, 13, 13, 30, 7, 30, 50, -30, 50]),
        p..color = hairPaper[l.hairColor].withValues(alpha: .28));
  }
  c.restore();

  final ink = Paint()
    ..color = l.skin == 4 ? const Color(0xFF150F0D) : _dark
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.butt
    ..style = PaintingStyle.stroke;
  const y = -3.0;
  if (l.dead) {
    for (final x in const [-10.0, 11.0]) {
      c.drawLine(Offset(x - 4.5, y - 4.5), Offset(x + 4.5, y + 4.5), ink);
      c.drawLine(Offset(x - 4.5, y + 4.5), Offset(x + 4.5, y - 4.5), ink);
    }
  } else {
    for (final x in const [-10.0, 11.0]) {
      final white = Paint()..color = _white;
      final dot = Paint()..color = _dark;
      switch (l.eyes) {
        case 0:
          c.drawPath(_poly([x - 7, y + 1, x - 1, y - 4, x + 6, y, x + 1, y + 4]), white);
          c.drawCircle(Offset(x, y), 2.8, dot);
        case 1:
          c.drawPath(_poly([x - 6, y - 2, x + 6, y - 2, x + 5, y + 3, x - 4, y + 4]), white);
          c.drawCircle(Offset(x + .6, y), 2.6, dot);
          c.drawLine(Offset(x - 7, y - 2.4), Offset(x + 7, y - 2.4), ink..strokeWidth = 2);
        case 2:
          c.drawPath(_poly([x - 5.5, y, x - 2, y - 5, x + 4, y - 4, x + 6, y + 1, x + 1, y + 5, x - 4, y + 4]), white);
          c.drawCircle(Offset(x - .8, y), 3, dot);
        default:
          c.drawPath(_poly([x - 3, y - 2, x + 1, y - 4, x + 3.4, y, x + .6, y + 4, x - 2.8, y + 2.4]), dot);
      }
    }
  }
  // Brows.
  final brow = Paint()
    ..color = l.hair == Hair.bald && l.beard == Beard.none ? _shade(_skinShade[l.skin], .6) : _shade(hairPaper[l.hairColor], .7);
  final tilt = const [0.0, 2.0, -2.0, 1.0][l.seed % 4];
  final left = _poly([-17, y - 9 + tilt, -6, y - 10 - tilt, -5, y - 7 - tilt, -17, y - 6 + tilt]);
  c.drawPath(left, brow);
  c.drawPath(_mirror(left).shift(const Offset(1, 0)), brow);
  if (l.old) {
    final crease = Paint()
      ..color = _shade(_skinShade[l.skin], .8)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    c.drawLine(const Offset(-15, 6), const Offset(-9, 8), crease);
    c.drawLine(const Offset(16, 6), const Offset(10, 8), crease);
  }
  if (l.beard == Beard.short || l.beard == Beard.long) return;
  final lip = Paint()..color = const Color(0xFF8E2F27);
  const m = 17.0;
  switch (l.mouth) {
    case 0:
      c.drawPath(_poly([-8, m, 0, m - 1.5, 9, m - 1, 1, m + 4]), lip);
    case 1:
      c.drawPath(_poly([-7, m - 1, 8, m - 3, 8, m, -6, m + 2]), lip);
    case 2:
      c.drawPath(_poly([-7, m, -2, m - 2.5, 1, m - 1.4, 4, m - 2.5, 9, m, 1, m + 3.6]), lip);
    case 3:
      c.drawPath(_poly([-8, m - 2, 10, m - 3, 5, m + 4, -3, m + 4.5]), lip);
      c.drawPath(_poly([-5, m - 1.7, 7, m - 2.4, 5, m, -3, m + .3]), Paint()..color = _white);
    default:
      c.drawPath(_poly([-5, m, 6, m - 1, 6, m + 2, -5, m + 2.6]), lip);
  }
}

void _extras(Canvas c, Look l) {
  switch (l.extra) {
    case Extra.glasses:
      final p = Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      final lens = _poly([-19, -8, -13, -12, -5, -11, -2, -4, -5, 4, -13, 5, -18, 1]);
      final glass = Paint()..color = _white.withValues(alpha: .35);
      for (final x in [lens, _mirror(lens).shift(const Offset(1, 0))]) {
        c.drawPath(x, glass);
        c.drawPath(x, p);
      }
      c.drawLine(const Offset(-2, -4), const Offset(3, -4), p);
    case Extra.patch:
      c.drawPath(_poly([3, -10, 18, -10, 19, -1, 12, 6, 4, 1]), Paint()..color = _dark);
      c.drawPath(_poly([-23, -19, -20, -21, 20, -8, 18, -5]), Paint()..color = _dark);
    case Extra.scar:
      final p = Paint()
        ..color = const Color(0xFFA8302A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      c.drawPath(Path()..moveTo(13, -17)..lineTo(11, -7)..lineTo(15, 1)..lineTo(12, 11), p);
      c.drawLine(const Offset(8, -11), const Offset(16, -12), p);
      c.drawLine(const Offset(10, 4), const Offset(18, 3), p);
    case Extra.mask:
      c.drawPath(_poly([-24, -13, -9, -13, 0, -9, 9, -13, 24, -13, 22, 3, 12, 8, 3, 2, -3, 2, -12, 8, -22, 3]), Paint()..color = _dark);
      for (final x in const [-10.0, 11.0]) {
        c.drawPath(_poly([x - 6, -4, x, -7, x + 6, -4, x, -.5]), Paint()..color = _white);
      }
    case Extra.none:
      break;
  }
}

void _sign(Look l, Kind kind, List<_Bit> o) {
  final a = clothPaper[l.clothes], b = clothPaper[(l.clothes + 2) % 6], d = _shade(a, .72);
  final r = Random(l.seed);
  void add(List<double> p, Color c) => o.add((_poly(p), c));
  switch (l.sign) {
    case Sign.house:
      add([-28, 40, -28, 2, 28, 1, 28, 40], a);
      add([-36, 6, -2, -32, 36, 5], b);
      add([-7, 40, -7, 16, 8, 15, 8, 40], _dark);
      add([14, 24, 14, 12, 23, 12, 23, 24], _white);
    case Sign.castle:
      add([-34, 40, -34, -14, -28, -14, -28, -8, -22, -8, -22, -14, -14, -14, -14, 6, 14, 6, 14, -24, 20, -24, 20, -17, 27, -17, 27, -24, 34, -24, 34, 40], a);
      add([-9, 40, -9, 24, 0, 15, 9, 24, 9, 40], _dark);
      add([24, -24, 24, -50, 42, -43, 26, -36, 26, -24], b);
    case Sign.trees:
      add([-22, 42, -22, 24, -15, 24, -15, 42], const Color(0xFF5B3A26));
      add([11, 42, 11, 20, 20, 20, 20, 42], const Color(0xFF5B3A26));
      add([-40, 28, -19, -26, 2, 28], const Color(0xFF3E6B47));
      add([-12, 24, 14, -48, 40, 24], const Color(0xFF2C5238));
    case Sign.mountain:
      add([-44, 40, -10, -38, 4, -12, 14, -26, 44, 40], const Color(0xFF6F7D86));
      add([-10, -38, -21, -13, -12, -16, -6, -8, 4, -12], _white);
      add([14, -26, 7, -10, 14, -13, 21, -10], _white);
    case Sign.ship:
      add([-40, 12, 40, 10, 26, 36, -26, 37], const Color(0xFF6B3F24));
      add([-3, 12, -3, -44, 2, -44, 2, 12], _dark);
      add([4, -40, 34, 4, 4, 5], _white);
      add([-5, -30, -30, 4, -5, 5], b);
    case Sign.town:
      add([-40, 40, -40, 8, -28, -6, -14, 8, -14, 40], a);
      add([14, 40, 14, -2, 27, -16, 40, -2, 40, 40], d);
      add([-16, 40, -16, -20, 0, -44, 17, -20, 17, 40], b);
      add([-5, -4, -5, -16, 6, -16, 6, -4], _dark);
      add([-32, 28, -32, 17, -23, 17, -23, 28], _white);
      add([22, 20, 22, 8, 31, 8, 31, 20], _white);
    case Sign.inn:
      add([-31, 40, -31, -34, -25, -34, -25, 40], const Color(0xFF5B3A26));
      add([-31, -30, -31, -35, 26, -36, 26, -31], const Color(0xFF5B3A26));
      add([-14, 24, -15, -24, 34, -25, 33, 23, 9, 32], a);
      add([-2, 14, -2, -12, 18, -12, 18, 14], _gold);
      add([18, -7, 26, -7, 26, 8, 18, 8, 18, 4, 22, 4, 22, -3, 18, -3], _gold);
      add([-4, -10, 0, -18, 9, -16, 17, -18, 20, -10], _white);
    case Sign.island:
      add([-44, 24, 44, 22, 32, 40, -34, 40], const Color(0xFF2F6FA8));
      add([-32, 26, -14, 12, 16, 11, 32, 25], _gold);
      add([-3, 14, 2, -24, 8, -24, 5, 14], const Color(0xFF6B3F24));
      add([5, -26, -26, -22, -16, -36, 0, -34, 14, -46, 18, -32, 36, -26, 24, -20], const Color(0xFF3E6B47));
    case Sign.cave:
      add([-44, 40, -36, -8, -14, -34, 16, -32, 38, -6, 44, 40], const Color(0xFF77685C));
      add([-22, 40, -18, 6, -2, -8, 16, 4, 22, 40], _dark);
    case Sign.water:
      for (var i = 0; i < 3; i++) {
        final y = -24.0 + i * 22;
        add([-42, y + 8, -26, y - 6, -10, y + 6, 6, y - 6, 22, y + 6, 42, y - 5, 42, y + 11, 22, y + 20, 6, y + 9, -10, y + 20, -26, y + 9, -42, y + 20],
            [const Color(0xFF4E8FBF), const Color(0xFF2F6FA8), const Color(0xFF1F4E7A)][i]);
      }
    case Sign.ring:
      final ring = Path.combine(PathOperation.difference, _snip(0, 2, 34, 33, 13, r, .02), _snip(0, 2, 21, 20, 11, r, .02));
      o.add((ring, _gold));
      add([-31, 14, -20, 10, -12, 20, -18, 30], _shade(_gold, .8));
    case Sign.sword:
      add([-5, 10, -7, -36, 0, -50, 7, -36, 5, 10], const Color(0xFFC4CDD3));
      add([0, -50, 7, -36, 5, 10, 0, 10], const Color(0xFF94A0A8));
      add([-22, 10, 22, 8, 23, 16, -21, 18], _gold);
      add([-4, 17, 4, 17, 5, 38, -5, 38], const Color(0xFF5B3A26));
    case Sign.book:
      add([-34, -30, 30, -34, 34, 32, -30, 36], a);
      add([-34, -30, -22, -31, -18, 35, -30, 36], d);
      add([-8, -16, 20, -18, 21, -4, -7, -2], _gold);
    case Sign.gem:
      add([-32, -10, -16, -32, 18, -33, 33, -10, 2, 38], a);
      add([-32, -10, 33, -10, 2, 38], d);
      add([-10, -10, 12, -10, 2, 38], b);
    case Sign.key:
      final bow = Path.combine(PathOperation.difference, _snip(-16, -16, 20, 20, 9, r, .03), _snip(-17, -17, 9, 9, 8, r, .03));
      o.add((bow, _gold));
      add([-5, -9, 0, -14, 34, 22, 28, 28], _gold);
      add([18, 18, 24, 12, 34, 20, 28, 28], _shade(_gold, .8));
      add([8, 14, 14, 6, 6, 22, 0, 18], _shade(_gold, .8));
    case Sign.cup:
      add([-26, -30, 26, -32, 18, 2, 6, 10, -8, 10, -19, 2], _gold);
      add([-4, 10, 4, 10, 6, 28, -6, 28], _shade(_gold, .8));
      add([-18, 28, 18, 27, 21, 36, -21, 37], _gold);
    case Sign.letter:
      add([-38, -22, 38, -25, 39, 26, -37, 29], _white);
      add([-38, -22, 38, -25, 2, 8], const Color(0xFFD8D3C6));
      o.add((_snip(1, 6, 9, 9, 9, r, .1), const Color(0xFFB8402A)));
    case Sign.star:
      add([0, -40, 9, -12, 38, -13, 15, 5, 25, 34, 0, 16, -24, 34, -15, 5, -38, -12, -9, -12], b);
    case Sign.crest:
      add([-30, -32, 30, -34, 30, 6, 0, 40, -29, 8], a);
      add([0, -33, 30, -34, 30, 6, 0, 40], b);
  }
}

final _cache = <String, ui.Picture>{};

/// The face as a recorded picture, so a map with a hundred people pans
/// smoothly.
ui.Picture lookPicture(Look l, Kind kind, {Color edge = _white, bool border = true, Color? cloth}) {
  final key = '${l.key}.${kind.index}.${edge.toARGB32()}.$border.${cloth?.toARGB32()}';
  if (_cache.length > 900) _cache.clear();
  return _cache[key] ??= () {
    final rec = ui.PictureRecorder();
    paintLook(Canvas(rec), l, kind, edge: edge, border: border, cloth: cloth);
    return rec.endRecording();
  }();
}

class Face extends StatelessWidget {
  const Face(this.look, {super.key, this.kind = Kind.person, this.size = 56, this.edge = _white, this.border = true});
  final Look look;
  final Kind kind;
  final double size;
  final Color edge;
  final bool border;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(size: Size.square(size), painter: _FacePainter(look, kind, edge, border)),
      );
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.look, this.kind, this.edge, this.border);
  final Look look;
  final Kind kind;
  final Color edge;
  final bool border;
  @override
  void paint(Canvas c, Size s) {
    final k = s.height / 108;
    // Portraits sit on the box's bottom edge, like a bust on a shelf.
    c.translate(s.width / 2, s.height - 50 * k);
    c.scale(k);
    c.clipRect(const Rect.fromLTRB(-60, -80, 60, 50));
    c.drawPicture(lookPicture(look, kind, edge: edge, border: border));
  }

  @override
  bool shouldRepaint(_FacePainter o) => o.look.key != look.key || o.edge != edge || o.kind != kind;
}

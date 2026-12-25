// SYL's look: coloured paper and scissors.
//
// Each book is printed on its own sheet of coloured paper, and that colour is
// the whole screen, not an accent on a grey one. Shapes are cut, not rounded:
// straight edges, corners a little off. No shadows, no gradients, no outlines.
//
// Type: Londrina Solid, drawn after hand-cut shop signs in São Paulo, for
// names and anything you press. Alegreya Sans, made for setting books, for
// everything you read.

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/model.dart';

const paperNames = ['Marigold', 'Brick', 'Pool', 'Clover', 'Rose', 'Slate'];
const _light = [
  Color(0xFFF3B73E), Color(0xFFF08A6C), Color(0xFF86C9D1), //
  Color(0xFFA3C972), Color(0xFFF2AABB), Color(0xFFBFC9D1),
];
const _hues = [40.0, 12.0, 192.0, 95.0, 342.0, 210.0];

class Paper {
  const Paper._({
    required this.dark,
    required this.ground,
    required this.land,
    required this.ink,
    required this.soft,
    required this.sheet,
    required this.field,
    required this.family,
    required this.love,
    required this.friend,
    required this.enemy,
  });

  factory Paper(int hue, {required bool dark}) {
    final h = hue % 6;
    final muted = h == 5 ? .28 : 1.0;
    Color hsl(double s, double l) => HSLColor.fromAHSL(1, _hues[h], (s * muted).clamp(0, 1), l).toColor();
    if (dark) {
      return Paper._(
        dark: true,
        ground: hsl(.46, .115),
        land: hsl(.42, .19),
        ink: hsl(.75, .90),
        soft: hsl(.30, .72),
        sheet: hsl(.38, .165),
        field: hsl(.38, .235),
        family: hsl(.75, .90),
        love: const Color(0xFFFF9BC2),
        friend: const Color(0xFF8CC8FF),
        enemy: const Color(0xFFFF8266),
      );
    }
    final g = _light[h];
    final hs = HSLColor.fromColor(g);
    return Paper._(
      dark: false,
      ground: g,
      land: hs.withLightness((hs.lightness - .085).clamp(0, 1)).toColor(),
      ink: hsl(.62, .115),
      soft: hsl(.52, .20),
      sheet: const Color(0xFFFDFDFC),
      field: Color.lerp(g, const Color(0xFFFFFFFF), .74)!,
      family: hsl(.62, .115),
      love: const Color(0xFF9C0F56),
      friend: const Color(0xFF0E437F),
      enemy: const Color(0xFF97160A),
    );
  }

  final bool dark;

  /// The screen.
  final Color ground;

  /// A group's patch of the map.
  final Color land;
  final Color ink;
  final Color soft;

  /// Panels that lie on top.
  final Color sheet;

  /// Text boxes and quiet buttons on a sheet.
  final Color field;
  final Color family, love, friend, enemy;

  Color tie(TieType t) => switch (t) {
        TieType.family => family,
        TieType.love => love,
        TieType.friend => friend,
        TieType.serves => ink,
        TieType.enemy => enemy,
        TieType.met => soft,
      };

  static Paper of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<PaperScope>()!.paper;
}

/// Prints everything below it on one colour of paper.
class PaperScope extends InheritedWidget {
  const PaperScope({super.key, required this.paper, required super.child});
  final Paper paper;
  @override
  bool updateShouldNotify(PaperScope o) => o.paper.ground != paper.ground || o.paper.dark != paper.dark;
}

class OnPaper extends StatelessWidget {
  const OnPaper({super.key, required this.hue, required this.child});
  final int hue;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final p = Paper(hue, dark: Theme.of(context).brightness == Brightness.dark);
    return PaperScope(
      paper: p,
      child: Theme(data: paperTheme(p), child: child),
    );
  }
}

/// Signs: names, titles, buttons.
TextStyle sign(double size, {Color? color, bool heavy = true, double height = 1.02}) => TextStyle(
      fontFamily: 'Londrina',
      fontWeight: heavy ? FontWeight.w900 : FontWeight.w400,
      fontSize: size,
      color: color,
      height: height,
      letterSpacing: heavy ? .2 : .1,
    );

/// Reading text.
TextStyle text(double size, {Color? color, FontWeight weight = FontWeight.w500, double height = 1.32}) =>
    TextStyle(fontFamily: 'Alegreya', fontWeight: weight, fontSize: size, color: color, height: height);

ThemeData paperTheme(Paper p) {
  final b = p.dark ? Brightness.dark : Brightness.light;
  return ThemeData(
    brightness: b,
    fontFamily: 'Alegreya',
    scaffoldBackgroundColor: p.ground,
    canvasColor: p.ground,
    splashFactory: InkRipple.splashFactory,
    splashColor: p.ink.withValues(alpha: .10),
    highlightColor: p.ink.withValues(alpha: .05),
    colorScheme: ColorScheme.fromSeed(seedColor: p.ground, brightness: b).copyWith(
      primary: p.ink,
      onPrimary: p.ground,
      surface: p.sheet,
      onSurface: p.ink,
      error: p.enemy,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.ink,
      selectionColor: p.ink.withValues(alpha: .22),
      selectionHandleColor: p.ink,
    ),
    iconTheme: IconThemeData(color: p.ink),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.ink),
      textStyle: text(15, color: p.ground),
    ),
  );
}

/// The end of a ribbon bookmark: flat where it comes out of the book, a
/// swallowtail at the other end.
class Ribbon extends OutlinedBorder {
  const Ribbon();
  Path _path(Rect r) => Path()
    ..moveTo(r.left, r.top + 2)
    ..lineTo(r.right - 1, r.top)
    ..lineTo(r.right - 13, r.center.dy)
    ..lineTo(r.right, r.bottom - 1)
    ..lineTo(r.left, r.bottom)
    ..close();
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => this;
  @override
  OutlinedBorder copyWith({BorderSide? side}) => this;
}

/// A rectangle cut by hand: each corner is off by a few pixels. The same seed
/// always cuts the same shape.
class Cut extends OutlinedBorder {
  const Cut([this.seed = 1, this.slip = 3.5]);
  final int seed;
  final double slip;

  Path _path(Rect r) {
    final n = Random(seed * 7919);
    double s() => n.nextDouble() * slip;
    return Path()
      ..moveTo(r.left + s(), r.top + s())
      ..lineTo(r.right - s(), r.top + s())
      ..lineTo(r.right - s(), r.bottom - s())
      ..lineTo(r.left + s(), r.bottom - s())
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => Cut(seed, slip * t);
  @override
  OutlinedBorder copyWith({BorderSide? side}) => this;
}

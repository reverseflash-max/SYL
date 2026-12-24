// SYL's look: "ink and ribbon".
//
// Two grounds: Ink (warm black, for reading in bed) and Paper (cool white,
// for daylight). One accent, the ribbon red, and it has one job: where you
// are. Names you've filed are underlined, not coloured. Everything past the
// ribbon is folded away under a hatched edge.
//
// Type: Fraunces (a soft, old-style serif with optical sizes) for the
// book's voice: titles, names, your notes. Inter for the app's voice:
// labels, numbers, buttons.

import 'package:material_ui/material_ui.dart';

class Syl extends ThemeExtension<Syl> {
  const Syl({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.raised,
    required this.line,
    required this.ink,
    required this.dim,
    required this.faint,
    required this.ribbon,
    required this.onRibbon,
    required this.ribbonWash,
  });

  final bool dark;
  final Color bg, surface, raised, line, ink, dim, faint;
  final Color ribbon, onRibbon, ribbonWash;

  static const inkTheme = Syl(
    dark: true,
    bg: Color(0xFF131110),
    surface: Color(0xFF1C1917),
    raised: Color(0xFF27231F),
    line: Color(0xFF38322C),
    ink: Color(0xFFF3EEE6),
    dim: Color(0xFFB0A698),
    faint: Color(0xFF8F867A),
    ribbon: Color(0xFFF0583F),
    onRibbon: Color(0xFF1A0D09),
    ribbonWash: Color(0xFF3A1D16),
  );

  static const paperTheme = Syl(
    dark: false,
    bg: Color(0xFFF5F4F0),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFEBE8E2),
    line: Color(0xFFDAD5CC),
    ink: Color(0xFF1A1714),
    dim: Color(0xFF5E564D),
    faint: Color(0xFF746B61),
    ribbon: Color(0xFFC5371F),
    onRibbon: Color(0xFFFFFFFF),
    ribbonWash: Color(0xFFF7DDD6),
  );

  static Syl of(BuildContext c) => Theme.of(c).extension<Syl>()!;

  @override
  Syl copyWith() => this;

  @override
  Syl lerp(Syl? other, double t) => t < 0.5 ? this : (other ?? this);
}

/// Fraunces at a size, with its optical size axis set to match, so big
/// numbers get the high-contrast display cut and small text the sturdy one.
TextStyle serif(double size,
    {double weight = 400,
    Color? color,
    bool italic = false,
    double soft = 50,
    double height = 1.25,
    double spacing = 0}) {
  return TextStyle(
    fontFamily: 'Fraunces',
    fontSize: size,
    height: height,
    letterSpacing: spacing,
    color: color,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
    fontVariations: [
      FontVariation('wght', weight),
      FontVariation('opsz', size.clamp(9, 144)),
      FontVariation('SOFT', soft),
      const FontVariation('WONK', 0),
    ],
  );
}

TextStyle sans(double size,
    {double weight = 400,
    Color? color,
    double height = 1.35,
    double spacing = 0,
    List<FontFeature>? features}) {
  return TextStyle(
    fontFamily: 'Inter',
    fontSize: size,
    height: height,
    letterSpacing: spacing,
    color: color,
    fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
    fontVariations: [
      FontVariation('wght', weight),
      FontVariation('opsz', size.clamp(14, 32)),
    ],
    fontFeatures: features,
  );
}

const tabular = [FontFeature.tabularFigures()];

ThemeData buildTheme(Syl s) {
  final scheme = ColorScheme(
    brightness: s.dark ? Brightness.dark : Brightness.light,
    primary: s.ribbon,
    onPrimary: s.onRibbon,
    secondary: s.ink,
    onSecondary: s.bg,
    error: s.ribbon,
    onError: s.onRibbon,
    surface: s.bg,
    onSurface: s.ink,
    surfaceContainerHighest: s.raised,
    surfaceContainerHigh: s.raised,
    surfaceContainer: s.surface,
    surfaceContainerLow: s.surface,
    outline: s.line,
    outlineVariant: s.line,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: s.bg,
    fontFamily: 'Inter',
    splashFactory: InkSparkle.splashFactory,
    extensions: [s],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Inter',
      bodyColor: s.ink,
      displayColor: s.ink,
    ),
    dividerTheme: DividerThemeData(color: s.line, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: s.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: s.line,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: s.ink,
      contentTextStyle: sans(15, color: s.bg),
      actionTextColor: s.ribbon,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: s.raised,
      hintStyle: sans(16, color: s.faint),
      labelStyle: sans(15, color: s.dim),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: s.ink.withValues(alpha: 0.5))),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: s.ink,
        foregroundColor: s.bg,
        minimumSize: const Size(48, 52),
        textStyle: sans(16, weight: 600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: s.ink,
        minimumSize: const Size(48, 48),
        textStyle: sans(15, weight: 600),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? s.onRibbon : s.dim),
      trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? s.ribbon : s.raised),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}

import 'package:flutter/material.dart';

import 'widgets/candy.dart';

/// BluJem's palette, "Jewel night": deep navy, gold and gem blue, cream
/// letter tiles with navy letters, and bright gem colours for solved rows.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.paper,
    required this.card,
    required this.sunken,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.rule,
    required this.accent,
    required this.accentSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.rows,
    required this.tile,
    required this.tileEdge,
    required this.tileInk,
    required this.cursor,
    required this.skyMid,
    required this.skyLow,
    required this.candyTop,
    required this.candyBottom,
    required this.candyTopDown,
    required this.candyBottomDown,
    required this.candyRim,
    required this.candyGlow,
  });

  final Color paper, card, sunken, ink, inkSoft, inkFaint, rule;
  final Color accent, accentSoft, success, successSoft, warning;

  /// Pink, green, blue, yellow — word 1 to 4 — then the Sunday BluJem's purple
  /// and orange for words 5 and 6.
  final List<Color> rows;

  /// The letter tile's face, its pressed-in bottom edge, and its letters.
  final Color tile, tileEdge, tileInk;

  /// BluJem blue: the square the next tapped letter goes into.
  final Color cursor;

  /// The sky behind every screen runs paper (top) -> skyMid -> skyLow.
  final Color skyMid, skyLow;

  /// A game button: its light top and saturated bottom (and when pressed),
  /// the darker rim under it, and the glow around it.
  final Color candyTop,
      candyBottom,
      candyTopDown,
      candyBottomDown,
      candyRim,
      candyGlow;

  Color rowColor(int index) => rows[index % rows.length];

  static const jewel = Palette(
    paper: Color(0xFF4A2BC2),
    card: Color(0xFF5B42E0),
    sunken: Color(0xFF3A2399),
    ink: Color(0xFFFFFFFF),
    inkSoft: Color(0xFFE6E0FF),
    inkFaint: Color(0xFFB9ADF5),
    rule: Color(0xFF8F7CFF),
    accent: Color(0xFFFFD23F),
    accentSoft: Color(0xFF6F58F0),
    success: Color(0xFF4DE38C),
    successSoft: Color(0xFF1F7A5C),
    warning: Color(0xFFFF8A3D),
    rows: [
      Color(0xFFFF8FC4),
      Color(0xFF6FE6A0),
      Color(0xFF6CCBFF),
      Color(0xFFFFD84D),
      Color(0xFFC3A8FF),
      Color(0xFFFFAF66),
    ],
    tile: Color(0xFFFFF6DC),
    tileEdge: Color(0xFFC9A94A),
    tileInk: Color(0xFF2B1B73),
    cursor: Color(0xFF1E8CFF),
    skyMid: Color(0xFF3B5BE6),
    skyLow: Color(0xFF1FA6F0),
    candyTop: Color(0xFFFFE680),
    candyBottom: Color(0xFFFFB400),
    candyTopDown: Color(0xFFFFD84D),
    candyBottomDown: Color(0xFFF29A00),
    candyRim: Color(0xFFB77400),
    candyGlow: Color(0x55FFC400),
  );

  /// One look in every light: the app is always Jewel night.
  static const light = jewel, dark = jewel;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension PaletteOf on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
}

const fontFamily = 'Fredoka';

ThemeData buildTheme(Brightness brightness) {
  const p = Palette.jewel;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.accent,
    brightness: Brightness.dark,
    surface: p.paper,
    primary: p.ink,
    onPrimary: p.paper,
    secondary: p.accent,
    onSecondary: p.tileInk,
    error: p.warning,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: fontFamily,
    scaffoldBackgroundColor: p.paper,
    extensions: [p],
  );
  final text = base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink);
  return base.copyWith(
    textTheme: text.copyWith(
      displaySmall: text.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: text.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.paper,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        fontFamily: fontFamily,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: p.rule, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        // The candy face is painted by the background builder.
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        foregroundColor: p.tileInk,
        disabledBackgroundColor: Colors.transparent,
        disabledForegroundColor: p.inkFaint,
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.candyRim, width: 2),
        ),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w800,
          fontSize: 17,
          letterSpacing: 0.3,
        ),
      ).copyWith(backgroundBuilder: candyButtonFace),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(48, 52),
        side: BorderSide(color: p.rule, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.ink,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.rule),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.rule),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.accent, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.sunken,
      surfaceTintColor: Colors.transparent,
      height: 74,
      indicatorColor: p.accent,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w800,
          fontSize: 12.5,
          color: p.ink,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 28,
          color: s.contains(WidgetState.selected) ? p.tileInk : p.inkSoft,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.sunken,
      indicatorColor: p.accent,
      selectedIconTheme: IconThemeData(color: p.tileInk),
      unselectedIconTheme: IconThemeData(color: p.inkSoft),
      selectedLabelTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w600,
        color: p.ink,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: p.inkSoft,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.card,
      contentTextStyle: TextStyle(fontFamily: fontFamily, color: p.ink),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: DividerThemeData(color: p.rule, thickness: 1, space: 1),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent : p.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.tileInk : p.ink,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.rule, width: 1.5)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );
}

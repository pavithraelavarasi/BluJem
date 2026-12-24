import 'package:flutter/material.dart';

import 'tokens.dart';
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

  /// BluJem — Gem World: royal and gem blue sky, golden brand accents, cream
  /// letter tiles, and candy pastels for the four word rows.
  static const jewel = Palette(
    paper: Gem.royalBlue,
    card: Color(0xFF1F45B5),
    sunken: Gem.navy,
    ink: Color(0xFFFFFFFF),
    inkSoft: Color(0xFFDCE8FF),
    inkFaint: Color(0xFFA9C2F5),
    rule: Color(0xFF6C9BFF),
    accent: Gem.gold,
    accentSoft: Color(0xFF2E63E6),
    success: Gem.mint,
    successSoft: Color(0xFF1C7A66),
    warning: Gem.peach,
    // Word 1 to 4: golden yellow, mint, candy pink, lavender; then peach and gem blue.
    rows: [Gem.gold, Gem.mint, Gem.pink, Gem.lavender, Gem.peach, Gem.gemBlue],
    tile: Gem.cream,
    tileEdge: Color(0xFFD2B15A),
    tileInk: Gem.navy,
    cursor: Color(0xFF1E8CFF),
    skyMid: Color(0xFF1E8BE8),
    skyLow: Gem.gemBlue,
    candyTop: Color(0xFFFFE79A),
    candyBottom: Color(0xFFFFB800),
    candyTopDown: Color(0xFFFFD968),
    candyBottomDown: Color(0xFFF29A00),
    candyRim: Color(0xFFB07600),
    candyGlow: Color(0x55FFC83D),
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
      dragHandleColor: p.accent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        side: BorderSide(color: p.accent, width: 3),
      ),
    ),
    // Popups are game panels: a gold rim, big rounded corners, bold titles.
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
        side: BorderSide(color: p.accent, width: 3),
      ),
      titleTextStyle: TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w900, fontSize: 24, color: p.ink),
      contentTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 16, height: 1.35, color: p.inkSoft),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.sunken,
      contentTextStyle: TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, color: p.ink),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.rule, width: 2),
      ),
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

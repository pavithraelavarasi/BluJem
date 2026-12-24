import 'package:flutter/material.dart';

/// BluJem — Gem World design tokens: the spacing, shapes, shadows and timings
/// the whole app shares, so screens look like one game.
class Gem {
  Gem._();

  // The brand palette.
  static const royalBlue = Color(0xFF1755D9);
  static const gemBlue = Color(0xFF00C8F4);
  static const gold = Color(0xFFFFC83D);
  static const pink = Color(0xFFFF75A8);
  static const mint = Color(0xFF72DDB0);
  static const lavender = Color(0xFFAC8CF5);
  static const peach = Color(0xFFFFB17A);
  static const cream = Color(0xFFFFF4DC);
  static const navy = Color(0xFF142C65);

  // Medals.
  static const medalGold = Color(0xFFFFC83D);
  static const medalSilver = Color(0xFFC9D3E6);
  static const medalBronze = Color(0xFFE0955A);

  // Spacing (logical pixels).
  static const s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s20 = 20.0, s24 = 24.0, s32 = 32.0;

  // Corner radii.
  static const rSmall = 12.0, rMedium = 18.0, rLarge = 26.0, rPill = 40.0;

  // Durations: most feedback lives between 150 and 350 ms.
  static const quick = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 350);

  /// A soft drop shadow under a raised piece.
  static List<BoxShadow> lift([double h = 4, Color rim = const Color(0xFF0B1B45)]) => [
    BoxShadow(color: rim, offset: Offset(0, h)),
    BoxShadow(color: const Color(0x33000000), blurRadius: 14, offset: Offset(0, h + 4)),
  ];

  /// A glow in [color] around something that is lit.
  static List<BoxShadow> glow(Color color, [double strength = 1]) => [
    BoxShadow(color: color.withValues(alpha: 0.55 * strength), blurRadius: 18 * strength, spreadRadius: 1),
  ];

  /// The sky behind every screen: royal blue down to gem blue.
  static const sky = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [royalBlue, Color(0xFF1E8BE8), gemBlue],
    stops: [0, 0.55, 1],
  );

  /// Gold, for the brand's frames, the final answer and the main buttons.
  static const goldFace = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFE79A), gold, Color(0xFFFFB000)],
    stops: [0, 0.5, 1],
  );
}

import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import '../tokens.dart';
import 'gem_art.dart';

/// The game's candy look: a bright violet-to-blue sky with soft bubbles
/// drifting up, behind every screen's content.
///
/// The top colour is the theme's paper, so an app bar painted in paper blends
/// straight into it.
class CandyBackdrop extends StatefulWidget {
  const CandyBackdrop({super.key, required this.child});
  final Widget child;

  @override
  State<CandyBackdrop> createState() => _CandyBackdropState();
}

class _CandyBackdropState extends State<CandyBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.of(context).disableAnimations) _drift.repeat();
    });
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.paper, p.skyMid, p.skyLow],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _drift,
                builder: (_, _) =>
                    CustomPaint(painter: _BubblesPainter(_drift.value)),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _BubblesPainter extends CustomPainter {
  _BubblesPainter(this.t);
  final double t;

  // Clouds: x (0..1), y (0..1), width in px, drift laps a minute.
  static const _clouds = [
    (0.12, 0.10, 150.0, 1.0),
    (0.70, 0.07, 190.0, 1.0),
    (0.40, 0.46, 120.0, 2.0),
    (0.86, 0.62, 160.0, 1.0),
    (0.05, 0.80, 140.0, 2.0),
  ];

  // Little gems: x, size, speed (laps a minute), phase, hue index.
  static const _gems = [
    (0.10, 20.0, 1.0, 0.10, 0),
    (0.30, 14.0, 2.0, 0.60, 1),
    (0.55, 24.0, 1.0, 0.85, 2),
    (0.74, 16.0, 2.0, 0.35, 3),
    (0.92, 22.0, 1.0, 0.55, 0),
    (0.45, 12.0, 3.0, 0.15, 1),
  ];
  static const _hues = [Gem.gold, Gem.pink, Gem.mint, Gem.lavender];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, y, w, laps) in _clouds) {
      final dx = ((t * laps + x) % 1.0) * (size.width + w * 2) - w;
      _cloud(canvas, Offset(dx, size.height * y), w);
    }
    for (final (x, r, speed, phase, hue) in _gems) {
      final lap = (t * speed + phase) % 1.0;
      final cy = size.height + r - lap * (size.height + 2 * r);
      final cx = size.width * x + sin((lap + phase) * 2 * pi) * 12;
      canvas.save();
      canvas.translate(cx - r / 2, cy - r / 2);
      canvas.rotate(sin((lap + phase) * 2 * pi) * 0.25);
      canvas.saveLayer(Rect.fromLTWH(0, 0, r, r), Paint()..color = Colors.white.withValues(alpha: 0.32));
      GemPainter(color: _hues[hue]).paint(canvas, Size(r, r));
      canvas.restore();
      canvas.restore();
    }
    // A few twinkles.
    for (var i = 0; i < 7; i++) {
      final f = (t * 4 + i * 0.37) % 1.0;
      final a = sin(f * pi);
      final c = Offset(size.width * ((i * 0.29 + 0.11) % 1.0), size.height * ((i * 0.43 + 0.17) % 0.9));
      final r = 3 + 3 * a;
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.7 * a);
      canvas.drawLine(c - Offset(r, 0), c + Offset(r, 0), paint);
      canvas.drawLine(c - Offset(0, r), c + Offset(0, r), paint);
    }
  }

  void _cloud(Canvas canvas, Offset left, double w) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.13);
    final h = w * 0.34;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left.dx, left.dy, w, h), Radius.circular(h / 2)), paint);
    canvas.drawCircle(left + Offset(w * 0.32, 0), h * 0.62, paint);
    canvas.drawCircle(left + Offset(w * 0.6, h * 0.05), h * 0.8, paint);
  }

  @override
  bool shouldRepaint(_BubblesPainter old) => old.t != t;
}

/// The face of a game button: a gradient from a light top to the colour at the
/// bottom, a glossy highlight on its upper half, and a darker rim. Used as the
/// theme's FilledButton background.
Widget candyButtonFace(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) {
  final p = context.palette;
  final disabled = states.contains(WidgetState.disabled);
  final down = states.contains(WidgetState.pressed);
  final top = disabled ? p.rule : (down ? p.candyTopDown : p.candyTop);
  final bottom = disabled
      ? p.sunken
      : (down ? p.candyBottomDown : p.candyBottom);
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ),
      boxShadow: disabled
          ? null
          : [
              BoxShadow(color: p.candyRim, offset: Offset(0, down ? 1 : 4)),
              BoxShadow(
                color: p.candyGlow,
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (!disabled)
          Positioned(
            left: 10,
            right: 10,
            top: 3,
            height: 14,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.55),
                    Colors.white.withValues(alpha: 0.05),
                  ],
                ),
              ),
            ),
          ),
        ?child,
      ],
    ),
  );
}

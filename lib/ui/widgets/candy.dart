import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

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
    duration: const Duration(seconds: 60),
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

  // x (0..1), size (px), speed (laps a minute), start phase (0..1).
  static const _bubbles = [
    (0.08, 46.0, 1.0, 0.10),
    (0.22, 22.0, 2.0, 0.55),
    (0.36, 64.0, 1.0, 0.80),
    (0.52, 30.0, 2.0, 0.30),
    (0.66, 52.0, 1.0, 0.65),
    (0.78, 20.0, 3.0, 0.05),
    (0.90, 40.0, 2.0, 0.45),
    (0.14, 34.0, 3.0, 0.90),
    (0.58, 72.0, 1.0, 0.20),
    (0.94, 26.0, 3.0, 0.70),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, r, speed, phase) in _bubbles) {
      final lap = (t * speed + phase) % 1.0;
      final cy = size.height + r - lap * (size.height + 2 * r);
      final cx = size.width * x + sin((lap + phase) * 2 * pi) * 10;
      final c = Offset(cx, cy);
      canvas.drawCircle(
        c,
        r / 2,
        Paint()..color = Colors.white.withValues(alpha: 0.07),
      );
      canvas.drawCircle(
        c,
        r / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.16),
      );
      // The little shine on its upper left, like a soap bubble.
      canvas.drawCircle(
        c - Offset(r * 0.18, r * 0.18),
        r * 0.07,
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      );
    }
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

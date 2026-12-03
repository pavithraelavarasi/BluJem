import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Whether the player asked for less motion.
bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Paper confetti in the sheet's row colours, for a solved puzzle: two
/// cannons fire it up from the bottom corners, and a shower falls from the
/// top. Rects, dots, ribbons and sparkles that flip as they fall. Plays once
/// and never takes a touch.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.cannons = true});

  /// Fire from the bottom corners too, not only fall from the top.
  final bool cannons;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  static const _seconds = 2.8;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))
    ..forward();
  late final _pieces = [
    for (var i = 0; i < 60; i++) _Piece.rain(Random(i * 7919)),
    if (widget.cannons)
      for (var i = 0; i < 90; i++) _Piece.cannon(Random(i * 104729 + 3), left: i.isEven),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return const SizedBox.shrink();
    final p = context.palette;
    final colors = [...p.rows, p.accent, p.success, Colors.white];
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) =>
            CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_pieces, _c.value * _seconds, colors)),
      ),
    );
  }
}

enum _Shape { rect, dot, ribbon, sparkle }

class _Piece {
  /// Falls from just above the top.
  _Piece.rain(Random r)
    : x0 = r.nextDouble(),
      y0 = -0.05,
      vx = (r.nextDouble() - 0.5) * 0.15,
      vy = 0.15 + r.nextDouble() * 0.2,
      delay = r.nextDouble() * 0.6,
      spin = (r.nextDouble() - 0.5) * 10,
      flip = 4 + r.nextDouble() * 8,
      size = 6 + r.nextDouble() * 6,
      color = r.nextInt(9),
      shape = _Shape.values[r.nextInt(4)];

  /// Shot up and inward from a bottom corner.
  _Piece.cannon(Random r, {required bool left})
    : x0 = left ? -0.02 : 1.02,
      y0 = 1.02,
      vx = (left ? 1 : -1) * (0.12 + r.nextDouble() * 0.5),
      vy = -(1.35 + r.nextDouble() * 0.75),
      delay = r.nextDouble() * 0.18,
      spin = (r.nextDouble() - 0.5) * 14,
      flip = 5 + r.nextDouble() * 9,
      size = 6 + r.nextDouble() * 7,
      color = r.nextInt(9),
      shape = _Shape.values[r.nextInt(4)];

  /// Start (as a share of the width and height), speed (shares per second).
  final double x0, y0, vx, vy, delay, spin, flip, size;
  final int color;
  final _Shape shape;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.seconds, this.colors);
  final List<_Piece> pieces;
  final double seconds;
  final List<Color> colors;

  static const _gravity = 1.9;

  /// The fastest a piece falls, as a share of the height per second.
  static const _drift = 0.42;

  @override
  void paint(Canvas canvas, Size size) {
    for (final piece in pieces) {
      final t = seconds - piece.delay;
      if (t <= 0) continue;
      // Air slows the sideways throw; gravity, capped at a paper's drift.
      final drag = 1 - exp(-2.2 * t);
      final x = (piece.x0 + piece.vx * drag / 2.2 + 0.02 * sin(t * piece.flip)) * size.width;
      // Up under gravity, then down no faster than paper drifts.
      final tc = max(0.0, (_drift - piece.vy) / _gravity);
      final fall = t < tc
          ? piece.vy * t + 0.5 * _gravity * t * t
          : piece.vy * tc + 0.5 * _gravity * tc * tc + _drift * (t - tc);
      final y = (piece.y0 + fall) * size.height;
      if (y > size.height + 30 && t > tc) continue;
      final left = 2.8 - seconds;
      final fade = left < 0.5 ? (left / 0.5).clamp(0.0, 1.0) : 1.0;
      final paint = Paint()..color = colors[piece.color % colors.length].withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(piece.spin * t);
      // A paper flipping over: it narrows and widens as it turns.
      final turn = cos(t * piece.flip).abs() * 0.8 + 0.2;
      switch (piece.shape) {
        case _Shape.rect:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: piece.size * turn, height: piece.size * 0.6),
              const Radius.circular(1.5),
            ),
            paint,
          );
        case _Shape.dot:
          canvas.drawCircle(Offset.zero, piece.size * 0.38, paint);
        case _Shape.ribbon:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: piece.size * 0.32, height: piece.size * 1.6 * turn),
              const Radius.circular(2),
            ),
            paint,
          );
        case _Shape.sparkle:
          final r = piece.size * 0.6;
          canvas.drawPath(
            Path()
              ..moveTo(0, -r)
              ..quadraticBezierTo(0, 0, r, 0)
              ..quadraticBezierTo(0, 0, 0, r)
              ..quadraticBezierTo(0, 0, -r, 0)
              ..quadraticBezierTo(0, 0, 0, -r)
              ..close(),
            paint,
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.seconds != seconds;
}

/// The words solved so far as small dots: ● ● ○ ○.
class WordProgress extends StatelessWidget {
  const WordProgress({super.key, required this.solved});

  /// One flag per word, in order.
  final List<bool> solved;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final done = solved.where((s) => s).length;
    return Semantics(
      label: '$done of ${solved.length} words solved',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < solved.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: AnimatedScale(
                  scale: solved[i] ? 1 : 0.85,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: solved[i] ? p.rowColor(i) : Colors.transparent,
                      border: Border.all(
                        color: solved[i] ? Color.lerp(p.rowColor(i), p.ink, 0.45)! : p.inkFaint,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "See Cartoon ›" or "‹ See Words": a small label that turns the page, and
/// whose chevron nudges toward the swipe until the player has found it.
class PagerHint extends StatelessWidget {
  const PagerHint({super.key, required this.label, required this.forward, required this.nudge, required this.onTap});
  final String label;

  /// Points right (on to the cartoon) rather than left (back to the words).
  final bool forward;
  final bool nudge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final chevron = Icon(forward ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, size: 22, color: p.ink);
    final moving = nudge && !reduceMotion(context)
        ? TweenAnimationBuilder<double>(
            key: ValueKey(label),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1400),
            builder: (_, t, child) => Transform.translate(
              // Two small pushes toward the swipe, then still.
              offset: Offset((forward ? 1 : -1) * 5 * sin(t * 2 * pi * 2).abs() * (1 - t), 0),
              child: child,
            ),
            child: chevron,
          )
        : chevron;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: p.card,
        shape: StadiumBorder(side: BorderSide(color: p.rule)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(forward ? 12 : 4, 4, forward ? 4 : 12, 4),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!forward) moving,
                  Text(
                    label,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: p.ink),
                  ),
                  if (forward) moving,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The big round arrow at the cartoon's right edge, bouncing toward the
/// words page, with a small label under it. Tapping turns the page too.
class SwipeArrow extends StatefulWidget {
  const SwipeArrow({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  State<SwipeArrow> createState() => _SwipeArrowState();
}

class _SwipeArrowState extends State<SwipeArrow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, child) {
              final t = Curves.easeInOut.transform(_c.value);
              // Bounces toward the edge, so it never reaches further in.
              return Transform.translate(
                offset: Offset(6 * t - 6, 0),
                child: Transform.scale(scale: 1 + .1 * t, child: child),
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: p.accent.withValues(alpha: .45), blurRadius: 12, spreadRadius: 1)],
                  ),
                  child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.card.withValues(alpha: .92),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.rule),
                  ),
                  child: Text(
                    widget.label,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: p.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

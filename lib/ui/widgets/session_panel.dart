import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/slots.dart';
import '../tokens.dart';

/// How a puzzle session looks: morning is sunrise gold, afternoon mint and
/// sky, night purple and deep blue with stars.
class SessionLook {
  const SessionLook(this.colors, this.rim, this.glow);
  final List<Color> colors;
  final Color rim;
  final Color glow;

  static SessionLook of(Slot? slot) => switch (slot) {
    Slot.morning || Slot.sunday => const SessionLook([Color(0xFFFFB347), Color(0xFFFF7A6B)], Color(0xFFFFE08A), Color(0x66FF9F4A)),
    Slot.evening => const SessionLook([Color(0xFF38D6A4), Color(0xFF2C9BF0)], Color(0xFFB8FFE6), Color(0x6638D6A4)),
    Slot.night => const SessionLook([Color(0xFF7A55E0), Color(0xFF1C2C86)], Color(0xFFCDB8FF), Color(0x667A55E0)),
    null => const SessionLook([Color(0xFF2E7DF0), Color(0xFF1749B8)], Gem.gold, Color(0x662E7DF0)),
  };
}

/// A session's panel: its gradient, a rim, a soft glow and a little scenery
/// (sun, clouds or moon and stars) behind [child].
class SessionPanel extends StatelessWidget {
  const SessionPanel({
    super.key,
    required this.slot,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 26,
    this.locked = false,
    this.highlighted = false,
  });
  final Slot? slot;
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  /// Not open yet: cooled to a muted version of its colours.
  final bool locked;

  /// The session on offer now: a gold rim and a stronger glow.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final look = SessionLook.of(slot);
    final colors = locked ? [for (final c in look.colors) Color.lerp(c, const Color(0xFF3B4F86), 0.7)!] : look.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        border: Border.all(color: highlighted ? Gem.gold : look.rim.withValues(alpha: locked ? 0.35 : 0.8), width: highlighted ? 3 : 2),
        boxShadow: locked
            ? const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 4))]
            : [BoxShadow(color: look.glow, blurRadius: highlighted ? 24 : 14, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 2),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _ScenePainter(slot, locked))),
            // A light sheen across the top, like a glazed piece.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 36,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.slot, this.locked);
  final Slot? slot;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    final a = locked ? 0.5 : 1.0;
    final white = Paint()..color = Colors.white.withValues(alpha: 0.16 * a);
    void cloud(Offset at, double w) {
      final h = w * 0.34;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(at.dx, at.dy, w, h), Radius.circular(h / 2)), white);
      canvas.drawCircle(at + Offset(w * 0.32, 0), h * 0.62, white);
      canvas.drawCircle(at + Offset(w * 0.6, h * 0.05), h * 0.8, white);
    }

    switch (slot) {
      case Slot.morning || Slot.sunday:
        final c = Offset(size.width - 38, 34);
        for (var i = 0; i < 12; i++) {
          final ang = i * pi / 6;
          canvas.drawLine(
            c + Offset(cos(ang), sin(ang)) * 30,
            c + Offset(cos(ang), sin(ang)) * 46,
            Paint()
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 4
              ..color = Colors.white.withValues(alpha: 0.22 * a),
          );
        }
        canvas.drawCircle(c, 24, Paint()..color = const Color(0xFFFFF1A8).withValues(alpha: 0.85 * a));
        cloud(Offset(size.width * 0.5, size.height - 34), 90);
      case Slot.evening:
        cloud(Offset(size.width - 120, 10), 100);
        cloud(Offset(12, size.height - 30), 80);
        canvas.drawCircle(Offset(size.width - 30, size.height - 24), 14, Paint()..color = Colors.white.withValues(alpha: 0.2 * a));
      case Slot.night:
        // Small tiles keep the moon clear of their lock icon.
        final moon = size.height < 120 ? Offset(size.width * 0.62, size.height / 2) : Offset(size.width - 36, 34);
        // A crescent: a disc with a bite taken out of it.
        final crescent = Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: moon, radius: 20)),
          Path()..addOval(Rect.fromCircle(center: moon + const Offset(9, -6), radius: 18)),
        );
        canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: 0.95 * a));
        final star = Paint()..color = Colors.white.withValues(alpha: 0.8 * a);
        for (final (x, y, r) in [(0.1, 0.2, 2.0), (0.3, 0.1, 1.5), (0.55, 0.28, 2.2), (0.72, 0.12, 1.6), (0.88, 0.6, 2.0), (0.2, 0.7, 1.6), (0.45, 0.85, 2.0)]) {
          canvas.drawCircle(Offset(size.width * x, size.height * y), r, star);
        }
      case null:
        cloud(Offset(size.width - 110, 12), 90);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.slot != slot || old.locked != locked;
}

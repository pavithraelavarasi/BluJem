import 'dart:math';

import 'package:flutter/material.dart';

import '../tokens.dart';

/// Original gemstone, medal and star artwork, drawn in code so it is crisp at
/// any size and adds nothing to the download.

Color _shade(Color c, double by) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness + by).clamp(0.0, 1.0)).toColor();
}

/// A faceted gemstone: light on top, deeper toward its point.
class GemPainter extends CustomPainter {
  GemPainter({required this.color, this.lit = true});
  final Color color;

  /// Unlit gems are dull glass, waiting to be earned.
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final base = lit ? color : const Color(0xFF7FA0D8);
    Offset o(double x, double y) => Offset(x * size.width, y * size.height);
    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);
    final outline = poly([o(.22, .05), o(.78, .05), o(1, .35), o(.5, 1), o(0, .35)]);
    if (lit) {
      canvas.drawShadow(outline, color, 6, true);
    }
    final facets = <(List<Offset>, double)>[
      ([o(.22, .05), o(.78, .05), o(.66, .35), o(.34, .35)], .22),
      ([o(.22, .05), o(.34, .35), o(0, .35)], .10),
      ([o(.78, .05), o(1, .35), o(.66, .35)], .04),
      ([o(0, .35), o(.34, .35), o(.5, 1)], -.04),
      ([o(.34, .35), o(.66, .35), o(.5, 1)], .08),
      ([o(.66, .35), o(1, .35), o(.5, 1)], -.16),
    ];
    for (final (pts, by) in facets) {
      canvas.drawPath(
        poly(pts),
        Paint()..color = lit ? _shade(base, by) : _shade(base, by).withValues(alpha: 0.45),
      );
    }
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = max(1.2, size.width * 0.05)
        ..color = lit ? _shade(base, -.28) : const Color(0x663B5FA8),
    );
    if (lit) {
      // The glint on the table.
      canvas.drawLine(
        o(.34, .12),
        o(.5, .12),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = max(1.5, size.width * 0.07)
          ..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(GemPainter old) => old.color != color || old.lit != lit;
}

class GemIcon extends StatelessWidget {
  const GemIcon({super.key, required this.color, this.size = 28, this.lit = true});
  final Color color;
  final double size;
  final bool lit;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: GemPainter(color: color, lit: lit)),
  );
}

enum MedalKind { gold, silver, bronze }

extension MedalColors on MedalKind {
  Color get color => switch (this) {
    MedalKind.gold => Gem.medalGold,
    MedalKind.silver => Gem.medalSilver,
    MedalKind.bronze => Gem.medalBronze,
  };
  String get label => switch (this) {
    MedalKind.gold => 'Gold',
    MedalKind.silver => 'Silver',
    MedalKind.bronze => 'Bronze',
  };
}

/// A round medal on a ribbon, with a star in its middle.
class MedalPainter extends CustomPainter {
  MedalPainter(this.color, {this.ribbon = true});
  final Color color;
  final bool ribbon;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final c = Offset(w / 2, h * (ribbon ? 0.6 : 0.5));
    final r = min(w, h) * (ribbon ? 0.34 : 0.46);
    if (ribbon) {
      for (final (dx, tint) in [(-0.16, Gem.royalBlue), (0.16, Gem.pink)]) {
        final x = w / 2 + dx * w;
        canvas.drawPath(
          Path()
            ..moveTo(x - w * 0.12, 0)
            ..lineTo(x + w * 0.12, 0)
            ..lineTo(x + w * 0.04, h * 0.55)
            ..lineTo(x - w * 0.2, h * 0.55)
            ..close(),
          Paint()..color = tint,
        );
      }
    }
    canvas.drawCircle(c + Offset(0, r * 0.12), r, Paint()..color = Colors.black.withValues(alpha: 0.25));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_shade(color, .2), color, _shade(color, -.15)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.78,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, r * 0.1)
        ..color = _shade(color, -.22),
    );
    // Without a ribbon the medal is a plain disc, a place for a number.
    if (!ribbon) return;
    canvas.drawPath(starPath(c, r * 0.5, r * 0.22), Paint()..color = _shade(color, -.25));
    canvas.drawPath(starPath(c - Offset(0, r * 0.03), r * 0.46, r * 0.2), Paint()..color = _shade(color, .3));
  }

  @override
  bool shouldRepaint(MedalPainter old) => old.color != color || old.ribbon != ribbon;
}

/// A five-pointed star.
Path starPath(Offset c, double outer, double inner) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? outer : inner;
    final a = -pi / 2 + i * pi / 5;
    final pt = c + Offset(cos(a), sin(a)) * r;
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

class MedalIcon extends StatelessWidget {
  const MedalIcon({super.key, required this.kind, this.size = 40, this.ribbon = true});
  final MedalKind kind;
  final double size;
  final bool ribbon;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${kind.label} medal',
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: MedalPainter(kind.color, ribbon: ribbon)),
    ),
  );
}

/// A golden star, for ratings and sparkles.
class StarIcon extends StatelessWidget {
  const StarIcon({super.key, this.size = 20, this.color = Gem.gold});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _StarPainter(color)),
  );
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final path = starPath(c, size.width / 2, size.width * 0.22);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = size.width * 0.07
        ..color = _shade(color, -.25),
    );
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

/// The puzzle's progress as gemstones: one lit per word solved. A gem that has
/// just lit pops with a little glow.
class ProgressGems extends StatelessWidget {
  const ProgressGems({super.key, required this.lit, this.colors, this.size = 26, this.onTap, this.current});
  final List<bool> lit;
  final List<Color>? colors;
  final double size;

  /// Tapping gem [i], to go to that word.
  final void Function(int i)? onTap;

  /// The word showing: its gem is a little larger.
  final int? current;

  @override
  Widget build(BuildContext context) {
    final cs = colors ?? const [Gem.gold, Gem.mint, Gem.pink, Gem.lavender, Gem.gemBlue];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < lit.length; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap == null ? null : () => onTap!(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
              child: _Pop(
                lit: lit[i],
                child: AnimatedScale(
                  duration: Gem.normal,
                  scale: current == i ? 1.25 : 1,
                  child: GemIcon(color: cs[i % cs.length], size: size, lit: lit[i]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Pops (scales up and settles) the moment [lit] turns true.
class _Pop extends StatefulWidget {
  const _Pop({required this.lit, required this.child});
  final bool lit;
  final Widget child;

  @override
  State<_Pop> createState() => _PopState();
}

class _PopState extends State<_Pop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void didUpdateWidget(_Pop old) {
    super.didUpdateWidget(old);
    if (widget.lit && !old.lit && !MediaQuery.of(context).disableAnimations) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) {
      final t = _c.value;
      final bump = t == 0 || t == 1 ? 0.0 : sin(t * pi) * 0.45;
      return Transform.scale(scale: 1 + bump, child: child);
    },
    child: widget.child,
  );
}

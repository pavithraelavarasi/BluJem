import 'dart:math';

import 'package:flutter/material.dart';

import 'celebration.dart';

/// Small bouncy, celebratory touches: banners that slam in, numbers that
/// count up and pop, things that spring into place, a shine across a badge,
/// and buttons with a chunky edge that sink when pressed. Each one plays a
/// set number of times and then rests, and none plays with reduced motion.

/// The praise for the [n]th word solved (1-based), brighter as they add up.
String praiseFor(int n) => const ['Nice!', 'Great!', 'Super!', 'Brilliant!', 'Amazing!'][(n - 1).clamp(0, 4)];

/// A word of praise that slams in, holds for a moment, then floats up and
/// fades. Give it a new key to play it again.
class PraiseBanner extends StatefulWidget {
  const PraiseBanner({super.key, required this.text, required this.color, this.big = false, this.small = false});
  final String text;
  final Color color;

  /// Smaller and quicker, to sit on the word just solved without covering the
  /// next one.
  final bool small;

  /// The puzzle's own finish: larger, from further out, held a little longer.
  final bool big;

  @override
  State<PraiseBanner> createState() => _PraiseBannerState();
}

class _PraiseBannerState extends State<PraiseBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.big ? 1700 : (widget.small ? 900 : 1250)),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return const SizedBox.shrink();
    final size = widget.big ? 50.0 : (widget.small ? 28.0 : 40.0);
    final edge = Color.lerp(widget.color, Colors.black, 0.45)!;
    final word = Stack(
      children: [
        Text(
          widget.text,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            height: 1,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.16
              ..strokeJoin = StrokeJoin.round
              ..color = edge,
            shadows: [Shadow(color: Colors.black.withValues(alpha: 0.35), offset: const Offset(0, 4), blurRadius: 6)],
          ),
        ),
        Text(
          widget.text,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            height: 1,
            color: widget.color,
          ),
        ),
      ],
    );
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = _c.value;
          double scale, turn, opacity = 1, rise = 0;
          final from = widget.big ? 2.2 : 0.4;
          if (t < 0.18) {
            final k = Curves.easeOut.transform(t / 0.18);
            scale = from + (1.12 - from) * k;
            turn = -8 + 10 * k;
            opacity = k;
          } else if (t < 0.3) {
            final k = (t - 0.18) / 0.12;
            scale = 1.12 - 0.12 * k;
            turn = 2 - 2 * k;
          } else if (t < 0.72) {
            scale = 1;
            turn = 0;
          } else {
            final k = Curves.easeIn.transform((t - 0.72) / 0.28);
            scale = 1 - 0.08 * k;
            turn = 0;
            opacity = 1 - k;
            rise = (widget.small ? -10 : -28) * k;
          }
          return Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, rise),
              child: Transform.rotate(
                angle: turn * pi / 180,
                child: Transform.scale(scale: scale, child: child),
              ),
            ),
          );
        },
        child: word,
      ),
    );
  }
}

/// Springs its child into place: up from a little below, slightly small and
/// faded, after [delay].
class PopIn extends StatefulWidget {
  const PopIn({super.key, this.delay = Duration.zero, required this.child});
  final Duration delay;
  final Widget child;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final k = Curves.easeOutBack.transform(_c.value);
        return Opacity(
          opacity: Curves.easeOut.transform(_c.value),
          child: Transform.translate(
            offset: Offset(0, 26 * (1 - k)),
            child: Transform.scale(scale: 0.9 + 0.1 * k, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// A star-like entrance for an icon: in from small and turned, past full
/// size with a twist, then settling, with a ring of sparks thrown off.
class StarPop extends StatefulWidget {
  const StarPop({super.key, required this.child, required this.color, this.size = 56});
  final Widget child;
  final Color color;
  final double size;

  @override
  State<StarPop> createState() => _StarPopState();
}

class _StarPopState extends State<StarPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = (_c.value / 0.6).clamp(0.0, 1.0);
        double scale, turn;
        if (t < 0.6) {
          final k = Curves.easeOut.transform(t / 0.6);
          scale = 0.3 + 1.15 * k;
          turn = -40 + 50 * k;
        } else {
          final k = Curves.easeInOut.transform((t - 0.6) / 0.4);
          scale = 1.45 - 0.45 * k;
          turn = 10 - 10 * k;
        }
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: Size.square(widget.size),
              painter: _RingSparks(((_c.value - 0.25) / 0.75).clamp(0.0, 1.0), widget.color, widget.size),
            ),
            Transform.rotate(
              angle: turn * pi / 180,
              child: Transform.scale(scale: scale, child: child),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _RingSparks extends CustomPainter {
  _RingSparks(this.t, this.color, this.size);
  final double t;
  final Color color;
  final double size;

  @override
  void paint(Canvas canvas, Size s) {
    if (t <= 0 || t >= 1) return;
    final c = s.center(Offset.zero);
    final r = size * (0.45 + 0.5 * Curves.easeOut.transform(t));
    for (var i = 0; i < 10; i++) {
      final a = i * 2 * pi / 10 + 0.3;
      final paint = Paint()..color = (i.isEven ? color : Colors.white).withValues(alpha: 1 - t);
      _star(canvas, c + Offset(cos(a), sin(a)) * r, (i.isEven ? 6.0 : 4.0) * (1 - t * 0.6), paint);
    }
  }

  @override
  bool shouldRepaint(_RingSparks old) => old.t != t;
}

/// A four-pointed sparkle at [c].
void _star(Canvas canvas, Offset c, double r, Paint paint) {
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(path, paint);
}

/// A title that slams down from big to its size, with a small bounce.
class TitleSlam extends StatelessWidget {
  const TitleSlam({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      builder: (_, t, child) {
        final scale = t < 0.6 ? 2.4 - 1.48 * Curves.easeIn.transform(t / 0.6) : 0.92 + 0.08 * ((t - 0.6) / 0.4);
        return Opacity(
          opacity: (t / 0.4).clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: (1 - t) * -6 * pi / 180,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

/// A number that counts up to [value] and gives a little pop as it lands.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.prefix = '', this.style});
  final int value;
  final String prefix;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context) || value <= 0) return Text('$prefix$value', style: style);
    return TweenAnimationBuilder<double>(
      key: ValueKey(value),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1300),
      builder: (_, t, _) {
        final counting = (t / 0.75).clamp(0.0, 1.0);
        final shown = (value * Curves.easeOutCubic.transform(counting)).round();
        final landed = ((t - 0.75) / 0.25).clamp(0.0, 1.0);
        final pop = landed == 0 ? 1.0 : 1.35 - 0.35 * Curves.easeOut.transform(landed);
        return Transform.scale(
          scale: pop,
          child: Text('$prefix$shown', style: style),
        );
      },
    );
  }
}

/// A band of light that sweeps across its child a few times.
class Shine extends StatefulWidget {
  const Shine({super.key, required this.child, required this.radius, this.times = 3});
  final Widget child;
  final BorderRadius radius;
  final int times;

  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    for (var i = 0; i < widget.times && mounted; i++) {
      await _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: widget.radius,
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) {
                  // Across in the first half, then a rest.
                  final k = (_c.value / 0.5).clamp(0.0, 1.0);
                  if (k == 0 || k == 1) return const SizedBox.shrink();
                  return FractionalTranslation(
                    translation: Offset(-1 + 2.2 * k, 0),
                    child: Transform(
                      transform: Matrix4.skewX(-0.35),
                      child: FractionallySizedBox(
                        widthFactor: 0.4,
                        alignment: Alignment.centerLeft,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0),
                                Colors.white.withValues(alpha: 0.45),
                                Colors.white.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A chunky edge under a button: it sits on a darker [lip], and sinks into
/// it while pressed, like a real key.
class Chunky extends StatefulWidget {
  const Chunky({super.key, required this.child, required this.lip, this.depth = 5, this.radius = 16});
  final Widget child;
  final Color lip;
  final double depth;
  final double radius;

  @override
  State<Chunky> createState() => _ChunkyState();
}

class _ChunkyState extends State<Chunky> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.depth;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Padding(
        padding: EdgeInsets.only(bottom: d),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              top: d,
              bottom: -d,
              child: DecoratedBox(
                decoration: BoxDecoration(color: widget.lip, borderRadius: BorderRadius.circular(widget.radius)),
              ),
            ),
            AnimatedContainer(
              duration: Duration(milliseconds: _down ? 50 : 120),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, _down ? d - 1 : 0, 0),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}

/// A gentle hop, a few times then still: something that wants a tap.
class Beckon extends StatefulWidget {
  const Beckon({super.key, required this.child, this.times = 3, this.hop = 7});
  final Widget child;
  final int times;
  final double hop;

  @override
  State<Beckon> createState() => _BeckonState();
}

class _BeckonState extends State<Beckon> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    for (var i = 0; i < widget.times && mounted; i++) {
      await _c.forward(from: 0);
      if (!mounted) return;
      await Future<void>.delayed(const Duration(milliseconds: 1400));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = _c.value;
        // Up, a squash on landing, a smaller second hop.
        final up = t < 0.35
            ? sin(t / 0.35 * pi) * widget.hop
            : (t > 0.5 && t < 0.8 ? sin((t - 0.5) / 0.3 * pi) * widget.hop * 0.35 : 0.0);
        final squash = t > 0.33 && t < 0.5 ? sin((t - 0.33) / 0.17 * pi) * 0.06 : 0.0;
        return Transform.translate(
          offset: Offset(0, -up),
          child: Transform.scale(scaleX: 1 + squash, scaleY: 1 - squash, child: child),
        );
      },
      child: widget.child,
    );
  }
}

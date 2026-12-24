import 'dart:math';

import 'package:flutter/material.dart';

import '../tokens.dart';
import 'candy.dart';
import 'gem_art.dart';

/// The game's introduction: the logo drops in over the blue sky with gems and
/// sparkles, then the app shows. It sits over an app that is already loaded,
/// so it never holds anything up: touches pass through it, and it is gone in about a second.
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({super.key, required this.child});
  final Widget child;

  @override
  State<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<SplashOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            // Fully shown to 0.62, then fades out to 1.
            final fade = still ? 0.0 : (t < 0.62 ? 1.0 : (1 - (t - 0.62) / 0.38)).clamp(0.0, 1.0);
            if (fade <= 0) return const SizedBox.shrink();
            // Only a picture over the app: touches go straight through to it,
            // so the intro never holds the game up.
            return IgnorePointer(child: Opacity(opacity: fade, child: _SplashFace(t: t)));
          },
        ),
      ],
    );
  }
}

class _SplashFace extends StatelessWidget {
  const _SplashFace({required this.t});
  final double t;

  @override
  Widget build(BuildContext context) {
    // The logo: drops and bounces in over the first 0.4.
    final k = Curves.elasticOut.transform((t / 0.4).clamp(0.0, 1.0));
    return Material(
      color: Gem.royalBlue,
      child: CandyBackdrop(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(0, (1 - k) * -120),
                child: Transform.scale(
                  scale: 0.6 + 0.4 * k,
                  child: Image.asset('assets/images/blujem_logo.png', width: 260, semanticLabel: 'BluJem'),
                ),
              ),
              const SizedBox(height: 28),
              // A small themed loader: three gems taking turns to light.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Opacity(
                        opacity: 0.35 + 0.65 * max(0.0, sin((t * 6 - i * 0.7) * pi / 1.5)).clamp(0.0, 1.0),
                        child: GemIcon(color: const [Gem.gold, Gem.pink, Gem.mint][i], size: 22),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

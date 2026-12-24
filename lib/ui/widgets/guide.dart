import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../game/game_controller.dart';
import '../theme.dart';
import '../tokens.dart';
import 'candy.dart';
import 'gem_art.dart';

/// The short guide to the game: a first-run tour for new players, and the same
/// few lines in the "?" sheet. Short on purpose: an icon, a few words.

const _seenKey = 'tour_seen_v1';

/// Shows the tour once, the first time the app is opened on this phone.
Future<void> showTourIfNew(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_seenKey) == true || !context.mounted) return;
  await prefs.setBool(_seenKey, true);
  if (!context.mounted) return;
  await openTour(context);
}

/// The tour, from the start (the "?" sheet has a button for it).
Future<void> openTour(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const TourScreen()));

class TourScreen extends StatefulWidget {
  const TourScreen({super.key});

  @override
  State<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends State<TourScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _count = 5;
  static const _colors = [Gem.gold, Gem.mint, Gem.pink, Gem.lavender, Gem.gemBlue];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _count - 1) return Navigator.of(context).pop();
    _pages.nextPage(duration: Gem.slow, curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _count - 1;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CandyBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 52,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: last
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.white.withValues(alpha: 0.18),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                            ),
                            child: const Text('Skip', style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: const [
                    _Slide(
                      icon: Icons.sort_by_alpha_rounded,
                      color: Gem.gold,
                      step: 1,
                      title: 'Unscramble 4 words',
                      line: 'Tap or drag the letters into place. The cartoon is your clue.',
                    ),
                    _Slide(
                      icon: Icons.circle_outlined,
                      color: Gem.mint,
                      step: 2,
                      title: 'Circled letters',
                      line: 'Every solved word sends its circled letters down to the answer row.',
                    ),
                    _Slide(
                      icon: Icons.emoji_objects_rounded,
                      color: Gem.pink,
                      step: 3,
                      title: 'Find the final answer',
                      line: 'Solve all 4 words and a 5th page opens. Swap the circled letters to spell the pun.',
                    ),
                    _Slide(
                      icon: Icons.help_outline_rounded,
                      color: Gem.lavender,
                      step: 4,
                      title: 'Stuck? Get help',
                      line: 'It costs a few points.',
                      extra: HelpRows(),
                    ),
                    _Slide(
                      icon: Icons.bolt_rounded,
                      color: Gem.gemBlue,
                      step: 5,
                      title: 'How you score',
                      line: '',
                      extra: PointsSummary(),
                    ),
                  ],
                ),
              ),
              ProgressGems(
                lit: [for (var i = 0; i < _count; i++) i <= _page],
                colors: _colors,
                current: _page,
                size: 28,
                onTap: (i) => _pages.animateToPage(i, duration: Gem.slow, curve: Curves.easeOut),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: FilledButton(
                    onPressed: _next,
                    child: Text(
                      last ? "Let's play!" : 'Next',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One step of the tour: a glowing gem medallion that pops in, a step badge,
/// and the words on a game panel in the step's colour.
class _Slide extends StatelessWidget {
  const _Slide({
    required this.icon,
    required this.color,
    required this.step,
    required this.title,
    required this.line,
    this.extra,
  });
  final IconData icon;
  final Color color;
  final int step;
  final String title;
  final String line;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final still = MediaQuery.of(context).disableAnimations;
    // Centred in the space it has; scrolls only if the words need more.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 16),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: still ? 1 : 0.4, end: 1),
                  duration: still ? Duration.zero : const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (context, t, child) => Transform.scale(scale: t, child: child),
                  child: Container(
                    width: 116,
                    height: 116,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(-0.35, -0.45),
                        colors: [Color.lerp(color, Colors.white, 0.6)!, color],
                      ),
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: [
                        const BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 8)),
                        BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 28, spreadRadius: 2),
                      ],
                    ),
                    child: Icon(icon, size: 62, color: Gem.navy),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(Gem.rLarge),
                    border: Border.all(color: color, width: 3),
                    boxShadow: [
                      BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6)),
                    ],
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Gem.rPill)),
                        child: Text(
                          'STEP $step',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                            color: Gem.navy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.1),
                      ),
                      if (line.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          line,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 18, height: 1.35, color: p.inkSoft),
                        ),
                      ],
                      if (extra != null) ...[const SizedBox(height: 14), extra!],
                    ],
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

/// One line with an icon and a cost on the right.
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.text, required this.cost, this.good = false});
  final IconData icon;
  final String text;
  final String cost;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 22, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 16, color: p.ink, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            cost,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: good ? const Color(0xFF3DBE6E) : const Color(0xFFE5566A),
            ),
          ),
        ],
      ),
    );
  }
}

/// The four ways to get help, and what each costs.
class HelpRows extends StatelessWidget {
  const HelpRows({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      _Row(icon: Icons.lightbulb_rounded, text: 'Hint: places one letter', cost: '−${GameController.hintPoints}'),
      _Row(
        icon: Icons.image_search_rounded,
        text: 'Full cartoon, with its words (once)',
        cost: '−${GameController.peekPoints}',
      ),
      _Row(icon: Icons.vibration_rounded, text: 'Shake: mixes the letters', cost: '−${GameController.shufflePoints}'),
      _Row(icon: Icons.touch_app_rounded, text: 'Hold a letter to lock it; slide to lock several', cost: 'Free', good: true),
    ],
  );
}

/// How points work, in a few lines.
class PointsSummary extends StatelessWidget {
  const PointsSummary({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget chip(String time, String x, {bool top = false}) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: top ? p.accent : p.sunken, borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text(
              x,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: top ? const Color(0xFF1C1B19) : p.ink),
            ),
            Text(time, style: TextStyle(fontSize: 12, color: top ? const Color(0xFF1C1B19) : p.inkSoft)),
          ],
        ),
      ),
    );
    return Column(
      children: [
        const _Row(icon: Icons.sort_by_alpha_rounded, text: 'Each word', cost: '20', good: true),
        const _Row(icon: Icons.emoji_objects_rounded, text: 'Final answer', cost: '30', good: true),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Then multiplied by your speed',
            style: TextStyle(fontSize: 15, color: p.inkSoft, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [chip('1:00', '×5', top: true), chip('1:30', '×4'), chip('2:00', '×3'), chip('3:00', '×2')]),
        const SizedBox(height: 12),
        Text(
          'Hints, shakes and the full cartoon take points off first. Solved after its day: half.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: p.inkSoft, height: 1.35),
        ),
      ],
    );
  }
}

/// The "?" sheet: the same few lines, plus the tour again.
Future<void> showGuideSheet(BuildContext context, {required bool pointsOn}) {
  final p = context.palette;
  Widget head(String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 6),
    child: Text(
      t,
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.ink),
    ),
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.88),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How to play', style: Theme.of(sheet).textTheme.headlineSmall),
              head('The game'),
              const _Row(icon: Icons.sort_by_alpha_rounded, text: 'Unscramble 4 words', cost: ''),
              const _Row(icon: Icons.circle_outlined, text: 'Circled letters go to the answer', cost: ''),
              const _Row(icon: Icons.emoji_objects_rounded, text: 'All 4 solved: swap them to spell the pun', cost: ''),
              head('Need help?'),
              const HelpRows(),
              if (pointsOn) ...[head('Points'), const PointsSummary()],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(sheet).pop();
                    openTour(context);
                  },
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: const Text('Show the tour again'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../game/game_controller.dart';
import '../theme.dart';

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

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _count - 1) return Navigator.of(context).pop();
    _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final last = _page == _count - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(last ? '' : 'Skip', style: TextStyle(color: p.inkSoft)),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: const [
                  _Slide(
                    icon: Icons.sort_by_alpha_rounded,
                    title: 'Unscramble 4 words',
                    line: 'Tap or drag the letters into place. The cartoon is your clue.',
                  ),
                  _Slide(
                    icon: Icons.circle_outlined,
                    title: 'Circled letters',
                    line: 'Every solved word sends its circled letters down to the answer row.',
                  ),
                  _Slide(
                    icon: Icons.emoji_objects_rounded,
                    title: 'Find the final answer',
                    line: 'Solve all 4 words and a 5th page opens. Swap the circled letters to spell the pun.',
                  ),
                  _Slide(
                    icon: Icons.help_outline_rounded,
                    title: 'Stuck? Get help',
                    line: 'It costs a few points.',
                    extra: HelpRows(),
                  ),
                  _Slide(
                    icon: Icons.bolt_rounded,
                    title: 'How you score',
                    line: '',
                    extra: PointsSummary(),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _count; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? p.accent : p.rule,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: _next,
                  child: Text(last ? "Let's play!" : 'Next', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.icon, required this.title, required this.line, this.extra});
  final IconData icon;
  final String title;
  final String line;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
            child: Icon(icon, size: 56, color: const Color(0xFF1C1B19)),
          ),
          const SizedBox(height: 22),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(line, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.35, color: p.inkSoft)),
          ],
          if (extra != null) ...[const SizedBox(height: 18), extra!],
        ],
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
          Expanded(child: Text(text, style: TextStyle(fontSize: 16, color: p.ink, fontWeight: FontWeight.w600))),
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
      _Row(icon: Icons.image_search_rounded, text: 'Full cartoon, with its words (once)', cost: '−${GameController.peekPoints}'),
      _Row(icon: Icons.vibration_rounded, text: 'Shake: mixes the letters', cost: '−${GameController.shufflePoints}'),
      _Row(icon: Icons.touch_app_rounded, text: 'Hold a letter: locks it', cost: 'Free', good: true),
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
        decoration: BoxDecoration(
          color: top ? p.accent : p.sunken,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(x, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: top ? const Color(0xFF1C1B19) : p.ink)),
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
          child: Text('Then multiplied by your speed', style: TextStyle(fontSize: 15, color: p.inkSoft, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            chip('1:00', '×5', top: true),
            chip('1:30', '×4'),
            chip('2:00', '×3'),
            chip('3:00', '×2'),
          ],
        ),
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
    child: Text(t, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.ink)),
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

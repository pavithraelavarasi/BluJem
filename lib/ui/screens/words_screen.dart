import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/slots.dart';
import '../../data/profile_service.dart';
import '../theme.dart';

/// Every word the player has cracked, by date: for each puzzle they
/// finished, its slot, its words and the final answer, newest first.
class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  late Future<List<CrackedPuzzle>?> _load = context.read<ProfileService>().crackedWords();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Words cracked')),
      body: FutureBuilder(
        future: _load,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final puzzles = snap.data;
          if (puzzles == null) {
            return _Message(
              icon: Icons.cloud_off_rounded,
              text: "Couldn't load your words. Check your connection.",
              action: TextButton(
                onPressed: () => setState(() => _load = context.read<ProfileService>().crackedWords()),
                child: const Text('Try again'),
              ),
            );
          }
          if (puzzles.isEmpty) {
            return const _Message(
              icon: Icons.menu_book_rounded,
              text: 'Solve a puzzle and its words will be kept here.',
            );
          }
          final total = puzzles.fold(0, (n, x) => n + x.words.length);
          // By date, newest first; each date's puzzles in the server's order.
          final days = <String, List<CrackedPuzzle>>{};
          for (final x in puzzles) {
            days.putIfAbsent(x.date, () => []).add(x);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                '$total words from ${puzzles.length} puzzle${puzzles.length == 1 ? '' : 's'}',
                style: TextStyle(color: p.inkSoft),
              ),
              for (final MapEntry(key: date, value: list) in days.entries) ...[
                const SizedBox(height: 18),
                Text(longDate(date), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final x in list) _PuzzleWords(puzzle: x),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PuzzleWords extends StatelessWidget {
  const _PuzzleWords({required this.puzzle});
  final CrackedPuzzle puzzle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final slot = Slot.tryParse(puzzle.slot);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            slot?.label ?? 'Puzzle',
            style: TextStyle(color: p.inkSoft, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, w) in puzzle.words.indexed)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: p.rowColor(i), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    w,
                    style: TextStyle(color: p.tileInk, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                  ),
                ),
            ],
          ),
          if (puzzle.finalAnswer.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.lightbulb_rounded, size: 18, color: p.accent),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    puzzle.finalAnswer,
                    style: TextStyle(color: p.accent, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: context.palette.inkFaint),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.inkSoft),
          ),
          ?action,
        ],
      ),
    ),
  );
}

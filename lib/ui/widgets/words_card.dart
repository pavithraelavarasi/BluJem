import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../theme.dart';

/// The puzzle's words with what each one means: the learning part of the
/// solved window.
class WordsCard extends StatelessWidget {
  const WordsCard({super.key, required this.game});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final words = [
      for (final w in game.puzzle.words)
        if (w.answer.isNotEmpty) w.answer.trim().toUpperCase(),
    ];
    if (words.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('words-card'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: p.sunken,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.accent.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.menu_book_rounded, size: 20, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Words and meanings', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final w in words)
            FutureBuilder<String?>(
              future: game.hints.meaningOf(w),
              builder: (context, snap) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w,
                      style: TextStyle(color: p.accent, fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      snap.connectionState != ConnectionState.done
                          ? ' '
                          : (snap.data ?? 'No meaning saved for this word yet.'),
                      style: TextStyle(color: snap.data == null ? p.inkSoft : p.ink, fontSize: 16, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

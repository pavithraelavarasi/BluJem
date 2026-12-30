import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../data/puzzle_library.dart';
import '../../models/puzzle.dart';
import '../theme.dart';

/// Admin accounts only: puzzles whose day has not come yet, to play as a test.
/// They are never timed by the server, scored or kept in the record, and
/// players never see them.
class UpcomingScreen extends StatelessWidget {
  const UpcomingScreen({super.key, required this.onOpen});

  final void Function(Puzzle) onOpen;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<PuzzleLibrary>();
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final puzzles = library.upcomingForAdmin;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: library.sync,
        child: ListView(
          key: const ValueKey('upcoming-admin'),
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Icon(Icons.admin_panel_settings_rounded, color: p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Upcoming', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'For admins: play puzzles before their day as a test. They are not timed, scored or recorded, '
              'and players cannot see them.',
              style: TextStyle(color: p.inkSoft, fontSize: 14),
            ),
            const SizedBox(height: 16),
            if (puzzles.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: _box(p),
                child: Text(
                  library.syncing
                      ? 'Looking for upcoming puzzles…'
                      : 'No upcoming puzzles are published yet. Pull down to check again.',
                  style: TextStyle(color: p.inkSoft),
                ),
              )
            else
              for (final puzzle in puzzles)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onOpen(puzzle),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                        decoration: _box(p),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    longDate(puzzle.publishDate),
                                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(puzzle.slotKind.label, style: TextStyle(color: p.inkSoft)),
                                ],
                              ),
                            ),
                            Icon(Icons.play_circle_fill_rounded, size: 34, color: p.accent),
                          ],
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

  BoxDecoration _box(Palette p) => BoxDecoration(
    color: p.sunken,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: p.accent.withValues(alpha: 0.35), width: 1.5),
  );
}

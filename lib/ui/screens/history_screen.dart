import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/slots.dart';
import '../../data/puzzle_library.dart';
import '../../data/records_repository.dart';
import '../../models/puzzle.dart';
import '../../models/records.dart';
import '../theme.dart';
import '../tokens.dart';
import '../widgets/common.dart';
import '../widgets/gem_art.dart';

/// Every puzzle there is to play — a weekday's three slots, and Sunday's
/// Mega BluJem — in two windows: the month's calendar stays put at the top,
/// and the list under it scrolls on its own. Tapping a day shows just that
/// day's puzzles in the list; tapping it again shows them all.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.onOpen});
  final ValueChanged<Puzzle> onOpen;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<PuzzleLibrary>();
    final records = context.watch<RecordsRepository>();
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final runs = {for (final r in records.runs) r.puzzleId: r};
    // Each day's puzzles in slot order: morning, afternoon, night.
    final puzzleDays = <DateTime, List<Puzzle>>{};
    for (final x in library.available.reversed) {
      if (x.day != null) puzzleDays.putIfAbsent(dateOnly(x.day!), () => []).add(x);
    }
    final day = _day;
    final puzzles = day == null ? library.available : (puzzleDays[day] ?? const <Puzzle>[]);
    final today = puzzleDate(DateTime.now());
    // One row per day, newest first; puzzles with no date go last.
    final rows = <({DateTime? day, List<Puzzle> puzzles})>[];
    if (day != null) {
      if (puzzles.isNotEmpty) rows.add((day: day, puzzles: puzzles));
    } else {
      final days = puzzleDays.keys.toList()..sort((a, b) => b.compareTo(a));
      for (final d in days) {
        rows.add((day: d, puzzles: puzzleDays[d]!));
      }
      for (final x in library.available.where((x) => x.day == null)) {
        rows.add((day: null, puzzles: [x]));
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            const PageTitle('History'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _MonthCalendar(
                month: _month,
                selected: day,
                puzzleDays: puzzleDays,
                solved: (p) => runs.containsKey(p.id),
                onMonth: (m) => setState(() {
                  _month = m;
                  _day = null;
                }),
                onPick: (picked) => setState(() => _day = picked == _day ? null : picked),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      day == null ? 'All puzzles' : _dayHeading(day, puzzles),
                      style: t.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (day != null)
                    TextButton(onPressed: () => setState(() => _day = null), child: const Text('Show all')),
                ],
              ),
            ),
            Divider(height: 1, color: p.rule),
            Expanded(
              child: RefreshIndicator(
                onRefresh: library.sync,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => Divider(indent: 20, endIndent: 20, color: p.rule),
                  itemBuilder: (context, i) {
                    final row = rows[i];
                    // A day with its three puzzles on one row; the odd puzzle
                    // stored with no date keeps its own line.
                    if (row.day == null) {
                      final x = row.puzzles.single;
                      return _PuzzleTile(
                        puzzle: x,
                        run: runs[x.id],
                        isToday: x.publishDate == today,
                        onTap: () => widget.onOpen(x),
                      );
                    }
                    return _DayTile(
                      puzzles: row.puzzles,
                      runs: runs,
                      isToday: row.puzzles.first.publishDate == today,
                      onOpen: widget.onOpen,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Sunday Mega BluJem · Nov 16" for an old Sunday's one Mega, or
  /// "Sat, Nov 14 · 2 of 3 solved".
  String _dayHeading(DateTime day, List<Puzzle> puzzles) {
    final date = dayLabel(isoDate(day));
    if (puzzles.length == 1 && puzzles.single.slotKind == Slot.sunday) {
      return 'Sunday Mega BluJem · ${date.split(', ').last}';
    }
    final records = context.read<RecordsRepository>();
    final solved = puzzles.where((p) => records.finished(p.id)).length;
    return '$date · $solved of ${puzzles.length} solved';
  }
}

/// A day on one row: its date, then a button for each of its puzzles (morning,
/// afternoon, night) that opens it; a solved one shows a tick.
class _DayTile extends StatelessWidget {
  const _DayTile({required this.puzzles, required this.runs, required this.isToday, required this.onOpen});
  final List<Puzzle> puzzles;
  final Map<String, Completion> runs;
  final bool isToday;
  final ValueChanged<Puzzle> onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final first = puzzles.first;
    final solved = puzzles.where((x) => runs.containsKey(x.id)).length;
    // Every day has three puzzles, though only the ones already open are listed;
    // an old Sunday's single Mega BluJem counts as one.
    final total = puzzles.any((x) => x.slotKind == Slot.sunday) ? puzzles.length : 3;
    final all = solved >= total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: all ? p.successSoft : p.sunken, borderRadius: BorderRadius.circular(14)),
            child: all
                ? Icon(Icons.check_rounded, color: p.success)
                : Text(
                    first.day == null ? '?' : '${first.day!.day}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        dayLabel(first.publishDate),
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    if (isToday) ...[const SizedBox(width: 8), _Badge('TODAY', color: p.accent)],
                    const Spacer(),
                    Text('$solved of $total', style: TextStyle(color: p.inkSoft, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < (puzzles.length < 3 && total == 3 ? 3 : puzzles.length); i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: i < puzzles.length
                            ? _SlotChip(
                                puzzle: puzzles[i],
                                done: runs.containsKey(puzzles[i].id),
                                onTap: () => onOpen(puzzles[i]),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One puzzle of a day: its time of day with a sun, sunset or moon, a tick when
/// solved; tap to play it (or replay).
class _SlotChip extends StatelessWidget {
  const _SlotChip({required this.puzzle, required this.done, required this.onTap});
  final Puzzle puzzle;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kind = puzzle.slotKind;
    final icon = switch (kind) {
      Slot.morning || Slot.sunday => Icons.wb_sunny_rounded,
      Slot.evening => Icons.wb_twilight_rounded,
      Slot.night => Icons.nightlight_round,
    };
    final label = kind == Slot.sunday ? 'Mega' : kind.label;
    return Material(
      color: done ? p.successSoft : p.sunken,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(done ? Icons.check_circle_rounded : icon, size: 20, color: done ? p.success : p.ink),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: done ? p.success : p.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PuzzleTile extends StatelessWidget {
  const _PuzzleTile({required this.puzzle, required this.run, required this.isToday, required this.onTap});
  final Puzzle puzzle;
  final Completion? run;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final done = run != null;
    final mega = puzzle.slotKind == Slot.sunday;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: done ? p.successSoft : (mega ? _megaSoft : p.sunken),
          borderRadius: BorderRadius.circular(14),
        ),
        child: done
            ? Icon(Icons.check_rounded, color: p.success)
            : Text(
                puzzle.day == null ? '?' : '${puzzle.day!.day}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
              ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              // The slot is in the line under it.
              dayLabel(puzzle.publishDate),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (mega) ...[const SizedBox(width: 8), const _Badge('MEGA', color: _mega, ink: Colors.white)],
          if (isToday) ...[const SizedBox(width: 8), _Badge('TODAY', color: p.accent)],
        ],
      ),
      subtitle: Text(
        done ? 'Solved' : '${puzzle.slotKind.label} · ${puzzle.words.length} words',
        style: TextStyle(color: p.inkSoft),
      ),
      trailing: Icon(done ? Icons.replay_rounded : Icons.play_arrow_rounded, color: p.ink),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.color, this.ink = _medalInk});
  final String text;
  final Color color, ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
    child: Text(
      text,
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: ink),
    ),
  );
}

/// Sunday's Mega BluJem, set apart in blue: its column on the calendar, a
/// star on its days, and its badge in the list.
const _mega = Color(0xFF1E6FE0);
const _megaSoft = Color(0x331E6FE0);

/// A day's medal on the calendar: Gold when all its puzzles are solved,
/// Silver when some are, grey (the palette's sunken) when none are yet. The
/// same in dark mode, with dark numbers, so they read as medals.
const _gold = Color(0xFFE8C547);
const _silver = Color(0xFFC3C8CF);
const _medalInk = Color(0xFF1C1B19);

/// The calendar. It starts as one week, which leaves the screen to the list;
/// the arrow in its header opens the whole month. Tapping a puzzle day picks
/// it. A day's colour is its medal, the picked one is ringed in blue, and
/// Sundays carry the Mega BluJem's star.
class _MonthCalendar extends StatefulWidget {
  const _MonthCalendar({
    required this.month,
    required this.selected,
    required this.puzzleDays,
    required this.solved,
    required this.onMonth,
    required this.onPick,
  });

  final DateTime month;
  final DateTime? selected;
  final Map<DateTime, List<Puzzle>> puzzleDays;
  final bool Function(Puzzle) solved;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onPick;

  @override
  State<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<_MonthCalendar> {
  bool _open = false;

  /// Any day of the week shown while the calendar is a single week.
  DateTime _weekOf = dateOnly(DateTime.now());

  /// The Sunday that starts [day]'s week.
  static DateTime _sunday(DateTime day) => DateTime(day.year, day.month, day.day - day.weekday % 7);

  void _toggle() {
    setState(() {
      _open = !_open;
      if (_open) {
        // The month holding the week that was showing.
        if (_weekOf.year != widget.month.year || _weekOf.month != widget.month.month) {
          widget.onMonth(DateTime(_weekOf.year, _weekOf.month));
        }
      } else {
        final today = dateOnly(DateTime.now());
        final picked = widget.selected;
        _weekOf =
            picked ?? (today.year == widget.month.year && today.month == widget.month.month ? today : widget.month);
      }
    });
  }

  Widget _cell(BuildContext context, DateTime day, DateTime today) {
    final p = context.palette;
    final list = widget.puzzleDays[day] ?? const <Puzzle>[];
    final hasPuzzle = list.isNotEmpty;
    final count = list.where(widget.solved).length;
    final solved = hasPuzzle && count == list.length;
    final some = count > 0 && !solved;
    final isToday = day == today;
    final picked = day == widget.selected;
    final mega = list.any((p) => p.slotKind == Slot.sunday);
    final medal = solved ? _gold : (some ? _silver : null);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: hasPuzzle ? p.sunken : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: picked
              ? const BorderSide(color: _mega, width: 3)
              : (isToday ? BorderSide(color: p.ink, width: 2) : BorderSide.none),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: hasPuzzle ? () => widget.onPick(day) : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (medal != null) MedalIcon(kind: solved ? MedalKind.gold : MedalKind.silver, size: 34, ribbon: false),
              Text(
                '${day.day}',
                style: TextStyle(
                  fontWeight: hasPuzzle ? FontWeight.w700 : FontWeight.w400,
                  color: medal != null ? _medalInk : (hasPuzzle ? p.ink : p.inkFaint),
                ),
              ),
              if (mega) const Positioned(top: 2, right: 3, child: Icon(Icons.star_rounded, size: 11, color: _mega)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = dateOnly(DateTime.now());
    final month = widget.month;
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday % 7; // Sunday first.
    final weekStart = _sunday(_weekOf);
    final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 6);
    final earliest = widget.puzzleDays.keys.isEmpty
        ? weekStart
        : _sunday(widget.puzzleDays.keys.reduce((a, b) => a.isBefore(b) ? a : b));
    final String title;
    if (_open) {
      title = '${monthDay(first).split(' ').first} ${month.year}';
    } else if (weekStart.month == weekEnd.month) {
      title = '${monthDay(weekStart).split(' ').first} ${weekStart.year}';
    } else {
      title = '${monthDay(weekStart).substring(0, 3)} - ${monthDay(weekEnd).substring(0, 3)} ${weekEnd.year}';
    }
    final canBack = _open ? true : weekStart.isAfter(earliest);
    final canNext = _open ? first.isBefore(DateTime(today.year, today.month)) : weekEnd.isBefore(today);
    return Card(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, _open ? 12 : 4, 12, _open ? 12 : 8),
        child: AnimatedSize(
          duration: Gem.normal,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: _open ? 'Previous month' : 'Previous week',
                    onPressed: canBack
                        ? () => _open
                              ? widget.onMonth(DateTime(month.year, month.month - 1))
                              : setState(() => _weekOf = DateTime(weekStart.year, weekStart.month, weekStart.day - 7))
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _toggle,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(title, style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(width: 2),
                            Icon(
                              _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                              semanticLabel: _open ? 'Show this week' : 'Show the whole month',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: _open ? 'Next month' : 'Next week',
                    onPressed: canNext
                        ? () => _open
                              ? widget.onMonth(DateTime(month.year, month.month + 1))
                              : setState(() => _weekOf = DateTime(weekStart.year, weekStart.month, weekStart.day + 7))
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final (i, d) in ['S', 'M', 'T', 'W', 'T', 'F', 'S'].indexed)
                    Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: TextStyle(color: i == 0 ? _mega : p.inkFaint, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7,
                // Wider than tall, so the calendar leaves room for the list.
                childAspectRatio: _open ? 1.3 : 1.15,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: _open
                    ? [
                        for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                        for (var d = 1; d <= days; d++) _cell(context, DateTime(month.year, month.month, d), today),
                      ]
                    : [
                        for (var i = 0; i < 7; i++)
                          _cell(context, DateTime(weekStart.year, weekStart.month, weekStart.day + i), today),
                      ],
              ),
              if (_open) ...[
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    const _Legend(color: _gold, label: 'Gold · all solved'),
                    const _Legend(color: _silver, label: 'Silver · some'),
                    _Legend(color: p.sunken, label: 'Not solved'),
                    if (widget.puzzleDays.values.any((l) => l.any((p) => p.slotKind == Slot.sunday)))
                      const _Legend(color: _mega, label: 'Sunday Mega', star: true),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.star = false});
  final Color color;
  final String label;

  /// Shown as the calendar's star rather than a swatch.
  final bool star;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (star)
        Icon(Icons.star_rounded, size: 14, color: color)
      else
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(color: context.palette.inkSoft, fontSize: 12)),
    ],
  );
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_refresh.dart';
import '../../data/profile_service.dart';
import '../../data/score_repository.dart';
import '../../models/records.dart';
import '../theme.dart';
import '../tokens.dart';
import '../widgets/gem_art.dart';
import '../widgets/common.dart';

/// The points board for today, this week or all time.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => LeaderboardScreenState();
}

class LeaderboardScreenState extends State<LeaderboardScreen> {
  ScorePeriod _period = ScorePeriod.allTime;
  final _boards = <ScorePeriod, ScoreBoard>{};
  bool _loading = false;
  bool _unavailable = false;

  AppRefresh? _appRefresh;

  @override
  void initState() {
    super.initState();
    refresh();
    // Reload with the rest of the app: on coming back, and every few minutes.
    try {
      _appRefresh = context.read<AppRefresh>()..addListener(_onAppRefresh);
    } on ProviderNotFoundException {
      // A screen shown on its own (tests) has nothing to listen to.
    }
  }

  void _onAppRefresh() {
    if (mounted && !_loading) refresh();
  }

  @override
  void dispose() {
    _appRefresh?.removeListener(_onAppRefresh);
    super.dispose();
  }

  Future<void> refresh() async {
    final period = _period;
    setState(() => _loading = true);
    final board = await context.read<ScoreRepository>().leaderboard(period);
    if (!mounted || period != _period) return;
    setState(() {
      // A failed fetch keeps the last board rather than blanking it.
      if (board != null) _boards[period] = board;
      _unavailable = board == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final board = _boards[_period];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            PageTitle(
              'Leaderboard',
              trailing: IconButton(onPressed: _loading ? null : refresh, icon: const Icon(Icons.refresh_rounded)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<ScorePeriod>(
                  segments: [for (final s in ScorePeriod.values) ButtonSegment(value: s, label: Text(s.label))],
                  selected: {_period},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) {
                    setState(() => _period = s.first);
                    refresh();
                  },
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: p.accent,
                    selectedForegroundColor: p.tileInk,
                    textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
            if (board != null && board.myRank != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(18)),
                  child: Row(
                    children: [
                      Text('#${board.myRank}', style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(width: 16),
                      Expanded(child: Text('Your place', style: Theme.of(context).textTheme.titleMedium)),
                      Text('${board.myPoints} pts', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: refresh,
                child: board == null || board.entries.isEmpty
                    ? ListView(
                        children: [
                          if (!_loading)
                            EmptyState(
                              icon: _unavailable ? Icons.cloud_off_rounded : Icons.emoji_events_outlined,
                              title: _unavailable ? "Couldn't load the leaderboard" : 'No scores yet',
                              body: _unavailable
                                  ? 'Check your connection and pull to try again.'
                                  : 'Finish a published puzzle to get on the board.',
                            ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        // The top three stand on a podium above; the rest follow in rows.
                        itemCount: board.entries.length >= 3 ? board.entries.length - 2 : board.entries.length,
                        itemBuilder: (_, i) {
                          if (board.entries.length < 3) return _Row(entry: board.entries[i]);
                          return i == 0 ? _Podium(top: board.entries.take(3).toList()) : _Row(entry: board.entries[i + 2]);
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry});
  final ScoreEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: entry.you ? p.accentSoft : p.card,
        elevation: entry.you ? 6 : 0,
        shadowColor: p.accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: entry.you ? p.accent : p.rule, width: entry.you ? 3 : 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: entry.key.startsWith('row') ? null : () => showPlayerProfile(context, entry),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.sunken, shape: BoxShape.circle, border: Border.all(color: p.rule, width: 2)),
                  child: Text('${entry.rank}', style: TextStyle(fontWeight: FontWeight.w800, color: p.ink)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.you ? '${entry.name} (you)' : entry.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${entry.puzzles} puzzle${entry.puzzles == 1 ? '' : 's'}',
                        style: TextStyle(color: p.inkSoft, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Text('${entry.points}', style: Theme.of(context).textTheme.titleMedium),
                Text(' pts', style: TextStyle(color: p.inkSoft)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A player's name and About me, from a tap on their leaderboard row.
Future<void> showPlayerProfile(BuildContext context, ScoreEntry entry) {
  final service = context.read<ProfileService>();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final p = context.palette;
      final t = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: FutureBuilder<PlayerProfile?>(
            future: service.load(key: entry.key),
            builder: (context, snap) {
              final profile = snap.data;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.you ? '${entry.name} (you)' : entry.name, style: t.titleLarge),
                  Text(
                    '#${entry.rank} · ${entry.points} pts · ${entry.puzzles} puzzle${entry.puzzles == 1 ? '' : 's'}',
                    style: TextStyle(color: p.inkSoft),
                  ),
                  const SizedBox(height: 16),
                  if (snap.connectionState != ConnectionState.done)
                    const Center(child: CircularProgressIndicator())
                  else if (profile == null)
                    Text("Couldn't load this player's profile.", style: TextStyle(color: p.inkSoft))
                  else if (profile.about.isEmpty)
                    Text(
                      profile.you
                          ? 'Add an About me on your Profile page so other players can get to know you.'
                          : "${entry.name} hasn't written an About me yet.",
                      style: TextStyle(color: p.inkSoft),
                    )
                  else
                    SelectableText(profile.about, style: const TextStyle(height: 1.4)),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}

/// The top three on a podium: Gold in the middle, Silver and Bronze beside it,
/// each with a framed initial and a medal.
class _Podium extends StatelessWidget {
  const _Podium({required this.top});
  final List<ScoreEntry> top;

  @override
  Widget build(BuildContext context) {
    final order = [top[1], top[0], top[2]];
    const kinds = [MedalKind.silver, MedalKind.gold, MedalKind.bronze];
    const heights = [78.0, 108.0, 62.0];
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(child: _Step(entry: order[i], kind: kinds[i], height: heights[i])),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.entry, required this.kind, required this.height});
  final ScoreEntry entry;
  final MedalKind kind;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final initial = entry.name.trim().isEmpty ? '?' : entry.name.trim().characters.first.toUpperCase();
    return GestureDetector(
      onTap: entry.key.startsWith('row') ? null : () => showPlayerProfile(context, entry),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MedalIcon(kind: kind, size: kind == MedalKind.gold ? 54 : 44),
          Container(
            width: kind == MedalKind.gold ? 62 : 52,
            height: kind == MedalKind.gold ? 62 : 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.card,
              border: Border.all(color: kind.color, width: 4),
              boxShadow: Gem.glow(kind.color, entry.you ? 1 : 0.4),
            ),
            child: Text(initial, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: p.ink)),
          ),
          const SizedBox(height: 4),
          Text(
            entry.you ? '${entry.name} (you)' : entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          Container(
            height: height,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [kind.color, Color.lerp(kind.color, Gem.navy, 0.5)!],
              ),
            ),
            child: Text(
              '${entry.points}\npts',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900, height: 1.1, color: Gem.navy),
            ),
          ),
        ],
      ),
    );
  }
}

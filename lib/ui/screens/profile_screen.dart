import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/slots.dart';
import '../../data/api_client.dart';
import '../../data/auth_repository.dart';
import '../../data/profile_service.dart';
import '../../data/puzzle_library.dart';
import '../../data/records_repository.dart';
import '../../models/records.dart';
import '../feedback.dart';
import '../share_card.dart';
import '../theme.dart';
import '../../data/avatar_store.dart';
import '../widgets/avatar.dart';
import '../widgets/candy.dart';
import '../widgets/common.dart';
import 'words_screen.dart';

/// Who is playing, their record, and their settings.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final auth = context.watch<AuthRepository>();
    final records = context.watch<RecordsRepository>();
    final library = context.watch<PuzzleLibrary>();
    final stats = records.stats;
    final feedback = context.watch<GameFeedback>();
    final account = auth.account;
    if (account == null) return const SizedBox.shrink();
    final avatars = context.watch<AvatarStore>();
    final ofDay = Slot.forDate(puzzleDate(DateTime.now())).length;
    final solvedToday = library.todaysPuzzles.where((p) => records.finished(p.id)).length;

    return Scaffold(
      body: CandyBackdrop(
        child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const PageTitle('Profile'),
            // The avatar, large, ringed by today's progress, with a pencil to change it.
            Center(
              child: AvatarRing(
                avatar: avatars.avatar,
                progress: solvedToday / ofDay,
                badge: '$solvedToday/$ofDay',
                size: 140,
                onEdit: () => _chooseAvatar(context, avatars),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Text(account.displayName, style: t.headlineSmall, textAlign: TextAlign.center),
                  Text(
                    account.email,
                    style: TextStyle(color: p.inkSoft),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$solvedToday of $ofDay solved today',
                    style: TextStyle(color: p.success, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      StatTile(
                        label: 'Solved',
                        value: '${stats.puzzlesCompleted}',
                        icon: Icons.check_circle_outline_rounded,
                      ),
                      const SizedBox(width: 10),
                      StatTile(
                        label: 'Current streak',
                        value: '${stats.currentStreak}',
                        icon: Icons.local_fire_department_outlined,
                      ),
                      const SizedBox(width: 10),
                      StatTile(
                        label: 'Longest streak',
                        value: '${stats.longestStreak}',
                        icon: Icons.military_tech_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _WordsTile(solved: stats.puzzlesCompleted),
                      const SizedBox(width: 10),
                      StatTile(
                        label: "Today's medal",
                        value: medalFor(solvedToday, ofDay: ofDay) ?? '—',
                        icon: Icons.emoji_events_outlined,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const _Section(children: [_AboutTile()]),
            const SizedBox(height: 12),
            _Section(
              children: [
                Builder(
                  builder: (tile) => ListTile(
                    leading: const Icon(Icons.ios_share_rounded),
                    title: const Text('Share BluJem'),
                    subtitle: const Text('Invite friends to play'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => shareApp(tile, stats: stats),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              children: [
                ListTile(
                  leading: const Icon(Icons.alternate_email_rounded),
                  title: const Text('Leaderboard name'),
                  subtitle: Text(account.username.isEmpty ? 'Not set' : account.username),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _changeUsername(context, account.username),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_outlined),
                  title: const Text('Sound'),
                  value: !feedback.muted,
                  onChanged: (_) => feedback.toggleMuted(),
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Licenses'),
                  onTap: () => showLicensePage(context: context, applicationName: 'BluJem'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              children: [
                ListTile(
                  leading: Icon(Icons.logout_rounded, color: p.warning),
                  title: Text(
                    'Sign out',
                    style: TextStyle(color: p.warning, fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    // Opened from Home's avatar: back to Home, signed out.
                    Navigator.of(context).popUntil((route) => route.isFirst);
                    auth.signOut();
                  },
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Other players see your leaderboard name and your About me — never your email, unless you write it there.',
                style: TextStyle(color: p.inkFaint, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Future<void> _chooseAvatar(BuildContext context, AvatarStore avatars) async {
    final picked = await pickAvatar(context, avatars.avatar);
    if (picked == null || picked == avatars.avatar) return;
    try {
      await avatars.choose(picked);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Couldn't save your avatar. Try again in a moment.")));
    }
  }

  Future<void> _changeUsername(BuildContext context, String current) async {
    final controller = TextEditingController(text: current);
    final auth = context.read<AuthRepository>();
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Leaderboard name'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(helperText: '3–16 letters, numbers or underscores.', errorText: error),
            onChanged: (_) => setState(() => error = null),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            ListenableBuilder(
              listenable: auth,
              builder: (_, _) => FilledButton(
                onPressed: auth.busy
                    ? null
                    : () async {
                        final problem = await auth.changeUsername(controller.text);
                        if (!context.mounted) return;
                        if (problem == null) {
                          Navigator.pop(context, true);
                        } else {
                          setState(() => error = problem);
                        }
                      },
                child: Text(auth.busy ? 'Saving…' : 'Save'),
              ),
            ),
          ],
        ),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("You're now ${auth.account?.username} on the leaderboard.")));
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    ),
  );
}

/// "About me": a few lines other players see when they tap this player on
/// the leaderboard.
class _AboutTile extends StatefulWidget {
  const _AboutTile();

  @override
  State<_AboutTile> createState() => _AboutTileState();
}

class _AboutTileState extends State<_AboutTile> {
  String? _about;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await context.read<ProfileService>().load();
    if (!mounted) return;
    setState(() {
      _about = profile?.about;
      _failed = profile == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final about = _about;
    return ListTile(
      leading: const Icon(Icons.badge_outlined),
      title: const Text('About me'),
      subtitle: Text(
        _failed
            ? "Couldn't load — tap to try again"
            : about == null
            ? 'Loading…'
            : about.isEmpty
            ? 'Add a few lines for other players: name, hobbies, how to reach you'
            : about,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: about == null || about.isEmpty ? p.inkFaint : p.inkSoft),
      ),
      trailing: const Icon(Icons.edit_outlined),
      onTap: _failed ? _load : (about == null ? null : () => _edit(about)),
    );
  }

  Future<void> _edit(String current) async {
    final service = context.read<ProfileService>();
    final controller = TextEditingController(text: current);
    String? error;
    var saving = false;
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('About me'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: ProfileService.maxAbout,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: 'Name, about me, hobbies, phone or email…',
                  errorText: error,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Everyone signed in to BluJem can read this when they tap your name on the leaderboard. '
                "Share only what you're happy to make public.",
                style: TextStyle(color: context.palette.inkSoft, fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setState(() => saving = true);
                      try {
                        final text = await service.saveAbout(controller.text);
                        if (context.mounted) Navigator.pop(context, text);
                      } on ApiException catch (e) {
                        setState(() {
                          saving = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
    if (saved != null && mounted) setState(() => _about = saved);
  }
}

/// "Words": how many words the player has cracked; tap for all of them, by date.
class _WordsTile extends StatefulWidget {
  const _WordsTile({required this.solved});

  /// Puzzles finished: when it changes, the count is fetched again.
  final int solved;

  @override
  State<_WordsTile> createState() => _WordsTileState();
}

class _WordsTileState extends State<_WordsTile> {
  int? _count;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_WordsTile old) {
    super.didUpdateWidget(old);
    if (old.solved != widget.solved) _load();
  }

  Timer? _retry;

  /// Fetches the count; offline (say, the app just opened), it tries again
  /// a little later rather than staying at "…".
  Future<void> _load() async {
    _retry?.cancel();
    final list = await context.read<ProfileService>().crackedWords();
    if (!mounted) return;
    if (list == null) {
      _retry = Timer(const Duration(seconds: 20), _load);
      return;
    }
    setState(() => _count = list.fold<int>(0, (n, x) => n + x.words.length));
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StatTile(
    label: 'Words',
    value: _count == null ? '…' : '$_count',
    icon: Icons.menu_book_rounded,
    onTap: () async {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WordsScreen()));
      if (mounted) _load();
    },
  );
}

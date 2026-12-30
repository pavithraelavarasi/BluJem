import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_updates.dart';
import '../data/store_build.dart';
import '../data/store_updates.dart';
import '../data/auth_repository.dart';
import '../game/game_controller.dart';
import '../models/puzzle.dart';
import 'screens/admin_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/play_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/upcoming_screen.dart';
import 'theme.dart';
import 'widgets/candy.dart';
import 'widgets/game_nav.dart';
import 'widgets/guide.dart';
import 'widgets/splash.dart';

class BluJemApp extends StatelessWidget {
  const BluJemApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BluJem',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    // Always light: the sheet is a newspaper page, and the board is
    // designed for paper, not for a phone set to dark mode.
    themeMode: ThemeMode.light,
    home: const _Gate(),
    // The logo introduction, over an app that is already loading.
    builder: (context, child) => SplashOverlay(child: child ?? const SizedBox.shrink()),
  );
}

/// Sign-in first: the game only exists once there is an account behind it.
/// Signing in or out also swaps whose game and record are on the device.
class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  @override
  Widget build(BuildContext context) {
    final account = context.select<AuthRepository, String?>((a) => a.account?.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<GameController>().onAccountChanged(account);
    });
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: account == null ? const AuthScreen() : _Shell(key: ValueKey(account)),
    );
  }
}

class _Shell extends StatefulWidget {
  const _Shell({super.key});

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _tab = 0;

  /// An update was offered this launch; no second one is.
  bool _offered = false;

  /// An admin account's app has looked at the admin update channel this launch.
  bool _adminChecked = false;
  final _leaderboard = GlobalKey<LeaderboardScreenState>();

  static const _destinations = [
    (Icons.home_outlined, Icons.home_rounded, 'Today'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'History'),
    (Icons.leaderboard_outlined, Icons.leaderboard_rounded, 'Ranks'),
  ];

  /// Admins also get the puzzle upload.
  static const _showUpload = false;
  static const _admin = (Icons.upload_outlined, Icons.upload_rounded, 'Upload');

  /// Admin accounts only: puzzles whose day has not come, to play as a test.
  static const _upcoming = (Icons.event_note_outlined, Icons.event_note_rounded, 'Upcoming');

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
    // New to the app: a short tour, once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(showTourIfNew(context));
    });
  }

  /// Offers a newer published version, once per launch.
  Future<void> _checkForUpdate({bool admin = false}) async {
    if (storeBuild || (!kIsWeb && Platform.isIOS)) return _checkStoreForUpdate();
    if (_offered) return;
    final updates = context.read<AppUpdates>();
    final release = await updates.newer(admin: admin);
    if (release == null || !mounted || _offered) return;
    _offered = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(updates: updates, release: release),
    );
  }

  /// A store build: the store installs updates. Android asks Play to; an
  /// iPhone is told a newer version is on the App Store and sent there.
  Future<void> _checkStoreForUpdate() async {
    final store = context.read<StoreUpdates>();
    if (!kIsWeb && Platform.isIOS) {
      final release = await store.newerOnAppStore();
      if (release == null || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _StoreUpdateDialog(release: release),
      );
    } else {
      await store.offerPlayUpdate();
    }
  }

  void _select(int tab) {
    setState(() => _tab = tab);
    if (tab == 2) _leaderboard.currentState?.refresh();
  }

  Future<void> _play({Puzzle? puzzle}) async {
    final game = context.read<GameController>();
    puzzle == null ? game.openToday() : game.openPuzzle(puzzle);
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => PlayScreen(onOpenLeaderboard: () => _select(2))));
  }

  @override
  Widget build(BuildContext context) {
    // The Upload tab is switched off for now (set [_showUpload] back to true
    // to bring it back for admins); puzzles are uploaded from the admin web page.
    final admin = _showUpload && context.select<AuthRepository, bool>((a) => a.account?.isAdmin ?? false);
    final upcoming = context.select<AuthRepository, bool>((a) => a.account?.isAdmin ?? false);
    if (upcoming && !_adminChecked) {
      // The account arrives after the app starts: now that it is known to be an
      // admin's, look for updates offered to admins too.
      _adminChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_checkForUpdate(admin: true));
      });
    }
    final pages = [
      HomeScreen(
        onPlayToday: _play,
        onOpen: (p) => _play(puzzle: p),
        // No Profile tab: the avatar on Home opens it.
        onOpenProfile: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen())),
      ),
      HistoryScreen(onOpen: (p) => _play(puzzle: p)),
      LeaderboardScreen(key: _leaderboard),
      if (admin) const AdminScreen(),
      if (upcoming) UpcomingScreen(onOpen: (p) => _play(puzzle: p)),
    ];
    final destinations = [..._destinations, if (admin) _admin, if (upcoming) _upcoming];
    final body = CandyBackdrop(
      child: IndexedStack(index: _tab.clamp(0, pages.length - 1), children: pages),
    );
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final p = context.palette;

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _tab.clamp(0, pages.length - 1),
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Image.asset('assets/images/blujem_logo.png', width: 72, semanticLabel: 'BluJem'),
              ),
              destinations: [
                for (final (icon, selected, label) in destinations)
                  NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: Text(label)),
              ],
            ),
            VerticalDivider(width: 1, color: p.rule),
            Expanded(
              child: Center(
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: body),
              ),
            ),
          ],
        ),
      );
    }
    // The bar floats over the same sky as the pages, not on a strip of its own.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CandyBackdrop(
        child: Column(
          children: [
            // Pages end just above the bar; their last few pixels fade out, so
            // scrolling content never meets a hard edge.
            Expanded(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0, 0.965, 1],
                ).createShader(r),
                // The bar already clears the home indicator; the pages must not reserve it twice.
                child: MediaQuery.removePadding(
                  context: context,
                  removeBottom: true,
                  child: IndexedStack(index: _tab.clamp(0, pages.length - 1), children: pages),
                ),
              ),
            ),
            GameNavBar(selected: _tab.clamp(0, pages.length - 1), onSelect: _select, items: destinations),
          ],
        ),
      ),
    );
  }
}

/// A newer version is out: what changed, and the download straight into
/// Android's installer.
class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.updates, required this.release});

  final AppUpdates updates;
  final AppRelease release;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  String? _error;

  Future<void> _update() async {
    setState(() {
      _progress = 0;
      _error = null;
    });
    final apk = await widget.updates.download(widget.release, (p) {
      if (mounted) setState(() => _progress = p);
    });
    if (!mounted) return;
    if (apk == null) {
      setState(() {
        _progress = null;
        _error = 'The download did not finish. Check your connection and try again.';
      });
      return;
    }
    await widget.updates.install(apk);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final release = widget.release;
    final downloading = _progress != null;
    return AlertDialog(
      title: Text('BluJem ${release.versionName} is here'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(release.notes.isNotEmpty ? release.notes : 'A new version is ready to install.'),
          if (downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progress == 0 ? null : _progress),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: context.palette.warning)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: downloading ? null : () => Navigator.of(context).pop(), child: const Text('Later')),
        FilledButton(onPressed: downloading ? null : _update, child: Text(downloading ? 'Downloading…' : 'Update')),
      ],
    );
  }
}

/// A newer version is on the App Store: a link to it, nothing downloaded here.
class _StoreUpdateDialog extends StatelessWidget {
  const _StoreUpdateDialog({required this.release});

  final StoreRelease release;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('BluJem ${release.version} is here'),
      content: Text(release.notes.isNotEmpty ? release.notes : 'A new version is ready on the App Store.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Later')),
        FilledButton(
          onPressed: () async {
            await launchUrl(release.url, mode: LaunchMode.externalApplication);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Update'),
        ),
      ],
    );
  }
}

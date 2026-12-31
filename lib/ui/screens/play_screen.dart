import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:no_screenshot/no_screenshot.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/dates.dart';
import '../../data/puzzle_library.dart';
import '../../data/records_repository.dart';
import '../../game/board.dart';
import '../../game/game_controller.dart';
import '../feedback.dart';
import '../share_card.dart';
import '../theme.dart';
import '../tokens.dart';
import '../widgets/celebration.dart';
import '../widgets/juice.dart';
import '../widgets/play_parts.dart';
import '../widgets/candy.dart';
import '../widgets/gem_art.dart';
import '../widgets/sheet_views.dart';
import '../widgets/tile_row.dart';
import '../widgets/write_up_card.dart';

/// Playing one puzzle on one page: the cartoon big on top, the words one at a
/// time below it (each slides in from the right once the one before is solved,
/// or swipe to any), and the final answer under them.
class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key, required this.onOpenLeaderboard});
  final VoidCallback onOpenLeaderboard;

  /// Whether a game is on screen, so nothing else lifts its screenshot block.
  static bool open = false;

  /// Screenshots are blocked only while a game is in progress: not before it
  /// starts, and not once it has ended.
  static bool blocksScreenshots({required bool started, required bool completed}) => started && !completed;

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> with WidgetsBindingObserver {
  late final GameController game = context.read<GameController>();
  late final GameFeedback feedback = context.read<GameFeedback>();
  late final ShakeDetector _shake = ShakeDetector(_onShake);
  final _keys = FocusNode(debugLabel: 'board keys');

  /// The words, one to a page, swiped or advanced as each is solved.
  late final PageController _wordPager = PageController(initialPage: _firstOpenWord());

  /// The word page showing now.
  int _wordPage = 0;

  /// The final answer's square picked by a tap, waiting for the second one
  /// to trade places with.
  int? _swapFrom;

  /// The wordless cartoon for the puzzle on screen, fetched once.
  Future<File?>? _wordlessLoad;
  String _wordlessFor = '';

  /// The row last tapped or touched; hints and the underscore follow it.
  int? _focus;
  bool _congratulated = false;

  /// Every word is in and the answer row is waiting.
  bool _finalReady = false;

  /// Confetti over the board, once, the moment the puzzle is solved.
  bool _celebrate = false;

  /// Words solved so far, so each new one gets its word of praise.
  int _solvedWords = 0;

  /// The praise showing now: "Nice!", "Great!"… or "Cracked it!" at the end.
  /// [at] is where it pops up: over the word just solved, so no other word is
  /// covered while the clock runs (null: the middle, for the finish).
  ({String text, Color color, bool big, int tick, Offset? at})? _praise;

  /// Which words were solved before the last change, and where each word's row
  /// is on screen, to find the one just solved.
  Set<int> _solvedIds = {};
  final Map<int, GlobalKey> _rowKeys = {};
  final GlobalKey _bodyKey = GlobalKey();

  /// The middle of word [id]'s row, in the play area's own coordinates.
  Offset? _rowCentre(int id) {
    final row = _rowKeys[id]?.currentContext?.findRenderObject();
    final body = _bodyKey.currentContext?.findRenderObject();
    if (row is! RenderBox || body is! RenderBox || !row.attached || !body.attached) return null;
    final centre = row.localToGlobal(row.size.center(Offset.zero));
    final at = body.globalToLocal(centre);
    // A row scrolled out of sight has nowhere to pop up.
    return at.dy < 0 || at.dy > body.size.height ? null : at;
  }

  void _cheer(String text, Color color, {bool big = false, Offset? at}) {
    if (!mounted) return;
    // A word's praise never goes in the middle, where it could hide a word:
    // if its row is out of sight (a small screen that scrolls), it shows up in
    // the strip at the very top, above the words.
    if (!big && at == null) at = const Offset(0, 28);
    final tick = (_praise?.tick ?? 0) + 1;
    setState(() => _praise = (text: text, color: color, big: big, tick: tick, at: at));
    Future.delayed(Duration(milliseconds: big ? 1800 : 1350), () {
      if (mounted && _praise?.tick == tick) setState(() => _praise = null);
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // No screenshots or recordings while a game is being played: the puzzle
    // stays a puzzle. Before it starts and once it has ended they are allowed,
    // so a finished puzzle can be shared.
    PlayScreen.open = true;
    game.onSound = feedback.play;
    game.onHintUnavailable = () {
      if (!mounted) return;
      _note(const Text('This needs a connection to BluJem. Try again in a moment.'));
    };
    game.onHintNeedsSignIn = () {
      if (!mounted) return;
      _note(const Text('Sign in to use hints.'));
    };
    game.addListener(_onGame);
    // A run left part-way carries on, its clock running again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) game.boardShown();
    });
    _congratulated = game.completed;
    _wordPage = _firstOpenWord();
    _finalReady = _isFinalReady;
    _solvedWords = game.started ? game.board.words.where((w) => w.solved).length : 0;
    _solvedIds = game.started
        ? {
            for (final w in game.board.words)
              if (w.solved) w.id,
          }
        : {};
    _onGame();
  }

  /// Whether screenshots are blocked right now.
  bool _shotsBlocked = false;

  /// Blocks screenshots while a game is in progress, and only then.
  void _syncScreenshots() {
    final block = PlayScreen.blocksScreenshots(started: game.started, completed: game.completed);
    if (block == _shotsBlocked) return;
    _shotsBlocked = block;
    final shots = NoScreenshot.instance;
    unawaited((block ? shots.screenshotOff() : shots.screenshotOn()).catchError((Object _) => false));
  }

  @override
  void dispose() {
    PlayScreen.open = false;
    unawaited(NoScreenshot.instance.screenshotOn().catchError((Object _) => false));
    WidgetsBinding.instance.removeObserver(this);
    game.removeListener(_onGame);
    // Off the board, the clock holds and the run waits as it is.
    // Just after the screen is gone, so no other screen redraws mid-teardown.
    scheduleMicrotask(game.boardHidden);
    _shake.stop();
    _wordPager.dispose();
    _keys.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) game.onResumed();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) game.onLeftApp();
  }

  /// Goes up with each shake, for the rows to jiggle.
  int _shuffleTick = 0;

  /// A shake, once the phone has come to rest: every unsolved word jumbled
  /// again — felt (a double buzz), seen (the words jiggle and their letters
  /// glide, while the phone is still so they can be watched) and said (a note).
  /// A short note, pinned to the top of the screen so it never covers the letters.
  void _note(Widget content, {Duration duration = const Duration(seconds: 2), bool closeIcon = false}) {
    final media = MediaQuery.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: content,
          duration: duration,
          showCloseIcon: closeIcon,
          closeIconColor: Colors.white,
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, media.size.height - media.padding.top - 76),
        ),
      );
  }

  void _onShake() {
    if (_asking) return;
    unawaited(_shakeMix());
  }

  Future<void> _shakeMix() async {
    if (!await _okToShuffle()) return;
    if (!game.rescramble() || !mounted) return;
    unawaited(shuffleBuzz());
    setState(() => _shuffleTick++);
    _note(
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shuffle_rounded, color: Colors.white, size: 20),
          SizedBox(width: 8),
          Text('Letters reshuffled', style: TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
      duration: const Duration(milliseconds: 1600),
    );
  }

  bool _tipChecked = false;

  /// Once per phone, the first time a puzzle is being played: how to lock
  /// letters. Nothing else is said about it on the board.
  Future<void> _lockTip() async {
    if (_tipChecked) return;
    _tipChecked = true;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('lock_tip_seen_v1') == true) return;
    await prefs.setBool('lock_tip_seen_v1', true);
    if (!mounted || game.completed) return;
    _note(
      const Row(
        children: [
          Icon(Icons.lock_rounded, color: Gem.gold),
          SizedBox(width: 12),
          Expanded(child: Text('Tip: hold a letter to lock it. Slide across several to lock them together.')),
        ],
      ),
      duration: const Duration(seconds: 7),
      closeIcon: true,
    );
  }

  void _onGame() {
    _syncScreenshots();
    if (game.started && !game.completed) {
      _shake.start();
      _lockTip();
    } else {
      _shake.stop();
    }
    if (!game.started || game.completed) _swapFrom = null;
    if (!game.started) {
      _congratulated = _celebrate = false;
      _solvedWords = 0;
      _solvedIds = {};
    } else {
      final solvedNow = {
        for (final w in game.board.words)
          if (w.solved) w.id,
      };
      final solved = solvedNow.length;
      if (solved > _solvedWords && !game.answersShown && !game.completed) {
        final p = context.palette;
        final fresh = solvedNow.difference(_solvedIds);
        _cheer(praiseFor(solved), p.rowColor(solved - 1), at: fresh.isEmpty ? null : _rowCentre(fresh.first));
      }
      final fresh = solvedNow.difference(_solvedIds);
      if (fresh.isNotEmpty && !game.completed) _advanceFrom(fresh.first);
      _solvedWords = solved;
      _solvedIds = solvedNow;
    }
    final ready = _isFinalReady;
    if (ready && !_finalReady) {
      // After the last word's own feedback, so the two do not run together;
      // the cartoon opens for the answer.
      Future.delayed(const Duration(milliseconds: 400), () {
        if (!mounted || !_isFinalReady) return;
        feedback.finalReady();
      });
    }
    _finalReady = ready;
    if (game.completed && !_congratulated) {
      _congratulated = true;
      if (mounted) setState(() => _celebrate = true);
      if (!game.answersShown && !game.board.finalRow.revealed) {
        _cheer(game.score?.perfect ?? false ? 'Perfect!' : 'Cracked it!', context.palette.accent, big: true);
      }
      // The results do not open by themselves: the player reads the answer and the
      // write-up in the solved window and taps "See results" when ready.
    }
  }

  bool get _isFinalReady => game.started && !game.completed && game.board.allWordsSolved;

  void _showResults() {
    if (!mounted) return;
    showCompletionSheet(
      context,
      game,
      streak: context.read<RecordsRepository>().stats.currentStreak,
      onLeaderboard: () {
        Navigator.of(context).maybePop();
        widget.onOpenLeaderboard();
      },
      // Done leaves the puzzle for the list, not back to the finished board.
      onDone: () {
        if (mounted) Navigator.of(context).maybePop();
      },
    );
  }

  /// A dialog open: shakes wait for it.
  bool _asking = false;

  /// The first time ever a player does something that costs points (a hint, a
  /// shuffle), it says so once and asks; never again after. True to go ahead.
  Future<bool> _firstTime(
    String key, {
    required IconData icon,
    required String title,
    required String body,
    required String go,
  }) async {
    if (!game.pointsAtStake || feedback.told(key)) return true;
    _asking = true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(icon, size: 32),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(go)),
        ],
      ),
    );
    _asking = false;
    // Told once, whichever way they answer.
    feedback.markTold(key);
    return yes == true && mounted;
  }

  Future<bool> _okToShuffle() => _firstTime(
    'shuffle_cost',
    icon: Icons.shuffle_rounded,
    title: 'Mixing costs points',
    body:
        'Each time you shake the phone to mix the letters it takes '
        '${GameController.shufflePoints} points off, up to ${GameController.shuffleMax} a puzzle.',
    go: 'Mix the letters',
  );

  /// The first word not solved yet, or the first word.
  int _firstOpenWord() {
    final words = game.started ? game.board.words : const <RowState>[];
    final at = words.indexWhere((w) => !w.solved);
    // All four in: the answer page.
    return at < 0 ? words.length : at;
  }

  /// Slides the pager to word [id] if it is not the one showing.
  void _showWord(int id) {
    final words = game.board.words;
    // The answer page is the one after the last word, and exists only once
    // all the words are solved.
    if (id == finalRowId && !game.board.allWordsSolved) return;
    final at = id == finalRowId ? words.length : words.indexWhere((w) => w.id == id);
    if (at < 0 || at == _wordPage || !_wordPager.hasClients) return;
    unawaited(_wordPager.animateToPage(at, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic));
  }

  /// A word was solved: after its pop, the next unsolved one slides in from
  /// the right (round to the first one when the rest are behind it).
  void _advanceFrom(int solvedId) {
    Future.delayed(const Duration(milliseconds: 750), () {
      if (!mounted || game.completed) return;
      final words = game.board.words;
      final from = words.indexWhere((w) => w.id == solvedId);
      final order = [for (var i = 1; i <= words.length; i++) (from + i) % words.length];
      final next = order.where((i) => !words[i].solved).firstOrNull;
      // Every word in: on to the answer.
      _showWord(next == null ? finalRowId : words[next].id);
    });
  }

  void _onWordPage(int page) {
    final words = game.board.words;
    setState(() {
      _wordPage = page;
      if (page >= words.length) {
        _focus = finalRowId;
      } else if (!words[page].solved) {
        _focus = words[page].id;
      }
    });
    feedback.notePageTurn();
  }

  /// The final answer: tap a letter, then another, and they trade places.
  void _tapFinal(int index) {
    _focusRow(finalRowId);
    final at = _swapFrom;
    if (at == null) {
      setState(() => _swapFrom = index);
    } else if (at == index) {
      setState(() => _swapFrom = null);
    } else {
      setState(() => _swapFrom = null);
      game.swapLetters(finalRowId, at, index);
    }
  }

  // ------------------------------------------------------------- keyboard

  /// Type to form, Backspace to step back, Tab to move rows, ⌘Z to undo.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent || !game.started || game.completed) return KeyEventResult.ignored;
    final target = game.hintTarget(_focus);
    if (target == null) return KeyEventResult.ignored;
    final row = game.board.row(target)!;
    // Typing a word: it comes to the front.
    if (target != finalRowId) _showWord(target);
    final keys = HardwareKeyboard.instance;
    final key = event.logicalKey;

    if ((keys.isMetaPressed || keys.isControlPressed) && key == LogicalKeyboardKey.keyZ) {
      game.undo();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab || key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp) {
      final open = game.board.rows.where((r) => !r.solved).map((r) => r.id).toList();
      if (open.isEmpty) return KeyEventResult.handled;
      final step = keys.isShiftPressed || key == LogicalKeyboardKey.arrowUp ? -1 : 1;
      final at = open.indexOf(target);
      final to = open[(at + step) % open.length];
      setState(() => _focus = to);
      if (to != finalRowId) _showWord(to);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      final formed = game.board.formedIn(target);
      if (formed > 0) game.tapLetter(target, formed - 1);
      return KeyEventResult.handled;
    }
    final char = event.character?.toUpperCase();
    if (char != null && RegExp(r'^[A-Z]$').hasMatch(char)) {
      final from = game.board.formedIn(target);
      final letters = row.letters;
      for (var i = from; i < letters.length; i++) {
        if (letters[i] == char) {
          game.tapLetter(target, i);
          break;
        }
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ------------------------------------------------------------- building

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([game, feedback, context.read<PuzzleLibrary>()]),
      builder: (context, _) {
        final playing = game.started && !game.awaitingToday;
        return Scaffold(
          appBar: AppBar(
            // Only what a player glances at: the day, the clock, the menu.
            // While playing, the room goes to the clock and the buttons.
            title: playing
                ? null
                : Text(
                    game.awaitingToday ? dayLabel() : dayLabel(game.puzzle.publishDate),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
            actions: [
              if (playing && game.showsMultiplier) ...[
                SpeedChip(seconds: game.pointsSeconds),
                const SizedBox(width: 6),
              ],
              if (playing) ClockChip(game: game),
              if (playing &&
                  !game.completed &&
                  (game.peekCosts || game.cartoonPeeked) &&
                  game.puzzle.wordlessKey.isNotEmpty)
                IconButton(
                  tooltip: game.cartoonPeeked
                      ? 'See the full cartoon again'
                      : 'See the full cartoon (−${GameController.peekPoints} points)',
                  onPressed: () => unawaited(_fullCartoon()),
                  icon: const _GlowIcon(Icons.image_search_rounded, Gem.gemBlue),
                ),
              if (playing && !game.completed)
                IconButton(
                  tooltip: game.pointsAtStake ? 'Hint (−${GameController.hintPoints} points)' : 'Hint',
                  // Its own buzz and chime come with the hint.
                  onPressed: game.hinting || game.hintTarget(_focus) == null
                      ? null
                      : () => unawaited(_hint(game.hintTarget(_focus)!)),
                  icon: const _GlowIcon(Icons.lightbulb_rounded, Gem.gold),
                ),
              IconButton(
                tooltip: 'How to play',
                onPressed: () => showHowToPlay(context, pointsOn: game.scores.available && !game.playedBefore),
                icon: const Icon(Icons.help_outline_rounded),
              ),
              _MoreMenu(game: game, feedback: feedback, playing: playing),
            ],
          ),
          body: CandyBackdrop(
            child: SafeArea(
              top: false,
              child: playing
                  ? Stack(
                      key: _bodyKey,
                      children: [
                        _board(context),
                        if (_celebrate) const Positioned.fill(child: ConfettiBurst()),
                        if (_praise case final praise?)
                          if (praise.at case final at?)
                            // Over the word just solved, small, so the next
                            // word stays in sight and the clock keeps its value.
                            Positioned(
                              left: 0,
                              right: 0,
                              top: at.dy - 20,
                              child: Center(
                                child: PraiseBanner(
                                  key: ValueKey(praise.tick),
                                  text: praise.text,
                                  color: praise.color,
                                  small: true,
                                ),
                              ),
                            )
                          else
                            Positioned.fill(
                              child: Align(
                                alignment: const Alignment(0, -0.3),
                                child: PraiseBanner(
                                  key: ValueKey(praise.tick),
                                  text: praise.text,
                                  color: praise.color,
                                  big: praise.big,
                                ),
                              ),
                            ),
                      ],
                    )
                  : _beforeStart(context),
            ),
          ),
        );
      },
    );
  }

  Widget _beforeStart(BuildContext context) {
    final library = context.read<PuzzleLibrary>();
    final p = context.palette;
    final canStart = !game.awaitingToday;
    return Column(
      children: [
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (game.awaitingToday && !library.checked)
                    const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (game.awaitingToday)
                    NoticeCard(
                      icon: Icons.hourglass_top_rounded,
                      title: "Today's puzzle isn't up yet",
                      body: "It hasn't been published yet. We'll check every minute and switch to it as soon as it's here.",
                      action: TextButton.icon(
                        onPressed: library.syncing ? null : library.sync,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(library.syncing ? 'Checking…' : 'Check again'),
                      ),
                    )
                  else ...[
                    if (game.standingIn) ...[
                      NoticeCard(
                        icon: Icons.schedule_rounded,
                        title: "Today's puzzle isn't up yet",
                        body: game.playedBefore
                            ? 'You already finished ${library.standInDayName()} puzzle. You can play it again for fun — no points this time.'
                            : "Here's ${library.standInDayName()} puzzle to play while you wait. We'll switch to today's when it's ready.",
                      ),
                      const SizedBox(height: 16),
                    ],
                    StartCard(
                      game: game,
                      fromDay: game.isDaySlot && !game.standingIn ? null : longDate(game.puzzle.publishDate),
                      pointsOn: game.scores.available && !game.playedBefore,
                      streak: context.watch<RecordsRepository>().stats.currentStreak,
                      bestSeconds: context.watch<RecordsRepository>().stats.bestSeconds,
                    ),
                  ],
                  if (game.awaitingToday) ...[
                    const SizedBox(height: 16),
                    Text('While you wait', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text('Open an earlier puzzle from History.', style: TextStyle(color: p.inkSoft)),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (canStart)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: StartBar(game: game),
          ),
      ],
    );
  }

  Widget _board(BuildContext context) {
    final p = context.palette;
    final board = game.board;
    final puzzle = game.puzzle;
    final active = game.completed ? null : game.hintTarget(_focus);
    final longest = board.words.fold<int>(0, (a, w) => max(a, w.length));

    return Focus(
      focusNode: _keys,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            children: [
              if (game.alreadyScored)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Already scored — replays earn no new points.',
                    style: TextStyle(color: p.inkSoft, fontSize: 13),
                  ),
                ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: game.showResumedNotice
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: p.card,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.accent),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_arrow_rounded, size: 18, color: p.accent),
                              const SizedBox(width: 6),
                              const Text('Time resumed', style: TextStyle(fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (_showResultWindow)
                // Solved, with a write-up: one scrolling window in place of the
                // cartoon, gems and tiles: the whole cartoon across the width,
                // the final answer in plain words, then the write-up.
                Expanded(child: _resultWindow(context))
              else ...[
                // The cartoon, as big as the page allows: without its words until
                // the four are solved, then the whole cartoon with its riddle.
                Expanded(child: _picture(context)),
                const SizedBox(height: 6),
                _wordDots(context),
                const SizedBox(height: 4),
                // One word at a time. The next slides in from the right once a
                // word is solved; swipe either way to visit any. The final answer
                // is a fifth page that appears only once all four words are solved.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  height: (board.allWordsSolved || _wordPage >= board.words.length ? 184 : 108),
                  child: PageView.builder(
                    controller: _wordPager,
                    // A dragged letter floats above the finger, over the page edge.
                    clipBehavior: Clip.none,
                    onPageChanged: _onWordPage,
                    itemCount: board.words.length + (board.allWordsSolved ? 1 : 0),
                    itemBuilder: (context, i) =>
                        i < board.words.length ? _wordPageAt(context, i, active, longest) : _finalPage(context, active),
                  ),
                ),
                if ((board.allWordsSolved || _wordPage >= board.words.length) && puzzle.finalClue.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
                    child: Text(
                      puzzle.finalClue,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: clueStyle(p),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              _ActionBar(game: game, onResults: _showResults),
            ],
          ),
        ),
      ),
    );
  }

  void _focusRow(int rowId) {
    if (_focus != rowId && game.board.row(rowId)?.solved == false) setState(() => _focus = rowId);
    _keys.requestFocus();
  }

  /// Hint: one right letter into the active word; its page comes to the front first.
  /// The whole cartoon, with its words, over the puzzle: the first look costs
  /// [GameController.peekPoints] points (asked first); after that it opens free.
  Future<void> _fullCartoon() async {
    if (game.peekCosts) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('See the full cartoon?'),
          content: Text(
            'It shows the cartoon with all its words while you solve. '
            'This takes ${GameController.peekPoints} points off your score, once; '
            'after that you can look again for free.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text('Show it (−${GameController.peekPoints})'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      game.peekCartoon();
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(c),
              child: InteractiveViewer(
                maxScale: 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CartoonView(puzzle: game.puzzle),
                ),
              ),
            ),
            IconButton.filled(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close_rounded)),
          ],
        ),
      ),
    );
  }

  Future<void> _hint(int rowId) async {
    if (!await _firstTime(
      'hint_cost',
      icon: Icons.lightbulb_rounded,
      title: 'Hints cost points',
      body:
          'Each hint takes ${GameController.hintPoints} points off that word. '
          'A run with no hints can still be a Perfect Champion.',
      go: 'Use a hint',
    )) {
      return;
    }
    if (!mounted) return;
    if (rowId != finalRowId) _showWord(rowId);
    setState(() => _focus = rowId);
    unawaited(game.hintLetter(rowId));
  }

  /// A solved word's meaning, from the glossary bundled with the app.
  Future<void> _showMeaning(String word) async {
    final meaning = await game.hints.meaningOf(word);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) {
        final t = Theme.of(sheet).textTheme;
        final p = sheet.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(word, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2)),
                const SizedBox(height: 10),
                Text(
                  meaning ?? 'No meaning saved for this word yet.',
                  style: t.bodyLarge?.copyWith(color: meaning == null ? p.inkSoft : p.ink, height: 1.4),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// A letter a hint put right was touched: it stays, and a short note says why.
  void _fixedLetter() {
    _note(const Text('You already used a hint here, and this letter is now in its correct place.'));
  }

  /// A letter the player locked was touched: it stays until a long press unlocks it.
  void _heldLetter() {
    _note(const Text('This letter is locked. Long-press it to unlock.'));
  }

  /// A long press on a letter: lock it where it is, or unlock it.
  void _lockLetter(int rowId, int from, int to) {
    _focusRow(rowId);
    from == to ? game.lockLetter(rowId, from) : game.lockLetters(rowId, from, to);
  }

  void _act(int rowId, VoidCallback action) {
    _focusRow(rowId);
    action();
  }

  /// The big picture. Before the last word it is the wordless cartoon (the
  /// picture alone); old puzzles with no wordless twin, and every puzzle once
  /// its four words are in, show the whole cartoon with its riddle.
  Widget _picture(BuildContext context) {
    final puzzle = game.puzzle;
    // The final-answer page shows the cartoon with its words, as printed.
    final whole =
        game.board.allWordsSolved ||
        game.completed ||
        puzzle.wordlessKey.isEmpty ||
        _wordPage >= game.board.words.length;
    Widget child;
    if (whole) {
      child = CartoonView(key: const ValueKey('whole'), puzzle: puzzle);
    } else {
      if (_wordlessFor != puzzle.id) {
        _wordlessFor = puzzle.id;
        _wordlessLoad = context.read<PuzzleLibrary>().wordlessImage(puzzle);
      }
      child = FutureBuilder<File?>(
        key: const ValueKey('wordless'),
        future: _wordlessLoad,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
          }
          final file = snap.data;
          // Not fetched (offline): the whole cartoon rather than nothing.
          if (file == null) return CartoonView(puzzle: puzzle);
          return Center(
            child: Semantics(
              image: true,
              label: 'Cartoon for the riddle',
              child: CartoonFrame(child: Image.file(file, fit: BoxFit.contain, gaplessPlayback: true)),
            ),
          );
        },
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
      child: AnimatedSwitcher(duration: const Duration(milliseconds: 450), child: child),
    );
  }

  /// One gemstone a word: lit in the word's colour once solved, a little
  /// larger for the one showing. Tap a gem to go to that word.
  Widget _wordDots(BuildContext context) {
    final p = context.palette;
    final words = game.board.words;
    final withFinal = game.board.allWordsSolved;
    final onWord = _wordPage < words.length ? words[_wordPage] : null;
    return SizedBox(
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ProgressGems(
            lit: [for (final w in words) w.solved, if (withFinal) game.board.finalRow.solved],
            colors: [for (var i = 0; i < words.length; i++) p.rowColor(i), p.accent],
            current: _wordPage,
            size: 30,
            onTap: (i) => _showWord(i < words.length ? words[i].id : finalRowId),
          ),
          // What the word showing is worth now: it drops by 5 with each hint.
          if (onWord != null && game.pointsAtStake)
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _WordWorth(
                    points: game.wordWorth(onWord.id),
                    solved: onWord.solved,
                    color: p.rowColor(_wordPage),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The final answer, the last page: the circled letters, swapped into place.
  /// Solved, and the admin wrote something about it: the write-up shows on
  /// the final page, in the room under the answer.
  /// Solved: the board gives way to one scrolling window (cartoon, answer, write-up).
  bool get _showResultWindow => game.completed;

  /// Once solved, a puzzle shows one scrolling window: the whole
  /// cartoon across the width, the final answer in plain words under it, then
  /// the write-up when there is one. No gems or tiles; the results bar stays below.
  Widget _resultWindow(BuildContext context) {
    final p = context.palette;
    final puzzle = game.puzzle;
    final hasWriteUp = WriteUpCard.paragraphs(puzzle.finalExplanation).isNotEmpty;
    final answer = Text(
      puzzle.finalAnswer.trim().toUpperCase(),
      key: const ValueKey('result-answer'),
      textAlign: TextAlign.center,
      style: TextStyle(color: p.accent, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1.5),
    );
    return LayoutBuilder(
      builder: (context, box) => Scrollbar(
        child: SingleChildScrollView(
          key: const ValueKey('result-window'),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasWriteUp)
                // The cartoon across the width; the write-up follows as you scroll.
                CartoonView(puzzle: puzzle, fitWidth: true)
              else
                // No write-up: the cartoon takes what is left, so the answer and
                // the note below it are in view without scrolling.
                SizedBox(
                  height: max(220.0, box.maxHeight - _resultNoteSpace),
                  child: CartoonView(puzzle: puzzle),
                ),
              const SizedBox(height: 12),
              answer,
              if (hasWriteUp) ...[
                const SizedBox(height: 12),
                WriteUpCard(text: puzzle.finalExplanation, titled: false),
              ],
              const SizedBox(height: 12),
              _WordsCard(game: game),
              if (!hasWriteUp) ...[
                const SizedBox(height: 10),
                Text(
                  resultNote,
                  key: const ValueKey('result-note'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 15, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Room kept under the cartoon, in a puzzle with no write-up, for the answer and the note.
  static const _resultNoteSpace = 190.0;

  /// Shown under the answer when a solved puzzle has no write-up, so it does not look unfinished.
  static const resultNote = 'There are many more in the archives.\nWe add three per day!\nKeep playing!';

  Widget _finalPage(BuildContext context, int? active) {
    final p = context.palette;
    final board = game.board;
    final puzzle = game.puzzle;
    final card = Align(
      alignment: Alignment.topCenter,
      child: _FinalCard(
        ready: _finalReady,
        active: active == finalRowId,
        solved: board.finalRow.solved,
        child: TileRow(
          row: board.finalRow,
          color: p.accent,
          groups: puzzle.finalGroups,
          formed: board.formedIn(finalRowId),
          hintTile: game.lastHint?.rowId == finalRowId ? game.lastHint!.tile : null,
          hintTick: game.lastHint?.rowId == finalRowId ? game.lastHint!.tick : 0,
          enabled: !game.completed,
          // Swapped, not slid: tap one letter and another, or drag one onto
          // another. No cursor: any square can go first.
          showCursor: false,
          swapMode: true,
          selected: _swapFrom,
          answerText: puzzle.finalShapeText,
          lineBreaks: puzzle.finalLineBreaks,
          maxTile: 52,
          heightFactor: 1.25,
          semanticLabel: board.finalRow.solved
              ? 'Final answer, solved'
              : 'Final answer${active == finalRowId ? ', active' : ''}',
          onTap: _tapFinal,
          onDrag: (a, b) {
            setState(() => _swapFrom = null);
            _act(finalRowId, () => game.dragLetter(finalRowId, a, b));
          },
          onMiss: () => _focusRow(finalRowId),
          onFixed: _fixedLetter,
          onHeld: _heldLetter,
          onLongPress: (a, b) => _lockLetter(finalRowId, a, b),
        ),
      ),
    );
    return card;
  }

  Widget _wordPageAt(BuildContext context, int i, int? active, int longest) {
    final p = context.palette;
    final board = game.board;
    final w = board.words[i];
    return Align(
      alignment: Alignment.topCenter,
      child: KeyedSubtree(
        key: _rowKeys.putIfAbsent(w.id, GlobalKey.new),
        child: _WordRow(
          number: i + 1,
          row: w,
          color: p.rowColor(i),
          active: w.id == active,
          sizeFor: longest,
          shuffleTick: _shuffleTick,
          formed: board.formedIn(w.id),
          hintTile: game.lastHint?.rowId == w.id ? game.lastHint!.tile : null,
          hintTick: game.lastHint?.rowId == w.id ? game.lastHint!.tick : 0,
          enabled: !game.completed,
          onTap: (x) => _act(w.id, () => game.tapLetter(w.id, x)),
          onDrag: (a, b) => _act(w.id, () => game.dragLetter(w.id, a, b)),
          onFocus: () => _focusRow(w.id),
          onFixed: _fixedLetter,
          onHeld: _heldLetter,
          onLongPress: (a, b) => _lockLetter(w.id, a, b),
          onMeaning: () => _showMeaning(w.letters),
        ),
      ),
    );
  }
}

/// What a word is worth right now, in a small pill above it. Each hint takes
/// 5 off: the number ticks down and flashes how much was lost. Once the word
/// is right it shows what was won.
class _WordWorth extends StatefulWidget {
  const _WordWorth({required this.points, required this.solved, required this.color});
  final int points;
  final bool solved;
  final Color color;

  @override
  State<_WordWorth> createState() => _WordWorthState();
}

class _WordWorthState extends State<_WordWorth> {
  int _lost = 0;

  @override
  void didUpdateWidget(_WordWorth old) {
    super.didUpdateWidget(old);
    if (widget.points < old.points) {
      setState(() => _lost = old.points - widget.points);
      Future<void>.delayed(const Duration(milliseconds: 1600), () {
        if (mounted) setState(() => _lost = 0);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fast = reduceMotion(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: widget.solved ? p.successSoft : Gem.navy.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(Gem.rPill),
            border: Border.all(color: widget.solved ? p.success : widget.color, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.diamond_rounded, size: 14, color: widget.solved ? p.success : Gem.gold),
              const SizedBox(width: 5),
              AnimatedSwitcher(
                duration: fast ? Duration.zero : Gem.quick,
                transitionBuilder: (c, a) => ScaleTransition(
                  scale: a,
                  child: FadeTransition(opacity: a, child: c),
                ),
                child: Text(
                  widget.solved ? '+${widget.points} pts' : '${widget.points} pts',
                  key: ValueKey('${widget.points}${widget.solved}'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: widget.solved ? p.success : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        AnimatedOpacity(
          duration: fast ? Duration.zero : Gem.quick,
          opacity: _lost > 0 ? 1 : 0,
          child: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              '−$_lost',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFFF6B6B)),
            ),
          ),
        ),
      ],
    );
  }
}

/// The final clue, set like a caption on the printed page.
TextStyle clueStyle(Palette p) => TextStyle(
  fontFamily: 'Georgia',
  fontFamilyFallback: const ['serif', 'Noto Serif'],
  fontSize: 17,
  height: 1.3,
  fontStyle: FontStyle.italic,
  fontWeight: FontWeight.w600,
  color: p.ink,
);

/// One word: unsolved and waiting, being played, or solved. All three look
/// playable or finished — never greyed out — so any word can be picked next.
class _WordRow extends StatefulWidget {
  const _WordRow({
    required this.number,
    required this.row,
    required this.color,
    required this.active,
    required this.sizeFor,
    required this.shuffleTick,
    required this.formed,
    required this.enabled,
    required this.onTap,
    required this.onDrag,
    required this.onFocus,
    this.hintTile,
    this.hintTick = 0,
    this.onFixed,
    this.onHeld,
    this.onLongPress,
    this.onMeaning,
  });

  final VoidCallback? onFixed;
  final VoidCallback? onHeld;
  final void Function(int from, int to)? onLongPress;

  /// The check of a solved word was tapped: show what the word means.
  final VoidCallback? onMeaning;
  final int? hintTile;
  final int hintTick;
  final int number;
  final RowState row;
  final Color color;
  final bool active;
  final int sizeFor;
  final int shuffleTick;
  final int formed;
  final bool enabled;
  final void Function(int index) onTap;
  final void Function(int from, int to) onDrag;
  final VoidCallback onFocus;

  @override
  State<_WordRow> createState() => _WordRowState();
}

class _WordRowState extends State<_WordRow> with SingleTickerProviderStateMixin {
  /// The little pop and sparkle when the word comes right.
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void didUpdateWidget(_WordRow old) {
    super.didUpdateWidget(old);
    if (widget.row.solved && !old.row.solved && !reduceMotion(context)) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final solved = widget.row.solved;
    final active = widget.active && !solved;
    final state = solved ? 'solved' : (active ? 'active' : 'unsolved, available');
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: widget.onFocus,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        // No band, line or shadow: just the letters.
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
        child: AnimatedBuilder(
          animation: _pop,
          // The letters pop 1 → 1.04 → 1 when the word comes right; the band stays put.
          builder: (context, child) => Transform.scale(scale: 1 + sin(_pop.value * pi) * 0.04, child: child),
          // No printed number: the colour tells the words apart, and the
          // right edge only fills with a check once the word is right.
          child: Row(
            children: [
              // As wide as the check on the right (8 + 28), so the letters sit in the middle.
              const SizedBox(width: 36),
              Expanded(
                child: TileRow(
                  row: widget.row,
                  maxTile: 64,
                  heightFactor: 1.35,
                  color: widget.color,
                  groups: [widget.row.length],
                  sizeFor: widget.sizeFor,
                  shuffleTick: widget.shuffleTick,
                  hintTile: widget.hintTile,
                  hintTick: widget.hintTick,
                  onFixed: widget.onFixed,
                  onHeld: widget.onHeld,
                  onLongPress: widget.onLongPress,
                  formed: widget.formed,
                  enabled: widget.enabled,
                  showCursor: active,
                  onTap: widget.onTap,
                  semanticLabel: 'Word ${widget.number}, $state',
                  onDrag: widget.onDrag,
                  onMiss: widget.onFocus,
                ),
              ),
              const SizedBox(width: 8),
              _SolvedMark(solved: solved, pop: _pop, word: widget.row.letters, onTap: widget.onMeaning),
            ],
          ),
        ),
      ),
    );
  }
}

/// The check that pops in when a word comes right; empty space before that.
class _SolvedMark extends StatelessWidget {
  const _SolvedMark({required this.solved, required this.pop, required this.word, this.onTap});
  final bool solved;
  final Animation<double> pop;
  final String word;

  /// Tapped once solved: the word's meaning.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mark = SizedBox(
      width: 28,
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // A few sparks thrown off the check as the word comes right.
          AnimatedBuilder(
            animation: pop,
            builder: (_, _) => pop.value == 0 || pop.value == 1
                ? const SizedBox.shrink()
                : CustomPaint(size: const Size(28, 28), painter: _SparkPainter(pop.value, p.accent)),
          ),
          AnimatedScale(
            scale: solved ? 1 : 0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: p.success, shape: BoxShape.circle),
              child: Icon(Icons.check_rounded, size: 18, color: p.paper),
            ),
          ),
        ],
      ),
    );
    if (!solved || onTap == null) return mark;
    // A finger-sized target around the small check.
    return Semantics(
      button: true,
      label: 'What $word means',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        child: Padding(padding: const EdgeInsets.all(8), child: mark),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final paint = Paint()..color = color.withValues(alpha: 1 - t);
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final r = 14 + 12 * Curves.easeOut.transform(t);
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * r, 2.6 * (1 - t) + 0.8, paint);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.t != t;
}

/// The answer row's frame: it glows gently when every word is in, and says
/// so, without giving anything away.
/// A top-bar action as a small glowing gem: a round, lit button with the icon in it.
class _GlowIcon extends StatelessWidget {
  const _GlowIcon(this.icon, this.color);
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: const Alignment(-0.3, -0.4),
        colors: [Color.lerp(color, Colors.white, 0.55)!, color],
      ),
      border: Border.all(color: Color.lerp(color, Gem.navy, 0.35)!, width: 2),
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 12, spreadRadius: 0.5)],
    ),
    child: Icon(icon, size: 22, color: Gem.navy),
  );
}

class _FinalCard extends StatefulWidget {
  const _FinalCard({required this.ready, required this.active, required this.solved, required this.child});
  final bool ready;
  final bool active;
  final bool solved;
  final Widget child;

  @override
  State<_FinalCard> createState() => _FinalCardState();
}

class _FinalCardState extends State<_FinalCard> with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.ready) WidgetsBinding.instance.addPostFrameCallback((_) => _pulse());
  }

  @override
  void didUpdateWidget(_FinalCard old) {
    super.didUpdateWidget(old);
    if (widget.ready && !old.ready) _pulse();
  }

  /// Three slow breaths, then still.
  Future<void> _pulse() async {
    if (reduceMotion(context)) return;
    for (var i = 0; i < 3 && mounted; i++) {
      await _glow.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // A full-width band like the words', in the answer's yellow. When it is
        // ready its letters breathe a little bigger three times.
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          // No band, lines or shadow: just the letters.
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
          child: AnimatedBuilder(
            animation: _glow,
            // When all four words are in, a golden glow breathes behind the letters.
            builder: (context, child) => DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Gem.gold.withValues(alpha: 0.38 * sin(_glow.value * pi)),
                    blurRadius: 30,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Transform.scale(scale: 1 + 0.04 * sin(_glow.value * pi), child: child),
            ),
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

/// Nothing under the board while playing — Hint is the bulb up top, and a
/// letter is taken back by tapping it. Once the puzzle is done, the way back
/// to the results.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.game, required this.onResults});
  final GameController game;
  final VoidCallback onResults;

  @override
  Widget build(BuildContext context) {
    if (!game.completed) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: FilledButton.icon(
        onPressed: onResults,
        icon: const Icon(Icons.emoji_events_rounded),
        label: const Text("Let's see how you did!"),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.game, required this.feedback, required this.playing});
  final GameController game;
  final GameFeedback feedback;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'More',
      icon: const Icon(Icons.more_horiz_rounded),
      onSelected: (v) async {
        switch (v) {
          case 'sound':
            feedback.toggleMuted();
          case 'answers':
            if (await confirmShowAnswers(context)) unawaited(game.showAnswers());
          case 'share':
            await shareWin(context, game);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'sound',
          child: ListTile(
            leading: Icon(feedback.muted ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            title: Text(feedback.muted ? 'Turn sound on' : 'Turn sound off'),
          ),
        ),
        if (playing && !game.completed && (game.earnsHalf || game.playedBefore))
          const PopupMenuItem(
            value: 'answers',
            child: ListTile(leading: Icon(Icons.visibility_outlined), title: Text('Show answers…')),
          ),
        if (canShareWin(game))
          const PopupMenuItem(
            value: 'share',
            child: ListTile(leading: Icon(Icons.ios_share_rounded), title: Text('Share your win')),
          ),
      ],
    );
  }
}

/// The puzzle's words with what each one means: the learning part of the
/// solved window.
class _WordsCard extends StatelessWidget {
  const _WordsCard({required this.game});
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

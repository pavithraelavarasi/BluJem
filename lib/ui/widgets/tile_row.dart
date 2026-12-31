import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../game/board.dart';
import '../../game/game_controller.dart' show GameSound;
import '../feedback.dart';
import '../../models/answer_shape.dart';
import '../theme.dart';

/// Where each square of a row sits, in groups, wrapped onto more lines when
/// the squares would otherwise be too small to tap.
class TileLayout {
  TileLayout._(this.positions, this.size, this.width, this.height, [double? tileHeight]) : tileHeight = tileHeight ?? size;

  final List<Offset> positions;
  final double size;
  final double width;
  final double height;

  /// How tall each square is: [size] unless the row asks for taller ones.
  final double tileHeight;

  static const double minSize = 34;

  /// [groups] of squares across [maxWidth], at most [maxSize] each. With
  /// [sizeFor], the squares are sized as if the row had that many letters, so
  /// words of different lengths share one square size; each word is centred.
  ///
  /// [breaks] (groups before each line break, as typed in the answer
  /// pattern) say where the row wraps when it does not fit on one line.
  factory TileLayout.of(
    List<int> groups,
    double maxWidth, {
    double maxSize = 56,
    int sizeFor = 0,
    List<int> breaks = const [],
    double heightFactor = 1,
    List<double> pad = const [],
  }) {
    if (breaks.isNotEmpty && maxWidth / _units(groups, pad, 0, true) < maxSize) {
      final split = splitAt(groups, breaks);
      final size = min(maxSize, maxWidth / _lineUnits(split, pad).reduce(max));
      if (size >= minSize) return _place(split, size, maxWidth, heightFactor, pad);
    }
    for (var lines = 1; lines <= max(1, groups.length); lines++) {
      final split = _split(groups, lines);
      final total = groups.fold<int>(0, (a, b) => a + b);
      final widest = max(
        _lineUnits(split, pad).reduce(max),
        lines == 1 && sizeFor > total ? _units([sizeFor], const [], 0, true) : 0.0,
      );
      final size = min(maxSize, maxWidth / widest);
      if (size >= minSize || lines == groups.length) return _place(split, size, maxWidth, heightFactor, pad);
    }
    return _place([groups], min(maxSize, maxWidth / _units(groups, pad, 0, true)), maxWidth, heightFactor, pad);
  }

  /// Squares plus the gaps: a little between squares, more between groups.
  /// [pad] is extra room, in squares, before each square (and after the last):
  /// where a quote sits between two letters of one word, or at the row's end.
  static double _units(List<int> groups, List<double> pad, int start, bool last) {
    final squares = groups.fold<int>(0, (a, b) => a + b);
    var extra = 0.0;
    for (var i = start; i < start + squares; i++) {
      if (i < pad.length) extra += pad[i];
    }
    if (last && start + squares < pad.length) extra += pad[start + squares];
    return squares * 1.08 + (groups.length - 1) * 0.5 + extra;
  }

  static List<double> _lineUnits(List<List<int>> lines, List<double> pad) {
    final out = <double>[];
    var start = 0;
    for (var l = 0; l < lines.length; l++) {
      out.add(_units(lines[l], pad, start, l == lines.length - 1));
      start += lines[l].fold<int>(0, (a, b) => a + b);
    }
    return out;
  }

  static TileLayout _place(List<List<int>> lines, double size, double maxWidth,
      [double heightFactor = 1, List<double> pad = const []]) {
    final out = <Offset>[];
    final tall = size * heightFactor;
    final lineGap = size * 0.3;
    final units = _lineUnits(lines, pad);
    var index = 0;
    for (var l = 0; l < lines.length; l++) {
      final width = units[l] * size - size * 0.08;
      var x = (maxWidth - width) / 2;
      final y = l * (tall + lineGap);
      for (var g = 0; g < lines[l].length; g++) {
        for (var i = 0; i < lines[l][g]; i++) {
          if (index < pad.length) x += pad[index] * size;
          out.add(Offset(x, y));
          x += size * 1.08;
          index++;
        }
        x += size * 0.5;
      }
    }
    return TileLayout._(out, size, maxWidth, lines.length * tall + (lines.length - 1) * lineGap, tall);
  }

  /// [groups] broken into lines after each count of groups in [breaks].
  static List<List<int>> splitAt(List<int> groups, List<int> breaks) {
    final out = <List<int>>[];
    var from = 0;
    for (final b in [...breaks.where((b) => b > 0 && b < groups.length), groups.length]) {
      if (b > from) out.add(groups.sublist(from, b));
      from = max(from, b);
    }
    return out;
  }

  /// [groups] in [lines] runs of whole groups, as even as possible.
  static List<List<int>> _split(List<int> groups, int lines) {
    if (lines <= 1) return [groups];
    final total = groups.fold<int>(0, (a, b) => a + b);
    final out = <List<int>>[];
    var current = <int>[];
    var done = 0;
    for (final g in groups) {
      // Break before this group when stopping here lands nearer the line's
      // share than taking it would.
      final target = total * (out.length + 1) / lines;
      if (current.isNotEmpty && out.length < lines - 1 && (done - target).abs() <= (done + g - target).abs()) {
        out.add(current);
        current = [];
      }
      current.add(g);
      done += g;
    }
    if (current.isNotEmpty) out.add(current);
    return out;
  }

  /// Whether [point] is on a square, or within [slack] of one.
  bool hitsTile(Offset point, {double slack = 0}) {
    for (final p in positions) {
      if (Rect.fromLTWH(p.dx, p.dy, size, tileHeight).inflate(slack).contains(point)) return true;
    }
    return false;
  }

  /// The square nearest [point], on the same line when the row wraps.
  int nearest(Offset point) {
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < positions.length; i++) {
      final c = positions[i] + Offset(size / 2, tileHeight / 2);
      final d = (c.dx - point.dx).abs() + (c.dy - point.dy).abs() * 3;
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
    return best;
  }
}

/// Room (in squares) a quote or other mark of [answer] needs where the squares
/// have no gap of their own: before square i at index i, after the last at the
/// end. Marks between two groups use the gap that is already there.
List<double> markPad(String answer, List<int> groups) {
  final shape = AnswerShape.of(answer);
  final n = groups.fold<int>(0, (a, b) => a + b);
  if (shape.letters != n) return const [];
  final starts = <int>{};
  var at = 0;
  for (final g in groups) {
    starts.add(at);
    at += g;
  }
  final pad = List<double>.filled(n + 1, 0);
  const room = 0.45;
  for (final m in shape.marks) {
    final slot = m.before ? m.index : m.index + 1;
    if (slot > 0 && slot < n && starts.contains(slot)) continue;
    pad[slot] = max(pad[slot], room);
  }
  return pad;
}

/// One row of letter squares — a word or the final answer — played two ways
/// on the same letters:
///
/// * tap-to-form: tap letters in the order of the answer; each joins the
///   front, after those already formed (RAJA → tap A, J, A → AJAR). The
///   letter in the square the next one goes into blinks.
/// * drag: a letter dragged to a square is taken out and put back in there;
///   the letters between slide along — never a swap.
///
/// A drag only belongs to the row when it starts on a square; anywhere else
/// it is left to whatever holds the row, such as the page swipe.
class TileRow extends StatefulWidget {
  const TileRow({
    super.key,
    required this.row,
    required this.color,
    required this.groups,
    required this.formed,
    required this.enabled,
    required this.showCursor,
    required this.onTap,
    required this.onDrag,
    this.answerText,
    this.maxTile = 56,
    this.sizeFor = 0,
    this.heightFactor = 1,
    this.semanticLabel,
    this.onMiss,
    this.shuffleTick = 0,
    this.lineBreaks = const [],
    this.hintTile,
    this.hintTick = 0,
    this.onFixed,
    this.onHeld,
    this.onLongPress,
    this.waveOnShow = false,
    this.swapMode = false,
    this.selected,
  });

  /// The row is played by swapping: a letter dragged onto another trades
  /// places with it, and nothing else moves (the final answer).
  final bool swapMode;

  /// The square picked for a swap by tapping, lifted and glowing until the
  /// second one is tapped.
  final int? selected;

  /// Already solved when shown (the results): its squares pop in a wave as it appears.
  final bool waveOnShow;

  final RowState row;
  final Color color;
  final List<int> groups;

  /// Where the answer pattern wraps: groups before each line break.
  final List<int> lineBreaks;

  /// How many letters at the front the player has formed by tapping.
  final int formed;
  final bool enabled;

  /// Blink the letter in the square the next tapped letter goes into.
  final bool showCursor;

  /// A letter tapped: it joins the formed ones (or, if formed, takes the row back to it).
  final void Function(int index) onTap;

  /// A letter dragged from square [from] to square [to].
  final void Function(int from, int to) onDrag;

  /// The final answer as printed, for its quotes and apostrophes.
  final String? answerText;
  final double maxTile;

  /// Squares this many times taller than wide.
  final double heightFactor;

  /// Size the squares as if the row had this many letters, so a set of rows
  /// of different lengths share one square size.
  final int sizeFor;
  final String? semanticLabel;

  /// A tap on the row but off its squares: it picks the row, moves nothing.
  final VoidCallback? onMiss;

  /// Goes up each time the phone is shaken: the row jiggles and its letters
  /// slide slowly to their new places, so the reshuffle is seen.
  final int shuffleTick;

  /// The tile (pool index) a hint just placed in this row, and a count that
  /// goes up with each hint: the tile lifts, glows blue, glides into its
  /// square and settles.
  final int? hintTile;
  final int hintTick;

  /// A letter a hint fixed was tapped or dragged: it stays, and the player is told why.
  final VoidCallback? onFixed;

  /// A letter the player locked was tapped or dragged: it stays; a long press unlocks it.
  final VoidCallback? onHeld;

  /// A long press on square [from], perhaps slid on to square [to]: lock the
  /// letters from one to the other (one letter when they are the same), or
  /// unlock them.
  final void Function(int from, int to)? onLongPress;

  /// How long a hinted letter glides; the game holds the Hint button as long.
  static const hintMove = Duration(milliseconds: 380);

  @override
  State<TileRow> createState() => _TileRowState();
}

class _TileRowState extends State<TileRow> with TickerProviderStateMixin {
  /// The jiggle after a shake.
  late final AnimationController _jiggle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Letters glide (with a little bounce) rather than snap, just after a shake.
  bool _gliding = false;

  /// The blink of the letter in the next square to fill.
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
    lowerBound: 0.4,
  );

  /// A hinted letter on its way: lifted and glowing until it lands.
  late final AnimationController _hintGlow = AnimationController(vsync: this, duration: TileRow.hintMove);
  int? _hintPool;

  /// Letters (by pool index) the player has just locked or unlocked: their
  /// bolt screws in or out.
  final Set<int> _locking = {}, _unlocking = {};

  /// The wave when the word comes right: each square in turn springs up,
  /// twists a little and settles, in the row's new colour.
  late final AnimationController _wave = AnimationController(vsync: this);
  static const _waveStep = 55, _wavePop = 420;

  void _startWave() {
    if (WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations) return;
    _wave.duration = Duration(milliseconds: _wavePop + _waveStep * max(0, widget.row.length - 1));
    _wave.forward(from: 0);
  }

  /// How far square [i] is through its pop, 0 to 1.
  double _waveAt(int i) {
    final total = _wave.duration?.inMilliseconds ?? 1;
    return ((_wave.value * total - i * _waveStep) / _wavePop).clamp(0.0, 1.0);
  }

  @override
  void initState() {
    super.initState();
    _syncBlink();
    if (widget.waveOnShow && widget.row.solved) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Future.delayed(const Duration(milliseconds: 250), () => mounted ? _startWave() : null);
      });
    }
  }

  @override
  void didUpdateWidget(TileRow old) {
    super.didUpdateWidget(old);
    if (widget.shuffleTick != old.shuffleTick && _playable) {
      final still = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
      if (!still) {
        _gliding = true;
        _jiggle.forward(from: 0).whenComplete(() {
          if (mounted) setState(() => _gliding = false);
        });
      }
    }
    if (widget.row.solved && !old.row.solved) _startWave();
    final was = {for (final q in old.row.held) old.row.order[q]};
    final now = {for (final q in widget.row.held) widget.row.order[q]};
    final added = now.difference(was), removed = was.difference(now);
    if (added.isNotEmpty || removed.isNotEmpty) {
      _locking
        ..removeAll(removed)
        ..addAll(added);
      _unlocking
        ..removeAll(added)
        ..addAll(removed);
      Future.delayed(const Duration(milliseconds: 1300), () {
        if (!mounted) return;
        setState(() {
          _locking.clear();
          _unlocking.clear();
        });
      });
    }
    if (widget.hintTick != old.hintTick && widget.hintTile != null) {
      _hintPool = widget.hintTile;
      _hintGlow.forward(from: 0).whenComplete(() {
        if (mounted) setState(() => _hintPool = null);
      });
    }
    _syncBlink();
  }

  @override
  void dispose() {
    _wave.dispose();
    _hintGlow.dispose();
    _blink.dispose();
    _jiggle.dispose();
    super.dispose();
  }

  bool get _blinking => widget.showCursor && _playable && widget.formed < widget.row.length;

  void _syncBlink() {
    final still = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (_blinking && !still) {
      if (!_blink.isAnimating) _blink.repeat(reverse: true);
    } else {
      _blink.stop();
      _blink.value = 1;
    }
  }

  int? _dragFrom;
  int? _dragTo;
  Offset? _finger;
  int? _pressed;

  /// A long press in progress: where it began, and the letter the finger is on now.
  int? _lockFrom, _lockTo;

  bool _inLockRange(int square) {
    final a = _lockFrom!, b = _lockTo!;
    return square >= (a < b ? a : b) && square <= (a < b ? b : a);
  }
  TileLayout? _layout;

  bool get _playable => widget.enabled && !widget.row.solved;

  /// Only drags that start on a square move a letter.
  bool _startsOnTile(Offset local) {
    final layout = _layout;
    return _playable && layout != null && layout.hitsTile(local, slack: layout.size * 0.15);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = TileLayout.of(
          widget.groups,
          constraints.maxWidth,
          maxSize: widget.maxTile,
          sizeFor: widget.sizeFor,
          breaks: widget.lineBreaks,
          heightFactor: widget.heightFactor,
          pad: widget.answerText == null ? const [] : markPad(widget.answerText!, widget.groups),
        );
        if (layout.positions.length != widget.row.length) return const SizedBox.shrink();
        _layout = layout;
        final multiLine = layout.positions.any((o) => o.dy > 0);
        final order = _previewOrder();
        final letters = widget.row.letters;

        final tiles = <Widget>[];
        for (var square = 0; square < order.length; square++) {
          final poolIndex = order[square];
          final dragging = _dragFrom != null && poolIndex == widget.row.order[_dragFrom!];
          var pos = layout.positions[square];
          if (dragging && _finger != null) {
            // A wrapped row lets the letter travel between lines with the finger.
            // Lifted well above the finger so the letter is never under it.
            final dy = multiLine ? _finger!.dy - layout.tileHeight * 1.5 : pos.dy - layout.tileHeight * 1.0;
            pos = Offset(_finger!.dx - layout.size / 2, dy);
          }
          final letter = widget.row.pool[poolIndex];
          final hinting = _hintPool != null;
          final hinted = poolIndex == _hintPool;
          tiles.add(
            AnimatedPositioned(
              key: ValueKey(poolIndex),
              // A hint's letter and the ones it pushes along move together, slower
              // than a tap's, so the help is seen.
              duration: dragging
                  ? Duration.zero
                  : (hinting ? TileRow.hintMove : Duration(milliseconds: _gliding ? 650 : 180)),
              curve: _gliding || hinted ? Curves.easeOutBack : Curves.easeOutCubic,
              left: pos.dx,
              top: pos.dy,
              width: layout.size,
              height: layout.tileHeight,
              child: _WavePop(
                wave: _wave,
                at: () => _waveAt(square),
                child: _Tile(
                  letter: letter,
                  size: layout.size,
                  color: widget.color,
                  circled: square < widget.row.circles.length && widget.row.circles[square],
                  blink: _blinking && _dragFrom == null && square == widget.formed ? _blink : null,
                  solved: widget.row.solved,
                  lifted: dragging || hinted || widget.selected == square,
                  glow: hinted || widget.selected == square,
                  fixed: widget.row.fixed.contains(square) && !widget.row.held.contains(square) && !widget.row.solved,
                  held: widget.row.held.contains(square) && !widget.row.solved,
                  boltIn: _locking.contains(poolIndex),
                  boltOut: _unlocking.contains(poolIndex) && !widget.row.solved,
                  screwIn: hinted,
                  pressed:
                      (_pressed == square || (_lockFrom != null && _inLockRange(square))) && _dragFrom == null,
                ),
              ),
            ),
          );
        }

        final children = <Widget>[...tiles];
        if (widget.answerText != null) children.addAll(_marks(layout, p));

        void onStart(Offset local) {
          final i = layout.nearest(local);
          if (letters[i] == ' ') return;
          // A letter a hint put right stays where it is.
          if (widget.row.fixed.contains(i)) {
            (widget.row.held.contains(i) ? widget.onHeld ?? widget.onFixed : widget.onFixed)?.call();
            return;
          }
          setState(() {
            _dragFrom = i;
            _dragTo = i;
            _finger = local;
            _pressed = null;
          });
        }

        void onUpdate(Offset local) {
          if (_dragFrom == null) return;
          final to = layout.nearest(multiLine ? local : Offset(local.dx, layout.positions[_dragFrom!].dy));
          if (to != _dragTo) HapticFeedback.selectionClick();
          setState(() {
            _dragTo = to;
            _finger = local;
          });
        }

        // A letter drag must claim the finger before the page swipe or scroll
        // does, which wait for the device's full touch slop (about 8 on
        // Android). A pan waits for twice its touch slop, so a quarter of the
        // device's makes it start at half the distance. Left at Flutter's
        // default (18, so 36 for a pan) it lost and the letter did not move.
        final device = MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;
        final eager = DeviceGestureSettings(touchSlop: device / 4);

        // Any direction, so a slanted swipe on a letter is still a letter
        // drag, never the page's scroll.
        final drag = <Type, GestureRecognizerFactory>{
          _TilePan: GestureRecognizerFactoryWithHandlers<_TilePan>(
            // From where the finger went down, not where the drag was recognised.
            () => _TilePan(debugOwner: this)..dragStartBehavior = DragStartBehavior.down,
            (r) => r
              ..gestureSettings = eager
              ..startsOnTile = _startsOnTile
              ..onStart = ((d) => onStart(d.localPosition))
              ..onUpdate = ((d) => onUpdate(d.localPosition))
              ..onEnd = ((_) => _endDrag(commit: true))
              ..onCancel = (() => _endDrag(commit: false)),
          ),
        };

        // Below the squares: their depth.
        final depthRoom = layout.size * 0.16;
        return Semantics(
          label: widget.semanticLabel,
          value: [
            for (var i = 0; i < letters.length; i++)
              letters[i] == ' '
                  ? 'blank'
                  : '${letters[i]}${widget.row.held.contains(i) ? ', locked' : widget.row.fixed.contains(i) ? ', fixed by a hint' : (i < widget.formed ? ', formed' : (i == widget.formed && _blinking ? ', next' : ''))}',
          ].join(', '),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _playable
                ? (d) {
                    final i = layout.nearest(d.localPosition);
                    if (letters[i] != ' ' && layout.hitsTile(d.localPosition, slack: layout.size * 0.15)) {
                      setState(() => _pressed = i);
                    }
                  }
                : null,
            onTapCancel: () => setState(() => _pressed = null),
            // Held down on a letter: lock it where it is (or unlock it). Slide on
            // over its neighbours before letting go to lock them all together.
            onLongPressStart: _playable && widget.onLongPress != null
                ? (d) {
                    final i = layout.nearest(d.localPosition);
                    if (letters[i] == ' ' || !layout.hitsTile(d.localPosition, slack: layout.size * 0.15)) return;
                    HapticFeedback.mediumImpact();
                    setState(() {
                      _pressed = null;
                      _lockFrom = _lockTo = i;
                    });
                  }
                : null,
            onLongPressMoveUpdate: _playable && widget.onLongPress != null
                ? (d) {
                    if (_lockFrom == null) return;
                    final i = layout.nearest(d.localPosition);
                    if (i != _lockTo && letters[i] != ' ') {
                      HapticFeedback.selectionClick();
                      setState(() => _lockTo = i);
                    }
                  }
                : null,
            onLongPressEnd: _playable && widget.onLongPress != null
                ? (d) {
                    final from = _lockFrom, to = _lockTo;
                    setState(() => _lockFrom = _lockTo = null);
                    if (from != null && to != null) widget.onLongPress!(from, to);
                  }
                : null,
            onLongPressCancel: () => setState(() => _lockFrom = _lockTo = null),
            onTapUp: _playable
                ? (d) {
                    setState(() => _pressed = null);
                    final i = layout.nearest(d.localPosition);
                    if (letters[i] == ' ' || !layout.hitsTile(d.localPosition, slack: layout.size * 0.15)) {
                      widget.onMiss?.call();
                      return;
                    }
                    if (widget.row.fixed.contains(i)) {
                      widget.onMiss?.call();
                      (widget.row.held.contains(i) ? widget.onHeld ?? widget.onFixed : widget.onFixed)?.call();
                      return;
                    }
                    HapticFeedback.lightImpact();
                    widget.onTap(i);
                  }
                : null,
            child: RawGestureDetector(
              gestures: drag,
              behavior: HitTestBehavior.translucent,
              child: SizedBox(
                width: layout.width,
                height: layout.height + depthRoom,
                child: AnimatedBuilder(
                  animation: _jiggle,
                  // A few quick side-to-side shakes that settle, like a shaken tray.
                  builder: (_, child) {
                    final t = _jiggle.value;
                    final dx = t == 0 || t == 1 ? 0.0 : sin(t * pi * 8) * (1 - t) * layout.size * 0.24;
                    return Transform.translate(offset: Offset(dx, 0), child: child);
                  },
                  child: Stack(clipBehavior: Clip.none, children: children),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The order shown while dragging: the letter already where it would land.
  List<int> _previewOrder() {
    final from = _dragFrom, to = _dragTo;
    if (from == null || to == null) return widget.row.order;
    if (widget.swapMode) {
      final r = widget.row;
      if (r.fixed.contains(from) || r.fixed.contains(to) || r.letters[to] == ' ') return r.order;
      return [...r.order]
        ..[from] = r.order[to]
        ..[to] = r.order[from];
    }
    return widget.row.movedAround(from, to);
  }

  void _endDrag({required bool commit}) {
    final from = _dragFrom, to = _dragTo;
    setState(() => _dragFrom = _dragTo = _finger = _pressed = null);
    if (commit && from != null && to != null && from != to) widget.onDrag(from, to);
  }

  List<Widget> _marks(TileLayout layout, Palette p) {
    final shape = AnswerShape.of(widget.answerText!);
    if (shape.letters != layout.positions.length) return const [];
    final w = layout.size * 0.4;
    return [
      for (final m in shape.marks)
        Positioned(
          left: m.before ? layout.positions[m.index].dx - w - 1 : layout.positions[m.index].dx + layout.size + 1,
          top: layout.positions[m.index].dy - layout.size * 0.12,
          width: w,
          child: IgnorePointer(
            child: Text(
              m.text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: layout.size * 0.8, fontWeight: FontWeight.w900, color: p.ink, height: 1),
            ),
          ),
        ),
    ];
  }
}

/// A drag in any direction that only claims pointers landing on a square.
class _TilePan extends PanGestureRecognizer {
  _TilePan({super.debugOwner});
  bool Function(Offset local) startsOnTile = _always;

  @override
  bool isPointerAllowed(PointerEvent event) => startsOnTile(event.localPosition) && super.isPointerAllowed(event);
}

bool _always(Offset _) => true;

/// One square's part of the solved wave: up past full size with a twist and
/// a flash of light, then back.
class _WavePop extends StatelessWidget {
  const _WavePop({required this.wave, required this.at, required this.child});
  final Animation<double> wave;
  final double Function() at;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: wave,
    builder: (_, child) {
      final t = at();
      if (t == 0 || t == 1) return child!;
      final lift = sin(pi * Curves.easeOut.transform(t));
      return Transform.translate(
        offset: Offset(0, -6 * lift),
        child: Transform.rotate(
          angle: sin(2 * pi * t) * 0.14 * (1 - t),
          child: Transform.scale(
            scale: 1 + 0.26 * lift,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                child!,
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.55 * (1 - t)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
    child: child,
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.letter,
    required this.size,
    required this.color,
    required this.circled,
    this.blink,
    required this.solved,
    required this.lifted,
    required this.pressed,
    this.glow = false,
    this.fixed = false,
    this.screwIn = false,
    this.held = false,
    this.boltIn = false,
    this.boltOut = false,
  });

  final String letter;

  /// A hint's letter on its way: a soft BluJem-blue glow, only while it moves.
  final bool glow;

  /// Put right by a hint: four screws hold it, and it will not move.
  final bool fixed;

  /// The hint is landing now: screws fly in and lock it.
  final bool screwIn;

  /// Locked by the player's long press: a brass bolt holds it, in a gold edge.
  final bool held;

  /// The bolt is being screwed in now, or out (unlocked).
  final bool boltIn, boltOut;
  final double size;
  final Color color;
  final bool circled;

  /// Fades the letter in and out: the next square to fill.
  final Animation<double>? blink;
  final bool solved;
  final bool lifted;
  final bool pressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final empty = letter == ' ';
    // Plain until the whole word is right, then filled with the row's colour:
    // colour means solved, never just "moved".
    final face = empty ? p.sunken : (solved ? color : p.tile);
    // The next square to fill is marked in BluJem blue: its edge, and its
    // letter pulsing between blue and soft blue.
    final next = blink != null && !empty;
    final edge = empty
        ? p.sunken
        : next
        ? p.cursor
        : held
        ? const Color(0xFFD9A21B)
        : Color.lerp(solved ? color : p.tileEdge, p.tileInk, solved ? 0.35 : 0.15)!;
    final radius = BorderRadius.circular(size * 0.22);
    // Pressed sinks into its edge; lifted rises off the board.
    final depth = lifted ? 6.0 : (pressed ? 1.0 : 3.0);

    return AnimatedScale(
      scale: lifted ? 1.12 : (pressed ? 0.92 : 1),
      duration: Duration(milliseconds: pressed ? 60 : 140),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          // A game piece: lighter on top, deeper toward its bottom edge.
          color: empty ? face : null,
          gradient: empty
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(face, Colors.white, 0.32)!, face, Color.lerp(face, edge, 0.22)!],
                  stops: const [0, 0.45, 1],
                ),
          borderRadius: radius,
          border: Border.all(color: empty ? p.rule : edge, width: empty ? 1.5 : 2),
          boxShadow: empty
              ? null
              : [
                  BoxShadow(color: edge, offset: Offset(0, depth)),
                  if (lifted)
                    BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 8)),
                  if (glow) BoxShadow(color: p.cursor.withValues(alpha: 0.55), blurRadius: 16, spreadRadius: 2),
                ],
        ),
        // The letter sits in the upper, square part of a taller box; the rest
        // below it is room to hold the box by.
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            // The light catching the top edge.
            if (!empty)
              Positioned(
                left: size * 0.14,
                right: size * 0.14,
                top: size * 0.05,
                height: size * 0.13,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(size * 0.1),
                    color: Colors.white.withValues(alpha: solved ? 0.4 : 0.55),
                  ),
                ),
              ),
            // A circled letter, as printed: a dark circle inside the square.
            if (circled)
              Padding(
                padding: EdgeInsets.only(top: size * 0.1),
                child: Container(
                  width: size * 0.8,
                  height: size * 0.8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: p.tileInk.withValues(alpha: 0.75), width: 1.8),
                  ),
                ),
              ),
            if (fixed)
              Positioned.fill(
                child: _Screws(key: const ValueKey('screws'), size: size, animate: screwIn),
              ),
            if (held || boltOut)
              Positioned.fill(
                child: _Bolt(key: const ValueKey('bolt'), size: size, animate: boltIn, out: boltOut && !held),
              ),
            if (!empty)
              Padding(
                padding: EdgeInsets.only(top: size * 0.23),
                child: FadeTransition(
                  opacity: blink ?? kAlwaysCompleteAnimation,
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontSize: size * 0.54,
                      fontWeight: FontWeight.w800,
                      color: next ? p.cursor : p.tileInk,
                      height: 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A hinted letter locked in place: four screws in its corners.
/// When the hint lands the screws fly in from anywhere on the screen, curving
/// and spinning, each with a whoosh, and bite home with a clunk; then the
/// box locks with a golden glint and a chime.
class _Screws extends StatefulWidget {
  const _Screws({super.key, required this.size, required this.animate});
  final double size;
  final bool animate;

  @override
  State<_Screws> createState() => _ScrewsState();
}

class _ScrewsState extends State<_Screws> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  // Where each screw comes from: any direction, a different one each time.
  late final List<double> _from = () {
    final r = Random();
    final base = r.nextDouble() * 2 * pi;
    return [for (var i = 0; i < 4; i++) base + i * pi / 2 + (r.nextDouble() - 0.5) * 1.3];
  }();
  final _bend = [1.0, -1.0, 1.0, -1.0];
  GameFeedback? _fx;
  int _launched = 0, _landed = 0;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    final still = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (widget.animate && !still) {
      try {
        _fx = context.read<GameFeedback>();
      } catch (_) {}
      _c.addListener(_sounds);
      _c.forward();
    } else {
      _c.value = 1;
    }
  }

  void _sounds() {
    final fx = _fx;
    if (fx == null) return;
    final t = _c.value;
    for (; _launched < 4 && t >= _ScrewPainter.launch(_launched); _launched++) {
      fx.play(GameSound.whoosh);
    }
    for (; _landed < 4 && t >= _ScrewPainter.landing(_landed); _landed++) {
      fx.play(GameSound.clunk);
    }
    if (!_locked && t >= _ScrewPainter.lockAt) {
      _locked = true;
      fx.play(GameSound.locked);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      // Paints past the square: the screws start far away.
      builder: (_, _) => CustomPaint(painter: _ScrewPainter(_c.value, widget.size, _from, _bend)),
    ),
  );
}

class _ScrewPainter extends CustomPainter {
  _ScrewPainter(this.t, this.s, this.from, this.bend);
  final double t;
  final double s;
  final List<double> from;
  final List<double> bend;

  static const _gap = 0.1;
  static const _flight = 0.24;
  static const lockAt = 0.6;

  static double launch(int i) => 0.02 + i * _gap;
  static double landing(int i) => launch(i) + _flight;

  Offset _bezier(Offset a, Offset c, Offset b, double k) {
    final u = 1 - k;
    return a * (u * u) + c * (2 * u * k) + b * (k * k);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final inset = s * 0.2;
    final spots = [
      Offset(inset, inset),
      Offset(size.width - inset, inset),
      Offset(size.width - inset, size.height - inset),
      Offset(inset, size.height - inset),
    ];
    final r = s * 0.13;
    for (var i = 0; i < 4; i++) {
      final begin = launch(i);
      if (t < begin) continue;
      final k = ((t - begin) / _flight).clamp(0.0, 1.0);
      final land = spots[i];
      if (k < 1) {
        // From far away along a curve, faster and faster, spinning, and
        // growing smaller as it drops onto the letter from the front.
        final dir = Offset(cos(from[i]), sin(from[i]));
        final start = land + dir * (s * 11);
        final mid = (start + land) / 2 + Offset(-dir.dy, dir.dx) * (s * 4.5 * bend[i]);
        final f = Curves.easeInCubic.transform(k);
        final pos = _bezier(start, mid, land, f);
        final back = _bezier(start, mid, land, max(0, f - 0.12));
        canvas.drawLine(
          back,
          pos,
          Paint()
            ..shader = LinearGradient(colors: [const Color(0x00FFFFFF), const Color(0x99FFFFFF)]).createShader(Rect.fromPoints(back, pos))
            ..strokeWidth = r * 1.1
            ..strokeCap = StrokeCap.round,
        );
        _screw(canvas, pos, r * (2.6 - 1.6 * f), (1 - f) * 8 * pi, lift: (1 - f) * s * 0.4);
      } else {
        final since = ((t - landing(i)) / 0.13).clamp(0.0, 1.0);
        if (since < 1) _impact(canvas, land, r, since);
        _screw(canvas, land, r * (1 + sin(since * pi) * 0.2), since * pi / 2);
      }
    }

    // A golden glint sweeps over the whole box as it locks.
    final g = ((t - lockAt) / 0.2).clamp(0.0, 1.0);
    if (t >= lockAt && g < 1) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.22)));
      final x = -s * 0.6 + (size.width + s * 1.2) * g;
      final band = Path()
        ..moveTo(x, 0)
        ..lineTo(x + s * 0.4, 0)
        ..lineTo(x + s * 0.4 - size.height * 0.5, size.height)
        ..lineTo(x - size.height * 0.5, size.height)
        ..close();
      canvas.drawPath(band, Paint()..color = const Color(0xFFFFE08A).withValues(alpha: 0.55 * sin(g * pi)));
      canvas.restore();
    }
  }

  void _impact(Canvas canvas, Offset at, double r, double since) {
    canvas.drawCircle(
      at,
      r * (1.2 + since * 2.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - since) + 0.5
        ..color = const Color(0xFFFFE08A).withValues(alpha: 0.9 * (1 - since)),
    );
    for (var a = 0; a < 8; a++) {
      final ang = a * pi / 4 + 0.3;
      final u = Offset(cos(ang), sin(ang));
      canvas.drawLine(
        at + u * (r * 1.3),
        at + u * (r * (1.7 + since * 2.4)),
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF1C2).withValues(alpha: 1 - since),
      );
    }
  }

  void _screw(Canvas canvas, Offset c, double r, double angle, {double lift = 0}) {
    canvas.drawCircle(c + Offset(r * 0.12, r * 0.2 + lift), r, Paint()..color = const Color(0x44000000));
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFC9D0D8));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, r * 0.2)
        ..color = const Color(0xFF59626E),
    );
    canvas.drawCircle(c, r * 0.78, Paint()..color = const Color(0xFFAEB6C0));
    final slot = Paint()
      ..color = const Color(0xFF3F4650)
      ..strokeWidth = max(2, r * 0.26)
      ..strokeCap = StrokeCap.round;
    for (var q = 0; q < 2; q++) {
      final a = angle + q * pi / 2;
      final d = Offset(cos(a), sin(a)) * (r * 0.6);
      canvas.drawLine(c - d, c + d, slot);
    }
    canvas.drawCircle(c - Offset(r * 0.38, r * 0.38), r * 0.16, Paint()..color = const Color(0xCCFFFFFF));
  }

  @override
  bool shouldRepaint(_ScrewPainter old) => old.t != t || old.s != s;
}

/// A letter locked by the player's long press: one brass bolt in the room
/// under the letter. Locking drops it in from above, spinning, and screws it
/// down with a clunk and a golden pulse around the box; unlocking unscrews it
/// and lifts it away.
class _Bolt extends StatefulWidget {
  const _Bolt({super.key, required this.size, required this.animate, required this.out});
  final double size;
  final bool animate;
  final bool out;

  @override
  State<_Bolt> createState() => _BoltState();
}

class _BoltState extends State<_Bolt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.out ? 650 : 950),
  );
  GameFeedback? _fx;
  bool _hit = false, _done = false;

  @override
  void initState() {
    super.initState();
    final still = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if ((widget.animate || widget.out) && !still) {
      try {
        _fx = context.read<GameFeedback>();
      } catch (_) {}
      _fx?.play(widget.out ? GameSound.whoosh : GameSound.whoosh);
      _c.addListener(_sounds);
      _c.forward();
    } else {
      _c.value = 1;
    }
  }

  void _sounds() {
    final t = _c.value;
    if (!widget.out && !_hit && t >= _BoltPainter.hitAt) {
      _hit = true;
      _fx?.play(GameSound.clunk);
    }
    if (!widget.out && !_done && t >= _BoltPainter.tightAt) {
      _done = true;
      _fx?.play(GameSound.locked);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(painter: _BoltPainter(_c.value, widget.size, widget.out)),
    ),
  );
}

class _BoltPainter extends CustomPainter {
  _BoltPainter(this.t, this.s, this.out);
  final double t;
  final double s;
  final bool out;

  /// When the bolt first touches down, and when it is screwed fully tight.
  static const hitAt = 0.42, tightAt = 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    // The room under the letter, where the bolt sits.
    final room = max(0.0, size.height - s);
    final r = min(s * 0.19, max(5.0, room * 0.46));
    final home = Offset(size.width / 2, s + room / 2);
    if (out) {
      // Unscrew, lift and fade.
      final k = Curves.easeIn.transform(t);
      final at = home - Offset(0, k * s * 0.9);
      _bolt(canvas, at, r * (1 + 0.8 * k), k * 6 * pi, opacity: 1 - k, lift: k * s * 0.2);
      return;
    }
    if (t < hitAt) {
      // Down from above, spinning and shrinking onto the box.
      final f = Curves.easeIn.transform(t / hitAt);
      final at = home - Offset(0, (1 - f) * s * 1.7);
      _bolt(canvas, at, r * (2.4 - 1.4 * f), f * 4 * pi, lift: (1 - f) * s * 0.5);
      return;
    }
    // Landed: a ring, then turned tight.
    final since = ((t - hitAt) / 0.14).clamp(0.0, 1.0);
    if (since < 1) {
      canvas.drawCircle(
        home,
        r * (1.2 + since * 2.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - since) + 0.5
          ..color = const Color(0xFFFFE08A).withValues(alpha: 0.9 * (1 - since)),
      );
    }
    final turn = ((t - hitAt) / (tightAt - hitAt)).clamp(0.0, 1.0);
    _bolt(canvas, home, r, Curves.easeOut.transform(turn) * 2.5 * pi + 0.3);
    // A golden pulse runs around the box as it locks.
    final g = ((t - tightAt) / 0.2).clamp(0.0, 1.0);
    if (t >= tightAt && g < 1) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.22)).inflate(g * s * 0.12),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - g) + 1
          ..color = const Color(0xFFFFD45A).withValues(alpha: 0.85 * (1 - g)),
      );
    }
  }

  /// A brass hex-head bolt with a cross slot.
  void _bolt(Canvas canvas, Offset c, double r, double angle, {double opacity = 1, double lift = 0}) {
    Path hex(double rad) => Path()
      ..addPolygon([for (var i = 0; i < 6; i++) c + Offset(cos(angle + i * pi / 3), sin(angle + i * pi / 3)) * rad], true);
    canvas.drawPath(
      hex(r).shift(Offset(r * 0.12, r * 0.25 + lift)),
      Paint()..color = Colors.black.withValues(alpha: 0.28 * opacity),
    );
    canvas.drawPath(hex(r), Paint()..color = const Color(0xFFE3B341).withValues(alpha: opacity));
    canvas.drawPath(
      hex(r),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, r * 0.18)
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF8A6414).withValues(alpha: opacity),
    );
    canvas.drawCircle(c, r * 0.62, Paint()..color = const Color(0xFFF1CB6A).withValues(alpha: opacity));
    final slot = Paint()
      ..color = const Color(0xFF6B4B0C).withValues(alpha: opacity)
      ..strokeWidth = max(1.6, r * 0.2)
      ..strokeCap = StrokeCap.round;
    for (var q = 0; q < 2; q++) {
      final a = angle + q * pi / 2;
      final d = Offset(cos(a), sin(a)) * (r * 0.42);
      canvas.drawLine(c - d, c + d, slot);
    }
    canvas.drawCircle(c - Offset(r * 0.4, r * 0.4), r * 0.14, Paint()..color = Colors.white.withValues(alpha: 0.75 * opacity));
  }

  @override
  bool shouldRepaint(_BoltPainter old) => old.t != t || old.s != s || old.out != out;
}

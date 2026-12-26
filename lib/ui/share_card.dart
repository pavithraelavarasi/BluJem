import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';

import '../core/dates.dart';
import '../core/slots.dart';
import '../data/api_client.dart';
import '../data/auth_repository.dart';
import '../data/puzzle_library.dart';
import '../game/caption.dart';
import '../game/game_controller.dart';
import '../models/box_rect.dart';
import '../models/records.dart';
import 'theme.dart';
import 'widgets/sheet_views.dart';

/// The page with the latest Android download (blujem_daily's site pages), so
/// the link never goes stale the way a signed APK link does.
const appDownloadPage =
    '$functionsBaseUrl/server/blujem_daily/execute/download';

/// Where the QR code sends friends: a short link to [appDownloadPage]
/// (TinyURL alias "blujem"; repoint it there if the page ever moves).
const appDownloadUrl = 'https://tinyurl.com/blujem';

/// The same link as written in a message: chat apps make it tappable
/// without the https://.
const appDownloadLink = 'tinyurl.com/blujem';

/// The public TestFlight invite: iPhone players install BluJem from here.
const iosTestFlightLink = 'testflight.apple.com/join/RsetbfTj';

/// Both ways to get BluJem, on their own lines, since a friend may be on
/// either phone.
const shareLinks = 'Android: $appDownloadLink\niPhone: $iosTestFlightLink';

/// What a "Share your win" card shows.
class WinCard {
  const WinCard({
    required this.logo,
    required this.sheet,
    required this.cartoon,
    this.captionTop,
    this.seconds,
    this.date = '',
    this.slot = Slot.morning,
    this.player = '',
  });

  final ui.Image logo;
  final ui.Image sheet;
  final BoxRect cartoon;

  /// Where the cartoon's caption begins, as a fraction of its height: the
  /// card shows the picture above it, since the caption gives the riddle away.
  final double? captionTop;

  /// The solve time, or null when the clock ran out.
  final int? seconds;

  /// The puzzle's day, "2026-11-28", for the calendar badge.
  final String date;

  /// Morning, afternoon or night, for the sun or moon in the header.
  final Slot slot;

  /// The player's public name, under the time; empty to leave it off.
  final String player;

  /// The big line: "Solved in 1:42".
  String get timeLine =>
      seconds == null ? 'Solved!' : 'Solved in ${shortClock(seconds!)}';
}

/// Whether there is a win to share: this run just solved, not given up, or
/// before a replay is started, the solve kept from earlier.
bool canShareWin(GameController game) => game.completed
    ? !game.board.finalRow.revealed && !game.answersShown
    : !game.started && game.pastWin != null;

/// Draws the card for [game]'s win and opens the share sheet with it.
Future<void> shareWin(BuildContext context, GameController game) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final puzzle = game.puzzle;
  final past = game.completed ? null : game.pastWin;
  final seconds = past != null
      ? (past.timed ? past.seconds : null)
      : (game.timedOut ? null : game.elapsedAtCompletion);
  final library = context.read<PuzzleLibrary>();
  final player = sharedName(context.read<AuthRepository>().account);
  try {
    final logo = await _asset('assets/images/blujem_logo.png');
    // The wordless cartoon when the admin gave one: the whole picture, no
    // words to give the pun away. Otherwise the cartoon above its caption.
    final wordless = await _decodeFile(await library.wordlessImage(puzzle));
    final ui.Image picture;
    final BoxRect region;
    double? caption;
    if (wordless != null) {
      picture = wordless;
      region = const BoxRect(0, 0, 1, 1);
    } else {
      final sheet = await loadSheet(puzzle);
      picture = sheet.image;
      region = sheet.cartoon;
      final pixels = await sheet.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (pixels != null) {
        caption = captionTop(
          pixels.buffer.asUint8List(),
          sheet.image.width,
          sheet.image.height,
          sheet.cartoon,
        );
      }
    }
    final card = WinCard(
      logo: logo,
      sheet: picture,
      cartoon: region,
      captionTop: caption,
      seconds: seconds,
      date: puzzle.publishDate,
      slot: puzzle.slotKind,
      player: player,
    );
    final png = await renderWinCard(card);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/blujem-win-${puzzle.id}.png');
    await file.writeAsBytes(png, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: '${winMessage(quip: puzzle.quip)}\n\n$shareLinks',
        subject: 'I collected a BluJem',
        sharePositionOrigin: origin,
      ),
    );
  } catch (e) {
    debugPrint('Share failed: $e');
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Could not make the picture to share. Try again.'),
      ),
    );
  }
}

/// The name a shared picture shows: the leaderboard handle, else the name,
/// never the email address.
String sharedName(Account? account) {
  if (account == null) return '';
  for (final n in [account.username, account.name]) {
    final t = n.trim();
    if (t.isNotEmpty && !t.contains('@')) return t;
  }
  return '';
}

/// The message sent with the card: "I collected a BluJem!" plus the puzzle's quip.
/// The time is already on the picture, so it is not repeated; with no quip
/// there is a friendly invitation instead. No "today", since a friend may be
/// in another time zone or read it later.
String winMessage({String quip = ''}) => quip.trim().isEmpty
    ? 'I collected a BluJem! Can you solve it too?'
    : 'I collected a BluJem! ${quip.trim()}';

/// Draws the card that invites friends to BluJem itself — no puzzle on it —
/// and opens the share sheet with it. [stats] adds this player's streak and
/// count when there is something to brag about.
Future<void> shareApp(BuildContext context, {PlayerStats? stats}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final logo = await _asset('assets/images/blujem_logo.png');
    final png = await renderAppCard(AppCard(logo: logo, brag: appBrag(stats)));
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/blujem-invite.png');
    await file.writeAsBytes(png, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text:
            'Play BluJem with me — a new BluJem every morning, afternoon and night!\n\n$shareLinks',
        subject: 'Play BluJem with me',
        sharePositionOrigin: origin,
      ),
    );
  } catch (e) {
    debugPrint('Share failed: $e');
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Could not make the picture to share. Try again.'),
      ),
    );
  }
}

/// What the app card shows: the logo and, when there is one, a line about
/// this player.
class AppCard {
  const AppCard({required this.logo, this.brag});
  final ui.Image logo;
  final String? brag;
}

/// "I'm on a 5-day streak · 12 puzzles solved", or null before the first solve.
String? appBrag(PlayerStats? stats) {
  if (stats == null || stats.puzzlesCompleted == 0) return null;
  final solved = stats.puzzlesCompleted == 1
      ? '1 puzzle solved'
      : '${stats.puzzlesCompleted} puzzles solved';
  return stats.currentStreak > 1
      ? "I'm on a ${stats.currentStreak}-day streak · $solved"
      : 'I have $solved';
}

/// [file] decoded, or null when there is none or it is not a picture.
Future<ui.Image?> _decodeFile(File? file) async {
  if (file == null) return null;
  try {
    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    return (await codec.getNextFrame()).image;
  } catch (e) {
    debugPrint('Wordless cartoon unreadable: $e');
    return null;
  }
}

Future<ui.Image> _asset(String path) async {
  final data = await rootBundle.load(path);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}

// ------------------------------------------------------------------ drawing

const _width = 1080.0;
const _margin = 64.0;
const _paper = Color(0xFFFAF7F0);
const _card = Color(0xFFFFFDF8);
const _ink = Color(0xFF1C1B19);
const _inkSoft = Color(0xFF55524B);
const _rule = Color(0xFFD9D2C3);
const _tile = Color(0xFFE8C547);
const _blue = Color(0xFF1E6FE0);

/// [card] as a PNG, 1080 pixels wide and at most 1350 tall (4:5): a header
/// row with BluJem, the day, the slot and the solve time, the cartoon without
/// its caption filling the middle, and the QR code to get the app. The links
/// and the quip go in the message instead.
Future<Uint8List> renderWinCard(WinCard card) async {
  final recorder = ui.PictureRecorder();
  final height = paintWinCard(Canvas(recorder), card);
  final image = await recorder.endRecording().toImage(
    _width.round(),
    height.round(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// The tallest a win card gets: 4:5.
const winCardMaxHeight = 1350.0;

const _winMargin = 40.0;

/// Paints [card] from the top of [canvas]; returns the height used.
///
/// WhatsApp trims a little off the top and bottom of a shared picture, so the
/// header and the QR strip sit well inside generous margins: what gets cut is
/// only paper, and the card still looks whole afterwards.
double paintWinCard(Canvas canvas, WinCard card) {
  // Everything is laid out first, so the background can be drawn to fit.
  const headerTop = 70.0;
  const headerHeight = 170.0;
  const footerHeight = 200.0;
  const bottomMargin = 70.0;

  final cartoonTop = headerTop + headerHeight + 30;
  const below = 30 + footerHeight + bottomMargin;

  // The picture above the caption, scaled to fill the room.
  final crop = card.cartoon;
  final keep = (card.captionTop ?? 1.0).clamp(0.5, 1.0);
  final cropW = crop.w * card.sheet.width;
  final cropH = crop.h * keep * card.sheet.height;
  const pad = 14.0;
  const inner = _width - 2 * _winMargin - 2 * pad;
  final maxH = max(400.0, winCardMaxHeight - cartoonTop - below - 2 * pad);
  var cartoonW = inner;
  var cartoonH = cropH / max(cropW, 1) * cartoonW;
  if (cartoonH > maxH) {
    cartoonH = maxH;
    cartoonW = cropW / max(cropH, 1) * cartoonH;
  }

  final footerTop = cartoonTop + cartoonH + 2 * pad + 30;
  final height = footerTop + footerHeight + bottomMargin;

  canvas.drawRect(Rect.fromLTWH(0, 0, _width, height), Paint()..color = _paper);

  _winHeader(canvas, card, headerTop, headerHeight);

  // The cartoon in a soft frame.
  final frame = Rect.fromLTWH(
    (_width - cartoonW) / 2 - pad,
    cartoonTop,
    cartoonW + 2 * pad,
    cartoonH + 2 * pad,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(frame, const Radius.circular(22)),
    Paint()..color = const Color(0xFFF6E7D4),
  );
  final src = Rect.fromLTWH(
    crop.x * card.sheet.width,
    crop.y * card.sheet.height,
    cropW,
    cropH,
  );
  final picture = Rect.fromLTWH(
    frame.left + pad,
    frame.top + pad,
    cartoonW,
    cartoonH,
  );
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(picture, const Radius.circular(8)));
  canvas.drawImageRect(
    card.sheet,
    src,
    picture,
    Paint()..filterQuality = FilterQuality.high,
  );
  canvas.restore();

  _winFooter(canvas, footerTop, footerHeight);
  return height;
}

/// BluJem | the day on a calendar | the sun or moon and the slot | the time
/// and who solved it, split by thin rules.
void _winHeader(Canvas canvas, WinCard card, double top, double h) {
  const columns = [290.0, 190.0, 230.0];
  final rest = _width - 2 * _winMargin - columns.reduce((a, b) => a + b);
  final widths = [...columns, rest];
  final lefts = <double>[];
  var x = _winMargin;
  for (final w in widths) {
    lefts.add(x);
    x += w;
  }
  final rule = Paint()
    ..color = _rule
    ..strokeWidth = 3;
  for (var i = 1; i < lefts.length; i++) {
    canvas.drawLine(
      Offset(lefts[i], top + 22),
      Offset(lefts[i], top + h - 22),
      rule,
    );
  }
  final mid = top + h / 2;

  // BluJem.
  final logoW = widths[0] - 24;
  final logoH = min(card.logo.height * logoW / card.logo.width, h - 30);
  final logoDrawW = card.logo.width * logoH / card.logo.height;
  _image(
    canvas,
    card.logo,
    Rect.fromLTWH(
      lefts[0] + (widths[0] - logoDrawW) / 2 - 6,
      mid - logoH / 2,
      logoDrawW,
      logoH,
    ),
  );

  // The day, on a little calendar.
  final date = DateTime.tryParse(card.date);
  if (date != null) {
    const calW = 130.0;
    const calH = 140.0;
    final cal = Rect.fromLTWH(
      lefts[1] + (widths[1] - calW) / 2,
      mid - calH / 2 + 6,
      calW,
      calH,
    );
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = _ink;
    final rr = RRect.fromRectAndRadius(cal, const Radius.circular(20));
    canvas.drawRRect(rr, Paint()..color = Colors.white);
    // The blue binding with its two rings.
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(
      Rect.fromLTWH(cal.left, cal.top, calW, 22),
      Paint()..color = _blue,
    );
    canvas.restore();
    canvas.drawRRect(rr, outline);
    for (final dx in [calW * 0.3, calW * 0.7]) {
      final ring = RRect.fromRectAndRadius(
        Rect.fromLTWH(cal.left + dx - 6, cal.top - 14, 12, 28),
        const Radius.circular(6),
      );
      canvas.drawRRect(ring, Paint()..color = _tile);
      canvas.drawRRect(ring, outline..strokeWidth = 3);
      outline.strokeWidth = 5;
    }
    _text(
      canvas,
      '${date.day}',
      cal.top + 20,
      size: 50,
      weight: FontWeight.w700,
      left: cal.left,
      width: calW,
    );
    final band = RRect.fromRectAndRadius(
      Rect.fromLTWH(cal.left + 12, cal.top + 82, calW - 24, 30),
      const Radius.circular(6),
    );
    canvas.drawRRect(band, Paint()..color = _tile);
    _text(
      canvas,
      _months[date.month - 1],
      cal.top + 81,
      size: 26,
      weight: FontWeight.w700,
      left: cal.left,
      width: calW,
    );
    _text(
      canvas,
      '${date.year}',
      cal.top + 110,
      size: 22,
      weight: FontWeight.w700,
      left: cal.left,
      width: calW,
    );
  }

  // The sun or moon, and the slot.
  _slotIcon(canvas, card.slot, Offset(lefts[2] + widths[2] / 2, mid - 18));
  _fitText(
    canvas,
    card.slot.label,
    mid + 22,
    size: 38,
    weight: FontWeight.w700,
    left: lefts[2] + 8,
    width: widths[2] - 16,
  );

  // The time, and who.
  final hasName = card.player.isNotEmpty;
  final timeTop = hasName ? mid - 50 : mid - 26;
  _fitText(
    canvas,
    card.timeLine,
    timeTop,
    size: 44,
    weight: FontWeight.w700,
    left: lefts[3] + 14,
    width: widths[3] - 14,
  );
  if (hasName) {
    _fitText(
      canvas,
      card.player,
      mid + 6,
      size: 36,
      weight: FontWeight.w600,
      color: _inkSoft,
      left: lefts[3] + 14,
      width: widths[3] - 14,
    );
  }
}

const _months = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
];

/// A sun on the horizon for the morning and the afternoon, a moon at night.
void _slotIcon(Canvas canvas, Slot slot, Offset c) {
  if (slot == Slot.night) {
    const r = 34.0;
    final moon = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..fillType = PathFillType.evenOdd;
    final bite = Path()
      ..addOval(
        Rect.fromCircle(center: c + const Offset(16, -12), radius: r * 0.85),
      );
    canvas.drawPath(
      Path.combine(PathOperation.difference, moon, bite),
      Paint()..color = _tile,
    );
    final star = Paint()..color = const Color(0xFFE8B92F);
    canvas.drawCircle(c + const Offset(40, -22), 5, star);
    canvas.drawCircle(c + const Offset(26, 22), 3.5, star);
    return;
  }
  final morning = slot == Slot.morning || slot == Slot.sunday;
  final sun = morning ? const Color(0xFFFFA63D) : const Color(0xFFFFC62E);
  final base = c + const Offset(0, 22);
  const r = 34.0;
  final rays = Paint()
    ..color = sun
    ..strokeWidth = 7
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 5; i++) {
    final a = pi + pi * (i + 0.5) / 5;
    final d = Offset(cos(a), sin(a));
    canvas.drawLine(base + d * (r + 10), base + d * (r + 24), rays);
  }
  canvas.save();
  canvas.clipRect(
    Rect.fromLTRB(base.dx - 60, base.dy - 60, base.dx + 60, base.dy),
  );
  canvas.drawCircle(base, r, Paint()..color = sun);
  canvas.restore();
  canvas.drawLine(
    base + const Offset(-52, 2),
    base + const Offset(52, 2),
    rays..strokeWidth = 5,
  );
}

/// The dark footer: the QR code and a line saying what it is for.
void _winFooter(Canvas canvas, double top, double h) {
  final footer = Rect.fromLTWH(16, top, _width - 32, h);
  canvas.drawRRect(
    RRect.fromRectAndRadius(footer, const Radius.circular(36)),
    Paint()..color = const Color(0xFF1F1F1F),
  );
  final qrSize = h - 44;
  final qrBox = Rect.fromLTWH(
    footer.left + 40,
    footer.top + 22,
    qrSize,
    qrSize,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(qrBox, const Radius.circular(16)),
    Paint()..color = Colors.white,
  );
  _qr(canvas, appDownloadUrl, qrBox.deflate(14));
  canvas.drawLine(
    Offset(qrBox.right + 30, footer.top + 36),
    Offset(qrBox.right + 30, footer.bottom - 36),
    Paint()
      ..color = const Color(0xFF555555)
      ..strokeWidth = 3,
  );
  final left = qrBox.right + 56;
  final width = footer.right - 24 - left;
  _fitText(
    canvas,
    'Scan to play BluJem',
    footer.top + 44,
    size: 50,
    weight: FontWeight.w700,
    color: Colors.white,
    left: left,
    width: width,
    centred: false,
  );
  _fitText(
    canvas,
    'Three new puzzles every day. Free!',
    footer.top + 116,
    size: 34,
    weight: FontWeight.w700,
    color: const Color(0xFFFFD23F),
    left: left,
    width: width,
    centred: false,
  );
}

/// [text] on one line from [left], made smaller until it fits [width].
void _fitText(
  Canvas canvas,
  String text,
  double top, {
  required double size,
  FontWeight weight = FontWeight.w400,
  Color color = _ink,
  required double left,
  required double width,
  bool centred = true,
}) {
  TextPainter paint(double s) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: fontFamily,
        fontSize: s,
        fontWeight: weight,
        color: color,
        height: 1.2,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  var s = size;
  var painter = paint(s);
  while (painter.width > width && s > 16) {
    s -= 1;
    painter = paint(s);
  }
  // Centred in the column, and lowered a little when it had to shrink.
  painter.paint(
    canvas,
    Offset(
      centred ? left + (width - painter.width) / 2 : left,
      top + (size - s) * 0.6,
    ),
  );
}

/// [card] as a PNG, 1080 pixels wide.
Future<Uint8List> renderAppCard(AppCard card) async {
  final recorder = ui.PictureRecorder();
  final height = paintAppCard(Canvas(recorder), card);
  final image = await recorder.endRecording().toImage(
    _width.round(),
    height.round(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// What a day of BluJem holds, for the app card.
const _features = [
  ('3 new puzzles a day', 'Morning, afternoon and night'),
  ('Every day of the week', 'Sundays too'),
  ('Win daily medals', 'Gold, silver and bronze'),
  ('Climb the leaderboard', 'Race friends against the clock'),
];

/// Paints the invite [card] from the top of [canvas]; returns the height used.
/// BluJem on top, a row of letter tiles, what a day holds, the player's line,
/// and the QR code to get the app.
double paintAppCard(Canvas canvas, AppCard card) {
  const logoHeight = 150.0;
  final logoWidth = card.logo.width * logoHeight / card.logo.height;
  const featureHeight = 118.0;
  const footerHeight = 280.0;

  var y = 72.0;
  final logoTop = y;
  y += logoHeight + 20;
  final taglineTop = y;
  y += 70 + 40;
  final tilesTop = y;
  const tile = 120.0;
  y += tile + 56;
  final featuresTop = y;
  y += _features.length * featureHeight + 24;
  final bragTop = card.brag == null ? null : y;
  if (card.brag != null) y += 110;
  final footerTop = y;
  y += footerHeight + _margin;
  final height = y;

  canvas.drawRect(Rect.fromLTWH(0, 0, _width, height), Paint()..color = _paper);
  _image(
    canvas,
    card.logo,
    Rect.fromLTWH((_width - logoWidth) / 2, logoTop, logoWidth, logoHeight),
  );
  _text(
    canvas,
    'The daily word puzzle',
    taglineTop,
    size: 54,
    weight: FontWeight.w700,
    color: _blue,
  );

  // BLUJEM in the game's tiles, each tipped a little, like letters to sort.
  const word = 'BLUJEM';
  const gap = 18.0;
  var x = (_width - (word.length * tile + (word.length - 1) * gap)) / 2;
  for (var i = 0; i < word.length; i++) {
    canvas.save();
    canvas.translate(x + tile / 2, tilesTop + tile / 2);
    canvas.rotate((i.isEven ? -1 : 1) * 0.06);
    final r = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-tile / 2, -tile / 2, tile, tile),
      const Radius.circular(22),
    );
    canvas.drawRRect(
      r.shift(const Offset(0, 7)),
      Paint()..color = const Color(0xFFB8952A),
    );
    canvas.drawRRect(r, Paint()..color = _tile);
    _text(
      canvas,
      word[i],
      -tile * 0.36,
      size: tile * 0.58,
      weight: FontWeight.w700,
      left: -tile / 2,
      width: tile,
    );
    canvas.restore();
    x += tile + gap;
  }

  // What a day holds, one card per line.
  for (var i = 0; i < _features.length; i++) {
    final (title, detail) = _features[i];
    final row = Rect.fromLTWH(
      _margin,
      featuresTop + i * featureHeight,
      _width - 2 * _margin,
      featureHeight - 18,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(row, const Radius.circular(24)),
      Paint()..color = _card,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(row, const Radius.circular(24)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = _rule,
    );
    canvas.drawCircle(
      Offset(row.left + 50, row.center.dy),
      14,
      Paint()..color = _blue,
    );
    final left = row.left + 90;
    final width = row.right - 24 - left;
    _text(
      canvas,
      title,
      row.top + 12,
      size: 36,
      weight: FontWeight.w700,
      left: left,
      width: width,
    );
    _text(
      canvas,
      detail,
      row.top + 56,
      size: 28,
      color: _inkSoft,
      left: left,
      width: width,
    );
  }

  if (bragTop != null) {
    _text(
      canvas,
      card.brag!,
      bragTop,
      size: 40,
      weight: FontWeight.w700,
      color: _ink,
    );
    _text(
      canvas,
      'Can you keep up?',
      bragTop + 52,
      size: 32,
      weight: FontWeight.w600,
      color: _inkSoft,
    );
  }

  _appFooter(
    canvas,
    footerTop,
    footerHeight,
    'Play with me',
    'Free on Android. Scan to get BluJem.',
  );
  return height;
}

/// The dark footer with the QR code to the download page.
void _appFooter(
  Canvas canvas,
  double top,
  double footerHeight,
  String title,
  String body,
) {
  final footer = Rect.fromLTWH(
    _margin,
    top,
    _width - 2 * _margin,
    footerHeight,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(footer, const Radius.circular(32)),
    Paint()..color = _ink,
  );
  final qrSize = footerHeight - 64;
  final qrBox = Rect.fromLTWH(
    footer.left + 32,
    footer.top + (footerHeight - qrSize) / 2,
    qrSize,
    qrSize,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(qrBox, const Radius.circular(16)),
    Paint()..color = Colors.white,
  );
  _qr(canvas, appDownloadUrl, qrBox.deflate(14));
  final textLeft = qrBox.right + 36;
  final textWidth = footer.right - 32 - textLeft;
  _text(
    canvas,
    title,
    footer.top + footerHeight * 0.16,
    size: 44,
    weight: FontWeight.w700,
    color: Colors.white,
    left: textLeft,
    width: textWidth,
  );
  _text(
    canvas,
    body,
    footer.top + footerHeight * 0.39,
    size: 30,
    color: const Color(0xFFE6E0D3),
    left: textLeft,
    width: textWidth,
  );
}

void _qr(Canvas canvas, String data, Rect box) {
  final image = QrImage(QrCode(payload: QrPayload.fromString(data)));
  final n = image.moduleCount;
  final cell = box.width / n;
  final dark = Paint()..color = _ink;
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      if (image.isDark(r, c)) {
        // A hair wider than the cell, so neighbours join without seams.
        canvas.drawRect(
          Rect.fromLTWH(
            box.left + c * cell,
            box.top + r * cell,
            cell + 0.5,
            cell + 0.5,
          ),
          dark,
        );
      }
    }
  }
  // The blue dot in the middle says "BluJem" without hurting the scan.
  canvas.drawCircle(box.center, cell * 2.2, Paint()..color = Colors.white);
  canvas.drawCircle(box.center, cell * 1.6, Paint()..color = _blue);
}

void _image(Canvas canvas, ui.Image image, Rect to) => canvas.drawImageRect(
  image,
  Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
  to,
  Paint()..filterQuality = FilterQuality.high,
);

/// [text] centred in [width] from [left] (the whole card by default).
void _text(
  Canvas canvas,
  String text,
  double top, {
  required double size,
  FontWeight weight = FontWeight.w400,
  Color color = _ink,
  double left = 0,
  double width = _width,
  double spacing = 0,
}) {
  final centred = width == _width;
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: spacing,
        height: 1.2,
      ),
    ),
    textAlign: centred || width < 200 ? TextAlign.center : TextAlign.left,
    textDirection: TextDirection.ltr,
  )..layout(minWidth: width, maxWidth: width);
  painter.paint(canvas, Offset(left, top));
}

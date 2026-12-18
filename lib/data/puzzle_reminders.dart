import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/slots.dart';
import '../models/puzzle.dart';

/// "A new BluJem is out", pushed by the server the moment a puzzle opens:
/// when the admin publishes the morning or Sunday one, and at 3 PM and 9 PM for the
/// afternoon and night ones (catalyst/functions/jumble_data/lib/notify.js). Every phone
/// listens on one Firebase topic, so there is no device list to keep.
///
/// That push comes at India's times, so only a phone on India's time listens
/// for it. Anywhere else puzzles open at the phone's own 9 AM, 3 PM and 9 PM,
/// and the phone reminds itself: [schedule] sets a notification for each
/// published puzzle already downloaded, at the moment it opens there.
///
/// With the app closed or in the background, Android shows the notification
/// by itself. With it open, [onPuzzleOut] fetches the new puzzle and the
/// notification is shown here, since Firebase leaves that to the app.
class PuzzleReminders {
  PuzzleReminders({FlutterLocalNotificationsPlugin? plugin, this.onPuzzleOut})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Called when a puzzle comes out while the app is open, or is opened from
  /// its notification.
  final VoidCallback? onPuzzleOut;

  /// The server's FCM_TOPIC.
  static const topic = 'puzzles';

  static const _channel = AndroidNotificationChannel(
    'new_puzzle',
    'New puzzles',
    description: 'When the morning, afternoon, night and Sunday puzzles come out',
  );

  /// Asks for permission once (Android 13+ and iOS prompt only the first
  /// time) and listens for new puzzles. Never throws: notifications are a
  /// nicety, and without Firebase set up the app works as before.
  Future<void> start() async {
    if (kIsWeb) return;
    final ready = Completer<void>();
    _started = ready.future;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (_) => onPuzzleOut?.call(),
      );
      // Whatever was set before (1.27.0's weekly 10 AM and 4 PM reminders,
      // or puzzles since unpublished) goes: [schedule] sets them afresh.
      await _plugin.cancelAllPendingNotifications();
      _ready = true;
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_channel);
      await android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Notifications not set up: $e');
    } finally {
      ready.complete();
    }
    if (_pending != null) unawaited(schedule(_pending!));

    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Push is off (no Firebase config): $e');
      return;
    }
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      if (defaultTargetPlatform == TargetPlatform.iOS && !await _apnsReady(messaging)) {
        debugPrint('Push not started: no APNs token');
        return;
      }
      if (kDebugMode) {
        // For testing: paste this into Firebase's "Send test message".
        debugPrint('FCM token: ${await messaging.getToken()}');
      }
      if (!onIndiaTime) {
        // Its times are India's: here the phone reminds itself instead.
        await messaging.unsubscribeFromTopic(topic);
        return;
      }
      await messaging.subscribeToTopic(topic);
      FirebaseMessaging.onMessage.listen(_showWhileOpen);
      FirebaseMessaging.onMessageOpenedApp.listen((_) => onPuzzleOut?.call());
      if (await messaging.getInitialMessage() != null) onPuzzleOut?.call();
    } catch (e) {
      debugPrint('Push not started: $e');
    }
  }

  bool _ready = false;
  Future<void>? _started;
  List<Puzzle>? _pending;
  String _scheduled = '';

  /// Sets a notification for each of [comingUp] — published puzzles on the
  /// phone that open later — at the moment it opens here; drops the rest. On
  /// India's time the server's push does this, so nothing is set.
  Future<void> schedule(List<Puzzle> comingUp) async {
    if (kIsWeb) return;
    _pending = comingUp;
    if (_started == null) return;
    await _started;
    if (!_ready) return;
    final list = onIndiaTime ? const <Puzzle>[] : comingUp;
    final key = [for (final p in list) '${p.id}@${p.releasedAt.millisecondsSinceEpoch}'].join(',');
    if (key == _scheduled) return;
    _scheduled = key;
    try {
      await _plugin.cancelAllPendingNotifications();
      // On the minute where Android allows exact alarms; otherwise it may
      // hold a reminder back up to an hour.
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final exact = await android?.canScheduleExactNotifications() ?? false;
      for (final p in list) {
        final (title, body) = _messageFor(p.slotKind);
        await _plugin.zonedSchedule(
          id: p.id.hashCode & 0x7fffffff,
          scheduledDate: tz.TZDateTime.from(p.releasedAt.toUtc(), tz.UTC),
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(_channel.id, _channel.name, channelDescription: _channel.description),
            iOS: const DarwinNotificationDetails(),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      _scheduled = '';
      debugPrint('Could not set the puzzle reminders: $e');
    }
  }

  /// The server's wording (catalyst/functions/jumble_data/lib/notify.js).
  static (String, String) _messageFor(Slot slot) => switch (slot) {
    Slot.sunday => ("Sunday's Mega BluJem is out", 'Six words and a cartoon riddle — tap to play.'),
    Slot.morning => ("This morning's BluJem is out", 'Four new words and a cartoon riddle — tap to play.'),
    Slot.evening => ("This afternoon's BluJem is out", 'Four new words and a cartoon riddle — tap to play.'),
    Slot.night => ("Tonight's BluJem is out", 'Four new words and a cartoon riddle — tap to play.'),
  };

  /// On iOS, Firebase can only join the topic once Apple has handed the phone
  /// its push token, which can take a few seconds after the first launch.
  static Future<bool> _apnsReady(FirebaseMessaging messaging) async {
    for (var i = 0; i < 15; i++) {
      if (await messaging.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return false;
  }

  Future<void> _showWhileOpen(RemoteMessage message) async {
    onPuzzleOut?.call();
    final note = message.notification;
    if (note == null) return;
    try {
      await _plugin.show(
        id: message.hashCode,
        title: note.title,
        body: note.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(_channel.id, _channel.name, channelDescription: _channel.description),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      debugPrint('Could not show the notification: $e');
    }
  }
}

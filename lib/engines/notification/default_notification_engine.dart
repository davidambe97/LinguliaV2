import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:LingoMate/engines/notification/continuation_hooks.dart';
import 'package:LingoMate/engines/notification/fcm_bootstrap.dart';
import 'package:LingoMate/engines/notification/notification_engine.dart';
import 'package:LingoMate/engines/notification/notification_ids.dart';
import 'package:LingoMate/engines/notification/notification_payloads.dart';
import 'package:LingoMate/engines/notification/notification_prefs.dart';
import 'package:LingoMate/engines/notification/notification_router.dart';
import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/shared/session/session_store.dart';

/// Default Notification Engine — local schedules + soft-fail FCM.
class DefaultNotificationEngine implements NotificationEngine {
  DefaultNotificationEngine({
    FlutterLocalNotificationsPlugin? plugin,
    SharedPreferences? prefs,
    FirebaseFirestore? firestore,
    SessionStore? sessions,
    DefaultRetentionEngine? retention,
    FcmBootstrap? fcm,
    NotificationRouter? router,
    Random? random,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _prefsOverride = prefs,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _sessions = sessions ?? SharedPreferencesSessionStore(),
        _retention = retention ?? DefaultRetentionEngine(),
        _fcm = fcm ?? FcmBootstrap(),
        _router = router ?? notificationRouter,
        _random = random ?? Random();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Shared plugin for legacy callers (Auth sign-out cancel-all, etc.).
  FlutterLocalNotificationsPlugin get plugin => _plugin;

  SharedPreferences? _prefsOverride;
  final FirebaseFirestore _firestore;
  final SessionStore _sessions;
  final DefaultRetentionEngine _retention;
  final FcmBootstrap _fcm;
  final NotificationRouter _router;
  final Random _random;

  bool _initialized = false;

  static final DefaultNotificationEngine instance = DefaultNotificationEngine();

  Future<SharedPreferences> _prefs() async {
    return _prefsOverride ??= await SharedPreferences.getInstance();
  }

  @override
  Future<void> init() async {
    if (_initialized) return;
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings();
      const settings = InitializationSettings(android: android, iOS: ios);
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: notificationTapCallback,
        onDidReceiveBackgroundNotificationResponse: notificationTapCallback,
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      bindContinuationHooks(
        schedule: ({
          required String kind,
          String? sessionId,
          String title = 'Continue where you left off',
          String body = 'Your session is waiting.',
        }) =>
            scheduleContinuationReminder(
              kind: kind,
              sessionId: sessionId,
              title: title,
              body: body,
            ),
        cancel: cancelContinuationReminder,
      );

      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        final payload = launch!.notificationResponse?.payload;
        // Defer until navigator exists.
        Future<void>.delayed(const Duration(milliseconds: 400), () {
          handleNotificationPayload(payload);
        });
      }
      _initialized = true;
    } catch (e, st) {
      debugPrint('DefaultNotificationEngine.init failed: $e\n$st');
    }
  }

  @override
  Future<void> handleNotificationPayload(String? payload) {
    return _router.handlePayload(payload);
  }

  @override
  Future<NotificationPrefs> loadPreferences() async {
    final prefs = await _prefs();
    return NotificationPrefs(
      enabled: prefs.getBool(NotificationPrefs.storageKeys.pushNotifications) ??
          false,
      startHour: prefs.getInt(NotificationPrefs.storageKeys.startHour) ?? 8,
      startMinute:
          prefs.getInt(NotificationPrefs.storageKeys.startMinute) ?? 0,
      endHour: prefs.getInt(NotificationPrefs.storageKeys.endHour) ?? 21,
      endMinute: prefs.getInt(NotificationPrefs.storageKeys.endMinute) ?? 0,
      notificationsPerHour:
          prefs.getInt(NotificationPrefs.storageKeys.notificationsPerHour) ??
              2,
    );
  }

  @override
  Future<void> syncPreferences(
    NotificationPrefs notificationPrefs, {
    String? userId,
  }) async {
    final prefs = await _prefs();
    await prefs.setBool(
      NotificationPrefs.storageKeys.pushNotifications,
      notificationPrefs.enabled,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.startHour,
      notificationPrefs.startHour,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.startMinute,
      notificationPrefs.startMinute,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.endHour,
      notificationPrefs.endHour,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.endMinute,
      notificationPrefs.endMinute,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.notificationsPerHour,
      notificationPrefs.clampedPerHour,
    );

    if (userId != null && userId.isNotEmpty) {
      try {
        await _firestore
            .collection('users')
            .doc(userId)
            .collection('settings')
            .doc('notifications')
            .set({
          ...notificationPrefs.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e, st) {
        debugPrint('syncPreferences firestore mirror failed: $e\n$st');
      }
    }
  }

  @override
  Future<void> cancelAll(String userId) async {
    await _cancelManaged();
    try {
      await _plugin.cancelAll();
    } catch (e, st) {
      debugPrint('cancelAll failed: $e\n$st');
    }
  }

  Future<void> _cancelManaged() async {
    for (final id in NotificationIds.managedIds) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
  }

  @override
  Future<void> scheduleForUser(String userId) async {
    if (userId.isEmpty) return;
    final prefs = await loadPreferences();

    // Always wipe managed schedules first so obsolete reminders disappear.
    await _cancelManaged();

    if (!prefs.enabled) {
      debugPrint(
        'NotificationEngine: pushNotifications=false; schedules cleared.',
      );
      return;
    }

    if (kIsWeb) {
      debugPrint(
        'NotificationEngine: local zoned schedules skipped on web.',
      );
      // Still attempt FCM soft-init (no-op on web).
      await maybeInitFcm(userId);
      return;
    }

    try {
      await _scheduleVocabReminders(userId, prefs);
      await _scheduleRetentionDue(prefs);
      await _scheduleContinuationReminders(prefs);
      await _scheduleWeeklyPuzzleStub(prefs);
      await _scheduleStreakReminder(prefs);
    } catch (e, st) {
      debugPrint('scheduleForUser failed: $e\n$st');
    }

    await maybeInitFcm(userId);
  }

  Future<List<String>> _fetchPhraseBodies(String userId) async {
    try {
      final snap = await _firestore
          .collection('users')
          .doc(userId)
          .collection('phrases')
          .get();
      final phrases = snap.docs
          .map((d) => (d.data()['phrase'] as String?)?.trim() ?? '')
          .where((p) => p.isNotEmpty)
          .toList();
      if (phrases.isNotEmpty) return phrases;
    } catch (e) {
      debugPrint('fetch phrases failed: $e');
    }

    // Fallback: language-coded legacy lists + vocabulary surface forms.
    try {
      final userDoc =
          await _firestore.collection('users').doc(userId).get();
      final collections = <String>[];
      final raw = userDoc.data()?['collections'];
      if (raw is List) {
        for (final c in raw) {
          if (c is String && c.isNotEmpty) collections.add(c);
        }
      }
      if (collections.isEmpty) {
        collections.addAll(['Spanish', 'French', 'German', 'Italian']);
      }
      final out = <String>[];
      for (final code in collections) {
        final snap = await _firestore
            .collection('users')
            .doc(userId)
            .collection('${code}phrases')
            .get();
        for (final doc in snap.docs) {
          final phrase = (doc.data()['phrase'] as String?)?.trim();
          if (phrase != null && phrase.isNotEmpty) out.add(phrase);
        }
      }
      if (out.isNotEmpty) return out;

      final vocab = await _firestore
          .collection('users')
          .doc(userId)
          .collection('vocabulary')
          .limit(100)
          .get();
      for (final doc in vocab.docs) {
        final surface =
            (doc.data()['surfaceForm'] as String?)?.trim() ?? '';
        if (surface.isNotEmpty) out.add(surface);
      }
      return out;
    } catch (e) {
      debugPrint('fetch fallback phrases failed: $e');
      return const [];
    }
  }

  Future<void> _scheduleVocabReminders(
    String userId,
    NotificationPrefs prefs,
  ) async {
    final phrases = await _fetchPhraseBodies(userId);
    if (phrases.isEmpty) {
      debugPrint('No phrases available to schedule notifications.');
      return;
    }
    phrases.shuffle(_random);

    final now = DateTime.now();
    final perHour = prefs.clampedPerHour;
    var notificationId = NotificationIds.vocabBase;

    // Walk hours in the active window for today (and tomorrow if needed).
    final slots = _activeHourSlots(prefs, now);
    for (final hourStart in slots) {
      for (var i = 0; i < perHour; i++) {
        if (notificationId > NotificationIds.vocabMax) return;
        final randomMinute = _random.nextInt(60);
        var scheduled = hourStart.add(Duration(minutes: randomMinute));
        if (scheduled.isBefore(now.add(const Duration(minutes: 1)))) {
          continue;
        }
        if (!prefs.isWithinActiveWindow(scheduled)) {
          scheduled = prefs.nextAllowedTime(scheduled);
        }
        final phrase = phrases[notificationId % phrases.length];
        await _zonedSchedule(
          id: notificationId,
          title: 'Daily Phrase',
          body: phrase,
          when: scheduled,
          payload: NotificationPayloads.vocab,
          channelId: 'hourly_reminder_channel',
          channelName: 'Hourly Reminders',
        );
        notificationId++;
      }
    }
  }

  /// Hour starts (DateTime) that fall inside the active window today/tomorrow.
  List<DateTime> _activeHourSlots(NotificationPrefs prefs, DateTime now) {
    final slots = <DateTime>[];
    for (final dayOffset in [0, 1]) {
      final day = DateTime(now.year, now.month, now.day)
          .add(Duration(days: dayOffset));
      for (var hour = 0; hour < 24; hour++) {
        final candidate = DateTime(day.year, day.month, day.day, hour);
        // Include hour if any part of it overlaps the active window.
        final mid = candidate.add(const Duration(minutes: 30));
        if (prefs.isWithinActiveWindow(mid) ||
            prefs.isWithinActiveWindow(candidate)) {
          if (candidate
              .add(const Duration(hours: 1))
              .isAfter(now.add(const Duration(minutes: 1)))) {
            slots.add(candidate);
          }
        }
      }
    }
    return slots;
  }

  Future<void> _scheduleRetentionDue(NotificationPrefs prefs) async {
    try {
      final due = await _retention.getDueVocabulary(
        applySessionLimit: false,
        limit: 50,
      );
      if (due.isEmpty) return;

      final when = prefs.nextAllowedTime(
        DateTime.now().add(const Duration(minutes: 30)),
      );
      final count = due.length;
      await _zonedSchedule(
        id: NotificationIds.retentionDue,
        title: 'Words due for review',
        body: count == 1
            ? '1 word is ready in Remember.'
            : '$count words are ready in Remember.',
        when: when,
        payload: NotificationPayloads.retentionDue,
        channelId: 'retention_channel',
        channelName: 'Retention Reminders',
      );
    } catch (e, st) {
      debugPrint('retention due schedule failed: $e\n$st');
    }
  }

  Future<void> _scheduleContinuationReminders(NotificationPrefs prefs) async {
    final kinds = <String, String>{
      SessionKinds.review: 'Continue your review session',
      SessionKinds.forGame('hangman'): 'Continue Hangman',
      SessionKinds.forGame('word_sudoku'): 'Continue Word Sudoku',
      SessionKinds.practice: 'Continue AI Practice',
    };

    for (final entry in kinds.entries) {
      try {
        final snap = await _sessions.loadUnfinished(entry.key);
        if (snap == null) {
          await cancelContinuationReminder(entry.key);
          continue;
        }
        await scheduleContinuationReminder(
          kind: entry.key,
          sessionId: snap.sessionId,
          title: 'Continue where you left off',
          body: entry.value,
        );
      } catch (e, st) {
        debugPrint('continuation schedule ${entry.key} failed: $e\n$st');
      }
    }
  }

  @override
  Future<void> scheduleContinuationReminder({
    required String kind,
    String? sessionId,
    String title = 'Continue where you left off',
    String body = 'Your session is waiting.',
  }) async {
    final prefs = await loadPreferences();
    if (!prefs.enabled || kIsWeb) return;

    final id = NotificationIds.continuationForKind(kind);
    try {
      await _plugin.cancel(id);
    } catch (_) {}

    final target = prefs.nextAllowedTime(
      DateTime.now().add(const Duration(minutes: 15)),
    );
    await _zonedSchedule(
      id: id,
      title: title,
      body: body,
      when: target,
      payload: NotificationPayloads.continueSession(
        kind,
        sessionId: sessionId,
      ),
      channelId: 'continuation_channel',
      channelName: 'Continuation Reminders',
    );
  }

  @override
  Future<void> cancelContinuationReminder(String kind) async {
    try {
      await _plugin.cancel(NotificationIds.continuationForKind(kind));
    } catch (_) {}
  }

  Future<void> _scheduleWeeklyPuzzleStub(NotificationPrefs prefs) async {
    // Next Monday at start of active window (stub — Games Hub weekly card).
    final now = DateTime.now();
    var daysUntilMonday = (DateTime.monday - now.weekday) % 7;
    if (daysUntilMonday == 0 &&
        (now.hour > prefs.startHour ||
            (now.hour == prefs.startHour &&
                now.minute >= prefs.startMinute))) {
      daysUntilMonday = 7;
    }
    final monday = DateTime(now.year, now.month, now.day)
        .add(Duration(days: daysUntilMonday));
    final when = DateTime(
      monday.year,
      monday.month,
      monday.day,
      prefs.startHour,
      prefs.startMinute,
    );
    await _zonedSchedule(
      id: NotificationIds.weeklyPuzzle,
      title: 'Weekly Puzzle',
      body: 'A new weekly puzzle stub is waiting in Play.',
      when: when,
      payload: NotificationPayloads.weeklyPuzzle,
      channelId: 'weekly_channel',
      channelName: 'Weekly Puzzle',
    );
  }

  Future<void> _scheduleStreakReminder(NotificationPrefs prefs) async {
    // Afternoon nudge inside the active window — encourages daily activity.
    final now = DateTime.now();
    var when = DateTime(
      now.year,
      now.month,
      now.day,
      prefs.endHour > 0 ? ((prefs.startHour + prefs.endHour) ~/ 2) : 17,
      0,
    );
    if (!prefs.isWithinActiveWindow(when) || !when.isAfter(now)) {
      when = prefs.nextAllowedTime(now.add(const Duration(hours: 3)));
    }
    await _zonedSchedule(
      id: NotificationIds.streak,
      title: 'Keep your streak going',
      body: 'Open Lingulia for a quick Learn, Play, or Remember session.',
      when: when,
      payload: NotificationPayloads.streak,
      channelId: 'streak_channel',
      channelName: 'Streak Reminders',
    );
  }

  Future<void> _zonedSchedule({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required String payload,
    required String channelId,
    required String channelName,
  }) async {
    if (when.isBefore(DateTime.now().add(const Duration(seconds: 30)))) {
      return;
    }
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(when, tz.local),
        NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      debugPrint('Scheduled #$id at $when payload=$payload');
    } catch (e, st) {
      debugPrint('zonedSchedule #$id failed: $e\n$st');
    }
  }

  @override
  Future<void> maybeInitFcm(String userId) => _fcm.maybeInit(userId);
}

@pragma('vm:entry-point')
void notificationTapCallback(NotificationResponse response) {
  DefaultNotificationEngine.instance
      .handleNotificationPayload(response.payload);
}

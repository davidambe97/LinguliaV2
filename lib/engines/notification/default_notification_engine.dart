import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:LingoMate/core/config/app_env.dart';
import 'package:LingoMate/core/config/firestore_paths.dart';
import 'package:LingoMate/engines/notification/continuation_hooks.dart';
import 'package:LingoMate/engines/notification/fcm_bootstrap.dart';
import 'package:LingoMate/engines/notification/notification_engine.dart';
import 'package:LingoMate/engines/notification/notification_ids.dart';
import 'package:LingoMate/engines/notification/notification_payloads.dart';
import 'package:LingoMate/engines/notification/notification_prefs.dart';
import 'package:LingoMate/engines/notification/notification_router.dart';
import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/shared/session/session_store.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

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
  int _scheduleGeneration = 0;
  String? _pendingLaunchPayload;

  static const _prefsBlobKey = 'lingulia_notification_prefs_v1';
  static const _legacyCancelledKey = 'lingulia_legacy_notif_ids_cleared';
  static const _migratedOptInKey = 'lingulia_push_opt_in_migrated';

  static final DefaultNotificationEngine instance = DefaultNotificationEngine();

  Future<SharedPreferences> _prefs() async {
    return _prefsOverride ??= await SharedPreferences.getInstance();
  }

  @override
  Future<void> init() async {
    if (_initialized) return;
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      // Preview launches (PREVIEW_SCREEN dart-define) skip the iOS permission
      // sheet so sim smoke can land on Hangman without a blocking dialog.
      final ios = DarwinInitializationSettings(
        requestAlertPermission: !AppEnv.isPreviewLaunch,
        requestBadgePermission: !AppEnv.isPreviewLaunch,
        requestSoundPermission: !AppEnv.isPreviewLaunch,
      );
      final settings = InitializationSettings(android: android, iOS: ios);
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: notificationTapCallback,
        onDidReceiveBackgroundNotificationResponse: notificationTapCallback,
      );
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (!AppEnv.isPreviewLaunch) {
        await androidPlugin?.requestNotificationsPermission();
        try {
          await androidPlugin?.requestExactAlarmsPermission();
        } catch (e, st) {
          debugPrint('Exact alarm permission request failed: $e\n$st');
        }
      }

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
        _pendingLaunchPayload = launch!.notificationResponse?.payload;
        _dispatchPendingLaunchPayload();
      }
      _initialized = true;
    } catch (e, st) {
      _initialized = false;
      debugPrint('DefaultNotificationEngine.init failed: $e\n$st');
      rethrow;
    }
  }

  void _dispatchPendingLaunchPayload({int attempt = 0}) {
    final payload = _pendingLaunchPayload;
    if (payload == null) return;
    Future<void>.delayed(Duration(milliseconds: 200 + attempt * 200), () async {
      if (_pendingLaunchPayload != payload) return;
      try {
        await handleNotificationPayload(payload);
        _pendingLaunchPayload = null;
      } catch (e, st) {
        debugPrint('launch payload dispatch failed: $e\n$st');
        if (attempt < 15) {
          _dispatchPendingLaunchPayload(attempt: attempt + 1);
        }
      }
    });
  }

  @override
  Future<void> handleNotificationPayload(String? payload) {
    return _router.handlePayload(payload);
  }

  @override
  Future<NotificationPrefs> loadPreferences() async {
    final prefs = await _prefs();
    await _migrateOptInIfNeeded(prefs);

    final blob = prefs.getString(_prefsBlobKey);
    if (blob != null && blob.isNotEmpty) {
      try {
        final map = jsonDecode(blob) as Map<String, dynamic>;
        return NotificationPrefs.fromMap(map);
      } catch (_) {}
    }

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

  /// Prior builds scheduled at boot even when the key was unset. Migrate once
  /// for existing installs; leave brand-new installs opt-in=false.
  Future<void> _migrateOptInIfNeeded(SharedPreferences prefs) async {
    if (prefs.getBool(_migratedOptInKey) == true) return;
    if (!prefs.containsKey(NotificationPrefs.storageKeys.pushNotifications)) {
      final likelyUpgrade = prefs.containsKey('startHour') ||
          prefs.containsKey('staySignedIn') ||
          prefs.containsKey('notificationsPerHour') ||
          prefs.containsKey('endHour');
      if (likelyUpgrade) {
        await prefs.setBool(
          NotificationPrefs.storageKeys.pushNotifications,
          true,
        );
      }
    }
    await prefs.setBool(_migratedOptInKey, true);
  }

  @override
  Future<void> syncPreferences(
    NotificationPrefs notificationPrefs, {
    String? userId,
  }) async {
    final normalized = notificationPrefs.copyWith(
      notificationsPerHour: notificationPrefs.clampedPerHour,
    );
    final prefs = await _prefs();
    final blob = jsonEncode(normalized.toMap());
    await prefs.setString(_prefsBlobKey, blob);
    // Keep individual keys for older readers / repository helpers.
    await prefs.setBool(
      NotificationPrefs.storageKeys.pushNotifications,
      normalized.enabled,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.startHour,
      normalized.startHour,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.startMinute,
      normalized.startMinute,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.endHour,
      normalized.endHour,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.endMinute,
      normalized.endMinute,
    );
    await prefs.setInt(
      NotificationPrefs.storageKeys.notificationsPerHour,
      normalized.clampedPerHour,
    );

    if (userId != null && userId.isNotEmpty) {
      try {
        await _firestore
            .collection('users')
            .doc(userId)
            .collection('settings')
            .doc('notifications')
            .set({
          ...normalized.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e, st) {
        debugPrint('syncPreferences firestore mirror failed: $e\n$st');
      }
    }
  }

  @override
  Future<void> cancelAll(String userId) async {
    // Invalidate any in-flight scheduleForUser.
    _scheduleGeneration++;
    await _cancelManaged();
    await _cancelLegacyIdsOnce(force: true);
    if (userId.isNotEmpty) {
      await clearFcmRegistration(userId: userId);
    }
  }

  Future<void> _cancelManaged() async {
    for (final id in NotificationIds.managedIds) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
  }

  Future<void> _cancelLegacyIdsOnce({bool force = false}) async {
    final prefs = await _prefs();
    if (!force && prefs.getBool(_legacyCancelledKey) == true) return;
    for (final id in NotificationIds.legacyIds) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
    await prefs.setBool(_legacyCancelledKey, true);
  }

  bool _isCancelled(int generation) => generation != _scheduleGeneration;

  @override
  Future<void> scheduleForUser(String userId) async {
    if (userId.isEmpty) return;
    final generation = ++_scheduleGeneration;

    await _cancelLegacyIdsOnce();
    await _cancelManaged();
    if (_isCancelled(generation)) return;

    var prefs = await loadPreferences();
    if (!prefs.enabled) {
      debugPrint(
        'NotificationEngine: pushNotifications=false; schedules cleared.',
      );
      await clearFcmRegistration(userId: userId);
      return;
    }

    if (kIsWeb) {
      debugPrint(
        'NotificationEngine: local zoned schedules skipped on web.',
      );
      if (_isCancelled(generation)) return;
      await maybeInitFcm(userId);
      return;
    }

    try {
      prefs = await loadPreferences();
      if (!prefs.enabled || _isCancelled(generation)) {
        await _cancelManaged();
        return;
      }
      await _scheduleVocabReminders(userId, prefs, generation);
      if (_isCancelled(generation)) return;
      prefs = await loadPreferences();
      if (!prefs.enabled) {
        await _cancelManaged();
        return;
      }
      await _scheduleRetentionDue(prefs);
      if (_isCancelled(generation)) return;
      await _scheduleContinuationReminders(prefs);
      if (_isCancelled(generation)) return;
      await _scheduleWeeklyPuzzleStub(prefs);
      if (_isCancelled(generation)) return;
      await _scheduleStreakReminder(prefs);
    } catch (e, st) {
      debugPrint('scheduleForUser failed: $e\n$st');
    }

    if (_isCancelled(generation)) return;
    prefs = await loadPreferences();
    if (!prefs.enabled) {
      await _cancelManaged();
      await clearFcmRegistration(userId: userId);
      return;
    }
    await maybeInitFcm(userId);
  }

  bool _isArchived(Map<String, dynamic> data) {
    if (data['archived'] == true) return true;
    final status = (data['status'] as String?)?.toLowerCase();
    return status == 'archived' || status == 'deleted';
  }

  String? _phraseFromDoc(Map<String, dynamic> data) {
    if (_isArchived(data)) return null;
    final phrase = (data['phrase'] as String?)?.trim();
    if (phrase != null && phrase.isNotEmpty) return phrase;
    final surface = (data['surfaceForm'] as String?)?.trim();
    if (surface != null && surface.isNotEmpty) return surface;
    return null;
  }

  Future<List<String>> _fetchPhraseBodies(String userId) async {
    final user = _firestore.collection('users').doc(userId);
    final collections = <String>{'phrases'};
    try {
      collections.addAll(
        (await LanguageCollectionStore.readCodes())
            .map(FirestorePaths.legacyCollectionName),
      );
    } catch (e) {
      debugPrint('fetch active notification collections failed: $e');
    }

    try {
      final raw = (await user.get()).data()?['collections'];
      final legacy =
          raw is List ? raw.whereType<String>().toList() : <String>[];
      collections.addAll(
        (legacy.isEmpty ? ['Spanish', 'French', 'German', 'Italian'] : legacy)
            .where((code) => code.isNotEmpty && !code.contains('/'))
            .map((code) => '${code}phrases'),
      );
    } catch (e) {
      debugPrint('fetch legacy notification collections failed: $e');
    }

    final out = <String>{};
    for (final name in collections) {
      try {
        final snap = await user.collection(name).get();
        for (final doc in snap.docs) {
          final phrase = _phraseFromDoc(doc.data());
          if (phrase != null) out.add(phrase);
        }
      } catch (e) {
        debugPrint('fetch notification phrases from $name failed: $e');
      }
    }
    if (out.isNotEmpty) return out.toList();
    try {
      final vocab = await user.collection('vocabulary').limit(100).get();
      for (final doc in vocab.docs) {
        final phrase = _phraseFromDoc(doc.data());
        if (phrase != null) out.add(phrase);
      }
      return out.toList();
    } catch (e) {
      debugPrint('fetch fallback phrases failed: $e');
      return const [];
    }
  }

  Future<void> _scheduleVocabReminders(
    String userId,
    NotificationPrefs prefs,
    int generation,
  ) async {
    final phrases = await _fetchPhraseBodies(userId);
    if (phrases.isEmpty) {
      debugPrint('No phrases available to schedule notifications.');
      return;
    }
    if (_isCancelled(generation)) return;
    phrases.shuffle(_random);

    final now = DateTime.now();
    final perHour = prefs.clampedPerHour;
    var notificationId = NotificationIds.vocabBase;

    final slots = _activeHourSlots(prefs, now);
    for (final hourStart in slots) {
      if (_isCancelled(generation)) return;
      for (var i = 0; i < perHour; i++) {
        if (notificationId > NotificationIds.vocabMax) return;
        final randomMinute = _random.nextInt(60);
        var scheduled = hourStart.add(Duration(minutes: randomMinute));
        if (scheduled.isBefore(now.add(const Duration(minutes: 1)))) {
          continue;
        }
        if (!prefs.isWithinActiveWindow(scheduled)) continue;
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

  /// Hour starts whose intervals overlap the active window (next 7 days).
  List<DateTime> _activeHourSlots(NotificationPrefs prefs, DateTime now) {
    final slots = <DateTime>[];
    for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
      final day = DateTime(now.year, now.month, now.day)
          .add(Duration(days: dayOffset));
      for (var hour = 0; hour < 24; hour++) {
        final candidate = DateTime(day.year, day.month, day.day, hour);
        if (!_hourOverlapsActive(prefs, candidate)) continue;
        if (candidate
            .add(const Duration(hours: 1))
            .isAfter(now.add(const Duration(minutes: 1)))) {
          slots.add(candidate);
        }
      }
    }
    return slots;
  }

  bool _hourOverlapsActive(NotificationPrefs prefs, DateTime hourStart) {
    for (var m = 0; m < 60; m += 5) {
      if (prefs.isWithinActiveWindow(hourStart.add(Duration(minutes: m)))) {
        return true;
      }
    }
    // Catch windows that end just after the hour start (e.g. xx:00–xx:02).
    return prefs.isWithinActiveWindow(hourStart) ||
        prefs.isWithinActiveWindow(
          hourStart.add(const Duration(minutes: 59)),
        );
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
    final now = DateTime.now();
    for (var day = 0; day < NotificationIds.streakHorizon; day++) {
      final dayBase = DateTime(now.year, now.month, now.day)
          .add(Duration(days: day));
      var when = DateTime(
        dayBase.year,
        dayBase.month,
        dayBase.day,
        prefs.endHour > 0 ? ((prefs.startHour + prefs.endHour) ~/ 2) : 17,
        0,
      );
      if (!prefs.isWithinActiveWindow(when)) {
        when = prefs.nextAllowedTime(when);
      }
      if (!when.isAfter(now)) continue;
      await _zonedSchedule(
        id: NotificationIds.streakForDayOffset(day),
        title: 'Keep your streak going',
        body: 'Open Lingulia for a quick Learn, Play, or Remember session.',
        when: when,
        payload: NotificationPayloads.streak,
        channelId: 'streak_channel',
        channelName: 'Streak Reminders',
      );
    }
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
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    );
    final tzWhen = tz.TZDateTime.from(when, tz.local);

    Future<void> schedule(AndroidScheduleMode mode) {
      return _plugin.zonedSchedule(
        id,
        title,
        body,
        tzWhen,
        details,
        payload: payload,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: mode,
      );
    }

    try {
      await schedule(AndroidScheduleMode.exactAllowWhileIdle);
      debugPrint('Scheduled #$id at $when payload=$payload');
    } catch (e, st) {
      debugPrint('exact schedule #$id failed, trying inexact: $e\n$st');
      try {
        await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
        debugPrint('Scheduled inexact #$id at $when payload=$payload');
      } catch (e2, st2) {
        debugPrint('zonedSchedule #$id failed: $e2\n$st2');
      }
    }
  }

  @override
  Future<void> maybeInitFcm(String userId) => _fcm.maybeInit(userId);

  @override
  Future<void> clearFcmRegistration({String? userId}) =>
      _fcm.clearRegistration(userId: userId);
}

@pragma('vm:entry-point')
void notificationTapCallback(NotificationResponse response) {
  DefaultNotificationEngine.instance
      .handleNotificationPayload(response.payload);
}

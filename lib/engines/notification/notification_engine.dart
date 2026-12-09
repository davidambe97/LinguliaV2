import 'package:LingoMate/engines/notification/notification_prefs.dart';

/// Notification Engine — vocab / retention / continuation / weekly / streak.
abstract class NotificationEngine {
  Future<void> init();

  Future<NotificationPrefs> loadPreferences();

  Future<void> syncPreferences(NotificationPrefs prefs, {String? userId});

  /// Cancel obsolete managed reminders, then schedule everything that still
  /// applies for [userId] (honours push toggle + quiet/active window).
  Future<void> scheduleForUser(String userId);

  Future<void> cancelAll(String userId);

  /// Optional 15-minute "Continue" reminder for an unfinished session.
  Future<void> scheduleContinuationReminder({
    required String kind,
    String? sessionId,
    String title,
    String body,
  });

  Future<void> cancelContinuationReminder(String kind);

  Future<void> maybeInitFcm(String userId);

  Future<void> clearFcmRegistration({String? userId});

  Future<void> handleNotificationPayload(String? payload);
}

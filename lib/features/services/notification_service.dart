import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:LingoMate/engines/notification/default_notification_engine.dart';

/// Legacy facade — delegates to [DefaultNotificationEngine].
///
/// Kept so existing Settings / Auth call sites keep compiling. Prefer the
/// engine API for new code.
class NotificationService {
  static FlutterLocalNotificationsPlugin get flutterLocalNotificationsPlugin =>
      DefaultNotificationEngine.instance.plugin;

  static Future<void> onDidReceiveNotification(
    NotificationResponse notificationResponse,
  ) async {
    await DefaultNotificationEngine.instance
        .handleNotificationPayload(notificationResponse.payload);
  }

  static Future<void> init() async {
    await DefaultNotificationEngine.instance.init();
  }

  static Future<void> showInstantNotification(String title, String body) async {
    await flutterLocalNotificationsPlugin.show(
      0,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'instant_notification_channel_id',
          'Instant Notifications',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: 'instant_notification',
    );
  }

  static Future<void> enableNotifications(
    String userID, {
    required int startHour,
    required int endHour,
    required int notificationsPerHour,
    int startMinute = 0,
    int endMinute = 0,
    bool? enabled,
  }) async {
    final engine = DefaultNotificationEngine.instance;
    final current = await engine.loadPreferences();
    final prefs = current.copyWith(
      enabled: enabled ?? true,
      startHour: startHour,
      startMinute: startMinute,
      endHour: endHour,
      endMinute: endMinute,
      notificationsPerHour: notificationsPerHour,
    );
    await engine.syncPreferences(prefs, userId: userID);
    await engine.scheduleForUser(userID);
  }

  static Future<void> disableNotifications() async {
    final engine = DefaultNotificationEngine.instance;
    final current = await engine.loadPreferences();
    await engine.syncPreferences(current.copyWith(enabled: false));
    await engine.cancelAll('');
    await engine.clearFcmRegistration();
  }

  static Future<void> scheduleNotification(
    int id,
    String title,
    String body,
    DateTime scheduledTime,
  ) async {
    await flutterLocalNotificationsPlugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(scheduledTime, tz.local),
      const NotificationDetails(
        iOS: DarwinNotificationDetails(),
        android: AndroidNotificationDetails(
          'reminder_channel',
          'Reminder Channel',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }
}

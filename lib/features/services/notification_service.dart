import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  static Future<void> onDidReceiveNotification(NotificationResponse notificationResponse) async {
    print("Notification receive");
  }

  static Future<void> init() async {
    const AndroidInitializationSettings androidInitializationSettings =
    AndroidInitializationSettings("@mipmap/ic_launcher");
    const DarwinInitializationSettings iOSInitializationSettings = DarwinInitializationSettings();

    const InitializationSettings initializationSettings = InitializationSettings(
      android: androidInitializationSettings,
      iOS: iOSInitializationSettings,
    );
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: onDidReceiveNotification,
      onDidReceiveBackgroundNotificationResponse: onDidReceiveNotification,
    );

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static Future<void> showInstantNotification(String title, String body) async {
    const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: AndroidNotificationDetails(
          'instant_notification_channel_id',
          'Instant Notifications',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails());

    await flutterLocalNotificationsPlugin.show(
      0,
      title,
      body,
      platformChannelSpecifics,
      payload: 'instant_notification',
    );
  }

  static Future<List<String>> _fetchPhrases(String userID) async {
    try {
      final phrasesCollection = FirebaseFirestore.instance
          .collection('users')
          .doc(userID)
          .collection('phrases');
      final snapshot = await phrasesCollection.get();

      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs
            .where((doc) => doc.data()['archived'] != true)
            .map((doc) => doc.data()['phrase'] as String)
            .where((phrase) => phrase.trim().isNotEmpty)
            .toList();
      }
    } catch (e) {
      print("Error fetching phrases: $e");
    }
    return [];
  }

  //6 Every hour
  static Future<void> enableNotifications(String userID, {required int startHour, required int endHour, required int notificationsPerHour}) async {
    try {
      // Fetch user phrases
      final List<String> phrases = await _fetchPhrases(userID);

      if (phrases.isEmpty) {
        print("No phrases available to schedule notifications.");
        return;
      }

      // Shuffle phrases for randomness
      phrases.shuffle();
      DateTime now = DateTime.now();
      int notificationId = 0;

      // Send a test notification immediately
      final String testPhrase = phrases.first;
      await flutterLocalNotificationsPlugin.show(
        0, // Test notification ID
        "Test Notification",
        testPhrase,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'test_notification_channel',
            'Test Notifications',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
      print("Test notification sent: $testPhrase");

      // Schedule 6 notifications per hour
      for (int hour = startHour; hour < endHour; hour++) {
        DateTime hourStart = DateTime(now.year, now.month, now.day, hour);

        for (int i = 0; i < 6; i++) {
          // Schedule each notification at a random minute within the hour
          int randomMinute = Random().nextInt(60);
          DateTime scheduledTime = hourStart.add(Duration(minutes: randomMinute));

          // Wrap around phrase index to avoid out-of-bounds
          final String phrase = phrases[notificationId % phrases.length];

          await flutterLocalNotificationsPlugin.zonedSchedule(
            notificationId,
            "Daily Phrase",
            phrase,
            tz.TZDateTime.from(scheduledTime, tz.local),
            const NotificationDetails(
              android: AndroidNotificationDetails(
                'hourly_reminder_channel',
                'Hourly Reminders',
                importance: Importance.high,
                priority: Priority.high,
              ),
            ),
            uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.dateAndTime,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          );

          print("Scheduled notification #$notificationId at $scheduledTime with phrase: $phrase");
          notificationId++;
        }
      }

      print("All notifications scheduled for the day.");
    } catch (e) {
      print("Error scheduling notifications: $e");
    }
  }



  // New: Disable Notifications
  static Future<void> disableNotifications() async {
    try {
      await flutterLocalNotificationsPlugin.cancelAll(); // Cancel all notifications
      print("All notifications have been canceled.");
    } catch (e) {
      print("Error disabling notifications: $e");
    }
  }

  static Future<void> scheduleNotification(int id, String title, String body, DateTime scheduledTime) async {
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
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dateAndTime, androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }
}
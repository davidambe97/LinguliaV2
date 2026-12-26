/*
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:LingoMate/features/services/notification_service.dart';
import 'package:LingoMate/features/settings/next_notification.dart';

class NotificationFrequencyPage extends StatefulWidget {
  static const String id = 'notification_frequency_page';

  @override
  _NotificationFrequencyPageState createState() =>
      _NotificationFrequencyPageState();
}

class _NotificationFrequencyPageState
    extends State<NotificationFrequencyPage> {
  bool _isNotificationsEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadNotificationState();
  }

  // Load saved state from SharedPreferences
  Future<void> _loadNotificationState() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isNotificationsEnabled = prefs.getBool('notificationsEnabled') ?? false;
    });
  }

  // Save state to SharedPreferences
  Future<void> _saveNotificationState(bool isEnabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notificationsEnabled', isEnabled);
  }

  // Handle toggle switch
  void _handleToggle(bool value) async {
    setState(() {
      _isNotificationsEnabled = value;
    });

    await _saveNotificationState(value);

    if (value) {
      // Enable notifications
      await NotificationService().enableNotifications();
      Navigator.pop(context, true); // Pass `true` to indicate notifications are enabled
    } else {
      // Disable notifications
      await NotificationService().disableNotifications();
      Navigator.pop(context, false); // Pass `false` to indicate notifications are disabled
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: true,
        title: Text("Notification Settings"),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Enable Daily Phrase Notifications",
              style: TextStyle(fontSize: 20),
            ),
            Switch(
              value: _isNotificationsEnabled,
              onChanged: _handleToggle,
            ),
*/
/*
            NextNotificationWidget(notificationIntervalMinutes: 2), // Example interval, allows user to see next notification.
*//*

          ],
        ),
      ),
    );
  }
}
*/

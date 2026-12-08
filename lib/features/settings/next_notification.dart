import 'package:flutter/material.dart';

class NextNotificationWidget extends StatelessWidget {
  final int notificationIntervalMinutes;

  const NextNotificationWidget({required this.notificationIntervalMinutes});

  @override
  Widget build(BuildContext context) {
    final nextNotification = DateTime.now().add(Duration(minutes: notificationIntervalMinutes));

    return Column(
      children: [
        Text(
          "Next Notification Scheduled At:",
          style: TextStyle(fontSize: 18),
        ),
        Text(
          "${nextNotification.hour}:${nextNotification.minute} on ${nextNotification.day}/${nextNotification.month}/${nextNotification.year}",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

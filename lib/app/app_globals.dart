import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:LingoMate/engines/notification/default_notification_engine.dart';

/// Shared with [DefaultNotificationEngine] so cancel-all / taps stay consistent.
FlutterLocalNotificationsPlugin get flutterLocalNotificationsPlugin =>
    DefaultNotificationEngine.instance.plugin;
final navigatorKey = GlobalKey<NavigatorState>();

/// Shown when a required service (e.g. Firebase web) failed to initialize.
class ServiceUnavailableScreen extends StatelessWidget {
  const ServiceUnavailableScreen({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

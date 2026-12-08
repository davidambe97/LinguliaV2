import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:LingoMate/app/lingulia_app.dart';
import 'package:LingoMate/core/config/app_env.dart';
import 'package:LingoMate/features/services/notification_service.dart';
import 'package:LingoMate/firebase_options.dart';
import 'package:LingoMate/theme/theme_controller.dart';
import 'package:flutter_native_timezone/flutter_native_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

export 'package:LingoMate/app/app_globals.dart'
    show flutterLocalNotificationsPlugin, navigatorKey, ServiceUnavailableScreen;

Future<String> _getDeviceTimezone() async {
  try {
    return await FlutterNativeTimezone.getLocalTimezone();
  } catch (e) {
    print("Error fetching device timezone: $e");
    return 'UTC';
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseInitialized = false;
  var notificationsInitialized = false;

  debugPrint(
      'Lingulia env=${AppEnv.label} project=${AppEnv.firebaseProjectLabel}');

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseInitialized = true;
  } catch (e, st) {
    debugPrint('Firebase.initializeApp failed: $e\n$st');
  }

  try {
    await NotificationService.init();
    notificationsInitialized = true;
  } catch (e, st) {
    debugPrint('NotificationService.init failed: $e\n$st');
  }

  tz.initializeTimeZones();
  final timezone = await _getDeviceTimezone();
  try {
    tz.setLocalLocation(tz.getLocation(timezone));
    print("Timezone successfully set to: $timezone");
  } catch (e) {
    print("Failed to set timezone. Defaulting to UTC: $e");
    tz.setLocalLocation(tz.getLocation('UTC'));
  }

  try {
    final prefs = await SharedPreferences.getInstance();
    final startHour = prefs.getInt('startHour') ?? 8;
    final endHour = prefs.getInt('endHour') ?? 23;

    final user = firebaseInitialized ? FirebaseAuth.instance.currentUser : null;
    if (!notificationsInitialized) {
      debugPrint(
          'Skipping notification scheduling: notifications are unavailable.');
    } else if (user != null) {
      await NotificationService.enableNotifications(
        user.uid,
        startHour: startHour,
        endHour: endHour,
        notificationsPerHour: 2,
      );
    } else {
      debugPrint('No logged-in user yet; skipping notification scheduling.');
    }
  } catch (e, st) {
    debugPrint('Startup prefs/notifications skipped: $e\n$st');
  }

  try {
    await themeController.load();
  } catch (e, st) {
    debugPrint(
        'themeController.load failed; continuing with defaults: $e\n$st');
  }

  runApp(
    LinguliaApp(
      firebaseInitialized: firebaseInitialized,
      notificationsInitialized: notificationsInitialized,
    ),
  );
}

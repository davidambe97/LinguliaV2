import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:LingoMate/app/lingulia_app.dart';
import 'package:LingoMate/core/config/app_env.dart';
import 'package:LingoMate/engines/notification/default_notification_engine.dart';
import 'package:LingoMate/firebase_options.dart';
import 'package:LingoMate/theme/theme_controller.dart';
import 'package:flutter_native_timezone/flutter_native_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

export 'package:LingoMate/app/app_globals.dart'
    show flutterLocalNotificationsPlugin, navigatorKey, ServiceUnavailableScreen;

StreamSubscription<User?>? _authNotificationSub;

Future<String> _getDeviceTimezone() async {
  try {
    return await FlutterNativeTimezone.getLocalTimezone();
  } catch (e) {
    debugPrint('Error fetching device timezone: $e');
    return 'UTC';
  }
}

Future<void> _syncNotificationsForUser(
  String? uid, {
  required bool notificationsInitialized,
}) async {
  if (!notificationsInitialized) return;
  final engine = DefaultNotificationEngine.instance;
  if (uid == null || uid.isEmpty) {
    await engine.cancelAll('');
    await engine.clearFcmRegistration();
    return;
  }
  final prefs = await engine.loadPreferences();
  if (prefs.enabled) {
    await engine.scheduleForUser(uid);
  } else {
    await engine.cancelAll(uid);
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
    await DefaultNotificationEngine.instance.init();
    notificationsInitialized = true;
  } catch (e, st) {
    notificationsInitialized = false;
    debugPrint('NotificationEngine.init failed: $e\n$st');
  }

  tz.initializeTimeZones();
  final timezone = await _getDeviceTimezone();
  try {
    tz.setLocalLocation(tz.getLocation(timezone));
    debugPrint('Timezone successfully set to: $timezone');
  } catch (e) {
    debugPrint('Failed to set timezone. Defaulting to UTC: $e');
    tz.setLocalLocation(tz.getLocation('UTC'));
  }

  try {
    final user = firebaseInitialized ? FirebaseAuth.instance.currentUser : null;
    await _syncNotificationsForUser(
      user?.uid,
      notificationsInitialized: notificationsInitialized,
    );
  } catch (e, st) {
    debugPrint('Startup prefs/notifications skipped: $e\n$st');
  }

  if (firebaseInitialized && notificationsInitialized) {
    await _authNotificationSub?.cancel();
    _authNotificationSub =
        FirebaseAuth.instance.authStateChanges().listen((user) async {
      try {
        await _syncNotificationsForUser(
          user?.uid,
          notificationsInitialized: true,
        );
      } catch (e, st) {
        debugPrint('auth notification sync failed: $e\n$st');
      }
    });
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

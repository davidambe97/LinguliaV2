import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:LingoMate/UI/Settings/forgotPassword.dart';
import 'package:LingoMate/UI/PhraseManagement/PhraseHistoryScreen.dart';
import 'package:LingoMate/UI/Home/AppSettingsNew.dart';
import 'package:LingoMate/UI/Home/Home.dart';
import 'package:LingoMate/UI/Home/Login.dart';
import 'package:LingoMate/UI/Home/RegistrationPage.dart';
import 'package:LingoMate/UI/Home/PhraseManagement.dart';
import 'package:LingoMate/UI/Home/TranslationScreen.dart';
import 'package:LingoMate/UI/Home/Welcome.dart';
import 'package:LingoMate/firebase_options.dart';
import 'package:flutter_native_timezone/flutter_native_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'UI/Services/notificationService.dart';
import 'UI/Settings/screenSettings.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();
final navigatorKey = GlobalKey<NavigatorState>();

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

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e, st) {
    debugPrint('Firebase.initializeApp failed; continuing for UI preview: $e\n$st');
  }

  try {
    await NotificationService.init();
  } catch (e, st) {
    debugPrint('NotificationService.init failed (expected on web): $e\n$st');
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

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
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

  runApp(LanguageLearning());
}

class LanguageLearning extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey, // you created it—use it
      debugShowCheckedModeBanner: false,
      home: WelcomeScreen(),
      routes: {
        WelcomeScreen.id: (context) => WelcomeScreen(),
        HomeScreen.id: (context) => HomeScreen(),
        LoginScreen.id: (context) => LoginScreen(),
        NotificationSettingsScreen.id: (context) => NotificationSettingsScreen(),
        RegistrationPage.id: (context) => RegistrationPage(),
        PhraseManagementScreen.id: (context) => PhraseManagementScreen(),
        AppSettings.id: (context) => AppSettings(),
        TranslationsPage.id: (context) => TranslationsPage(),
        PhraseHistoryScreen.id: (context) => PhraseHistoryScreen(),
        ForgotPasswordScreen.id: (context) => ForgotPasswordScreen(),
      },
    );
  }
}

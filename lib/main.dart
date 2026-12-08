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
  var firebaseInitialized = false;
  var notificationsInitialized = false;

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

  runApp(
    LanguageLearning(
      firebaseInitialized: firebaseInitialized,
      notificationsInitialized: notificationsInitialized,
    ),
  );
}

class LanguageLearning extends StatelessWidget {
  const LanguageLearning({
    super.key,
    required this.firebaseInitialized,
    required this.notificationsInitialized,
  });

  final bool firebaseInitialized;
  final bool notificationsInitialized;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey, // you created it—use it
      debugShowCheckedModeBanner: false,
      home: WelcomeScreen(firebaseInitialized: firebaseInitialized),
      routes: {
        WelcomeScreen.id: (context) =>
            WelcomeScreen(firebaseInitialized: firebaseInitialized),
        HomeScreen.id: (context) => HomeScreen(),
        LoginScreen.id: (context) => firebaseInitialized
            ? LoginScreen()
            : const ServiceUnavailableScreen(
                title: 'Login unavailable',
                message: 'No Firebase Web app is configured.\n\n'
                    'Your project (central-octane-440120-e8 / 903750963518) '
                    'currently has iOS + Android apps only. Web login needs a '
                    'Web app (appId like 1:…:web:…).\n\n'
                    'Do this:\n'
                    '1) Firebase Console → Project settings → Your apps\n'
                    '2) Add app → Web (</>)\n'
                    '3) Copy apiKey, appId, messagingSenderId, projectId, '
                    'authDomain, storageBucket\n'
                    '4) Either paste into lib/firebase_options.dart or restart '
                    'preview with FIREBASE_WEB_* dart-defines\n'
                    '(or run: flutterfire configure and select Web)\n\n'
                    'Do not reuse the iOS or Android appId for web.',
              ),
        NotificationSettingsScreen.id: (context) =>
            NotificationSettingsScreen(),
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

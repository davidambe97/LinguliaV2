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
import 'package:LingoMate/theme/theme_controller.dart';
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

  try {
    await themeController.load();
  } catch (e, st) {
    debugPrint(
        'themeController.load failed; continuing with defaults: $e\n$st');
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
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: themeController.lightTheme,
          darkTheme: themeController.darkTheme,
          themeMode: themeController.mode,
          home: themeController.previewScreen == 'settings'
              ? AppSettings(firebaseInitialized: firebaseInitialized)
              : WelcomeScreen(firebaseInitialized: firebaseInitialized),
          routes: {
            WelcomeScreen.id: (context) =>
                WelcomeScreen(firebaseInitialized: firebaseInitialized),
            HomeScreen.id: (context) => _authRequiredScreen(
                  firebaseInitialized: firebaseInitialized,
                  builder: () => HomeScreen(),
                ),
            LoginScreen.id: (context) => firebaseInitialized
                ? LoginScreen()
                : const ServiceUnavailableScreen(
                    title: 'Login unavailable',
                    message:
                        'Firebase failed to initialize for this build. Check web Firebase config.',
                  ),
            NotificationSettingsScreen.id: (context) =>
                NotificationSettingsScreen(),
            RegistrationPage.id: (context) => firebaseInitialized
                ? RegistrationPage()
                : const ServiceUnavailableScreen(
                    title: 'Registration unavailable',
                    message: 'Firebase is not available in this build.',
                  ),
            PhraseManagementScreen.id: (context) => _authRequiredScreen(
                  firebaseInitialized: firebaseInitialized,
                  builder: () => PhraseManagementScreen(),
                ),
            AppSettings.id: (context) =>
                AppSettings(firebaseInitialized: firebaseInitialized),
            TranslationsPage.id: (context) => TranslationsPage(),
            PhraseHistoryScreen.id: (context) => _authRequiredScreen(
                  firebaseInitialized: firebaseInitialized,
                  builder: () => PhraseHistoryScreen(),
                ),
            ForgotPasswordScreen.id: (context) => firebaseInitialized
                ? ForgotPasswordScreen()
                : const ServiceUnavailableScreen(
                    title: 'Password reset unavailable',
                    message: 'Firebase is not available in this build.',
                  ),
          },
        );
      },
    );
  }
}

Widget _authRequiredScreen({
  required bool firebaseInitialized,
  required Widget Function() builder,
}) {
  if (!firebaseInitialized) {
    return const ServiceUnavailableScreen(
      title: 'Unavailable',
      message: 'Firebase is not available in this build.',
    );
  }
  if (FirebaseAuth.instance.currentUser == null) {
    return const ServiceUnavailableScreen(
      title: 'Sign in required',
      message: 'Please sign in to open this screen.',
    );
  }
  return builder();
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

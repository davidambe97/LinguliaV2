import 'package:flutter/material.dart';

import 'package:LingoMate/core/auth/auth_gate.dart';
import 'package:LingoMate/core/theme/theme_wiring.dart';
import 'package:LingoMate/features/auth/forgot_password_screen.dart';
import 'package:LingoMate/features/auth/login_screen.dart';
import 'package:LingoMate/features/auth/registration_page.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_history_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/features/phrase_management/translation_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/settings/notification_settings_screen.dart';
import 'package:LingoMate/app/app_globals.dart';

/// Root MaterialApp. Theme wiring uses [themeController] placeholder until
/// PR #2 (`lib/theme/theme_controller.dart`) is merged — then swap the import.
class LinguliaApp extends StatelessWidget {
  const LinguliaApp({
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
          home: WelcomeScreen(firebaseInitialized: firebaseInitialized),
          routes: {
            WelcomeScreen.id: (context) =>
                WelcomeScreen(firebaseInitialized: firebaseInitialized),
            HomeScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: HomeScreen(),
                ),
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
            NotificationSettingsScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: NotificationSettingsScreen(),
                ),
            RegistrationPage.id: (context) => RegistrationPage(),
            PhraseManagementScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: PhraseManagementScreen(),
                ),
            AppSettings.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: AppSettings(),
                ),
            TranslationsPage.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: TranslationsPage(),
                ),
            PhraseHistoryScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: PhraseHistoryScreen(),
                ),
            ForgotPasswordScreen.id: (context) => ForgotPasswordScreen(),
          },
        );
      },
    );
  }
}

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/features/auth/forgot_password_screen.dart';
import 'package:LingoMate/features/auth/login_screen.dart';
import 'package:LingoMate/features/auth/registration_page.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';

/// Wraps a screen so unsigned users are sent to Login.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.child,
    this.firebaseInitialized = true,
  });

  final Widget child;
  final bool firebaseInitialized;

  @override
  Widget build(BuildContext context) {
    if (!firebaseInitialized) {
      return child;
    }

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data ?? FirebaseAuth.instance.currentUser;
        if (user == null) {
          return LoginScreen();
        }
        return child;
      },
    );
  }
}

/// Builder helper for named routes that require a signed-in user.
Widget requireAuth(
  BuildContext context,
  Widget Function(BuildContext context) builder, {
  bool firebaseInitialized = true,
}) {
  if (!firebaseInitialized) {
    return builder(context);
  }
  if (FirebaseAuth.instance.currentUser == null) {
    return LoginScreen();
  }
  return builder(context);
}

/// Public routes that must not require auth.
bool isPublicRoute(String? name) {
  const public = {
    WelcomeScreen.id,
    LoginScreen.id,
    RegistrationPage.id,
    ForgotPasswordScreen.id,
  };
  return name != null && public.contains(name);
}

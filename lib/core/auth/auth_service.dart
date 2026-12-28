import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/notification/default_notification_engine.dart';

/// Owns Firebase Auth session helpers (sign-out, current user).
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();
  bool get isSignedIn => _auth.currentUser != null;

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = credential.user?.uid;
    if (uid != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final key = _signupHelpKey(uid);
        // Only successful account creation queues the guide. Missing keys on
        // older accounts are not treated as an unseen guide.
        if (!prefs.containsKey(key)) {
          await prefs.setBool(key, false);
        }
      } catch (e) {
        debugPrint('AuthService: could not queue signup help: $e');
      }
    }
    return credential;
  }

  static String _signupHelpKey(String uid) => 'signupHelpSeen.$uid';

  Future<bool> hasPendingSignupHelp(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_signupHelpKey(uid)) == false;
  }

  Future<void> markSignupHelpSeen(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_signupHelpKey(uid), true);
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Signs out, clears stay-signed-in preference, cancels managed schedules.
  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    try {
      final engine = DefaultNotificationEngine.instance;
      await engine.cancelAll(uid ?? '');
      await engine.clearFcmRegistration(userId: uid);
    } catch (e, st) {
      debugPrint('AuthService.signOut: cancel notifications failed: $e\n$st');
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('staySignedIn', false);
    } catch (e, st) {
      debugPrint('AuthService.signOut: clear prefs failed: $e\n$st');
    }

    await _auth.signOut();
  }
}

final authService = AuthService();

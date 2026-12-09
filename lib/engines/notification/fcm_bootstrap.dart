import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Soft-fail FCM bootstrap. Never throws into app startup.
///
/// Web is skipped: messaging needs a VAPID key + service worker that this
/// project does not ship yet; enabling it would break the web build/runtime.
class FcmBootstrap {
  FcmBootstrap({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;

  Future<void> maybeInit(String userId) async {
    if (userId.isEmpty) return;
    if (kIsWeb) {
      debugPrint('FcmBootstrap: skipped on web (no VAPID / SW yet).');
      return;
    }

    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e, st) {
      debugPrint('FcmBootstrap: permission failed: $e\n$st');
    }

    try {
      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveToken(userId, token);
      }
    } catch (e, st) {
      debugPrint('FcmBootstrap: getToken failed: $e\n$st');
    }

    try {
      _messaging.onTokenRefresh.listen((token) async {
        try {
          await _saveToken(userId, token);
        } catch (e, st) {
          debugPrint('FcmBootstrap: token refresh save failed: $e\n$st');
        }
      });
    } catch (e, st) {
      debugPrint('FcmBootstrap: onTokenRefresh failed: $e\n$st');
    }
  }

  Future<void> _saveToken(String userId, String token) async {
    final userRef = _firestore.collection('users').doc(userId);
    // Legacy field kept for older Cloud Function paths.
    await userRef.set({'fcmToken': token}, SetOptions(merge: true));

    final deviceId = _deviceDocId();
    await userRef.collection('devices').doc(deviceId).set({
      'fcmToken': token,
      'platform': defaultTargetPlatform.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  String _deviceDocId() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.macOS:
        return 'macos';
      default:
        return 'mobile';
    }
  }
}

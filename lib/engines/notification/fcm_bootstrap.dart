import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/core/config/app_env.dart';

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

  StreamSubscription<String>? _tokenRefreshSub;
  String? _activeUserId;
  String? _cachedDeviceId;

  Future<void> maybeInit(String userId) async {
    if (userId.isEmpty) return;
    if (kIsWeb) {
      debugPrint('FcmBootstrap: skipped on web (no VAPID / SW yet).');
      return;
    }
    if (AppEnv.isPreviewLaunch) {
      debugPrint('FcmBootstrap: skipped during PREVIEW_SCREEN launch.');
      return;
    }

    _activeUserId = userId;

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
      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = _messaging.onTokenRefresh.listen((token) async {
        final uid = _activeUserId;
        if (uid == null || uid.isEmpty) return;
        try {
          await _saveToken(uid, token);
        } catch (e, st) {
          debugPrint('FcmBootstrap: token refresh save failed: $e\n$st');
        }
      });
    } catch (e, st) {
      debugPrint('FcmBootstrap: onTokenRefresh failed: $e\n$st');
    }
  }

  /// Drop local FCM registration + Firestore device/token for this device.
  Future<void> clearRegistration({String? userId}) async {
    final uid = userId ?? _activeUserId;
    _activeUserId = null;
    try {
      await _tokenRefreshSub?.cancel();
    } catch (_) {}
    _tokenRefreshSub = null;

    if (kIsWeb || uid == null || uid.isEmpty) return;

    try {
      await _messaging.deleteToken();
    } catch (e, st) {
      debugPrint('FcmBootstrap: deleteToken failed: $e\n$st');
    }

    try {
      final deviceId = await _deviceDocId();
      final batch = _firestore.batch();
      final userRef = _firestore.collection('users').doc(uid);
      batch.set(
        userRef,
        {'fcmToken': FieldValue.delete()},
        SetOptions(merge: true),
      );
      batch.delete(userRef.collection('devices').doc(deviceId));
      // Also remove legacy platform-keyed docs from earlier builds.
      batch.delete(userRef.collection('devices').doc(_platformKey()));
      await batch.commit();
    } catch (e, st) {
      debugPrint('FcmBootstrap: clearRegistration firestore failed: $e\n$st');
    }
  }

  Future<void> _saveToken(String userId, String token) async {
    final deviceId = await _deviceDocId();
    final userRef = _firestore.collection('users').doc(userId);
    final deviceRef = userRef.collection('devices').doc(deviceId);
    final batch = _firestore.batch();
    batch.set(userRef, {'fcmToken': token}, SetOptions(merge: true));
    batch.set(
      deviceRef,
      {
        'fcmToken': token,
        'platform': defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<String> _deviceDocId() async {
    if (_cachedDeviceId != null) return _cachedDeviceId!;
    final prefs = await SharedPreferences.getInstance();
    const key = 'lingulia_fcm_device_id';
    var id = prefs.getString(key);
    if (id == null || id.isEmpty) {
      final rand = Random.secure();
      id = List.generate(16, (_) => rand.nextInt(16).toRadixString(16)).join();
      await prefs.setString(key, id);
    }
    _cachedDeviceId = '${_platformKey()}_$id';
    return _cachedDeviceId!;
  }

  String _platformKey() {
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

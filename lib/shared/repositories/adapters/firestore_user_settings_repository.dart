import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/shared/models/user_profile.dart';
import 'package:LingoMate/shared/repositories/user_settings_repository.dart';

class FirestoreUserSettingsRepository implements UserSettingsRepository {
  FirestoreUserSettingsRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  @override
  Future<UserProfile?> getProfile(String uid) async {
    final snap = await _userDoc(uid).get();
    if (!snap.exists) return null;
    return UserProfile.fromFirestore(uid, snap.data());
  }

  @override
  Future<void> upsertProfile(UserProfile profile) {
    return _userDoc(profile.id).set(
      profile.toFirestore(),
      SetOptions(merge: true),
    );
  }

  @override
  Future<Map<String, dynamic>> getLocalNotificationPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'pushNotifications': prefs.getBool('pushNotifications') ?? true,
      'startHour': prefs.getInt('startHour') ?? 8,
      'endHour': prefs.getInt('endHour') ?? 23,
      'notificationsPerHour': prefs.getInt('notificationsPerHour') ?? 2,
    };
  }

  @override
  Future<void> saveLocalNotificationPrefs({
    required bool pushNotifications,
    required int startHour,
    required int endHour,
    required int notificationsPerHour,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pushNotifications', pushNotifications);
    await prefs.setInt('startHour', startHour);
    await prefs.setInt('endHour', endHour);
    await prefs.setInt('notificationsPerHour', notificationsPerHour);
  }
}

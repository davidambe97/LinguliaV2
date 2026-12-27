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

  static const defaultMainLanguage = 'en';

  Future<String> getMainLanguage(String uid) async {
    final snapshot = await _userDoc(uid).get();
    return _mainLanguage(snapshot.data());
  }

  Stream<String> watchMainLanguage(String uid) => _userDoc(uid)
      .snapshots(includeMetadataChanges: true)
      .where((doc) => doc.exists || !doc.metadata.isFromCache)
      .map((doc) => _mainLanguage(doc.data()))
      .distinct();

  String _mainLanguage(Map<String, dynamic>? data) {
    final value = data?['mainLanguage'] ?? data?['mainLanguageCode'];
    return value is String && value.trim().isNotEmpty
        ? value.trim().toLowerCase()
        : defaultMainLanguage;
  }

  Future<void> setMainLanguage(String uid, String code) => _userDoc(uid).set(
        {'mainLanguage': code},
        SetOptions(merge: true),
      );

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
      // Opt-in default matches Notification Settings UI.
      'pushNotifications': prefs.getBool('pushNotifications') ?? false,
      'startHour': prefs.getInt('startHour') ?? 8,
      'startMinute': prefs.getInt('startMinute') ?? 0,
      'endHour': prefs.getInt('endHour') ?? 21,
      'endMinute': prefs.getInt('endMinute') ?? 0,
      'notificationsPerHour': prefs.getInt('notificationsPerHour') ?? 2,
    };
  }

  @override
  Future<void> saveLocalNotificationPrefs({
    required bool pushNotifications,
    required int startHour,
    required int endHour,
    required int notificationsPerHour,
    int startMinute = 0,
    int endMinute = 0,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pushNotifications', pushNotifications);
    await prefs.setInt('startHour', startHour);
    await prefs.setInt('startMinute', startMinute);
    await prefs.setInt('endHour', endHour);
    await prefs.setInt('endMinute', endMinute);
    await prefs.setInt('notificationsPerHour', notificationsPerHour);
  }
}

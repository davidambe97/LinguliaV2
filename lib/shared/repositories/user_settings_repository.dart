import 'package:LingoMate/shared/models/user_profile.dart';

/// User profile + settings contract.
///
/// Phase 2: profile can be upserted on `users/{uid}`; notification prefs remain
/// in SharedPreferences until Phase 9 moves them to Firestore settings.
abstract class UserSettingsRepository {
  Future<UserProfile?> getProfile(String uid);

  Future<void> upsertProfile(UserProfile profile);

  Future<Map<String, dynamic>> getLocalNotificationPrefs();

  Future<void> saveLocalNotificationPrefs({
    required bool pushNotifications,
    required int startHour,
    required int endHour,
    required int notificationsPerHour,
    int startMinute = 0,
    int endMinute = 0,
  });
}

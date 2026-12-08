/// Notification Engine interface (Phase 9).
abstract class NotificationEngine {
  Future<void> syncPreferences({
    required String userId,
    required bool enabled,
    required int startHour,
    required int endHour,
    required int notificationsPerHour,
  });

  Future<void> scheduleForUser(String userId);

  Future<void> cancelAll(String userId);
}

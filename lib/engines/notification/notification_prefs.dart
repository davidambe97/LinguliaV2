/// Local notification preferences (SharedPreferences-backed).
class NotificationPrefs {
  const NotificationPrefs({
    this.enabled = false,
    this.startHour = 8,
    this.startMinute = 0,
    this.endHour = 21,
    this.endMinute = 0,
    this.notificationsPerHour = 2,
  });

  final bool enabled;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final int notificationsPerHour;

  static const storageKeys = _Keys();

  int get clampedPerHour => notificationsPerHour.clamp(1, 12);

  /// Active (non-quiet) window start as minutes from midnight.
  int get startMinutes => startHour * 60 + startMinute;

  /// Active window end as minutes from midnight.
  int get endMinutes => endHour * 60 + endMinute;

  /// True when [time] falls inside the allowed notification window.
  bool isWithinActiveWindow(DateTime time) {
    final minutes = time.hour * 60 + time.minute;
    final start = startMinutes;
    final end = endMinutes;
    if (start == end) return true; // treat as always-on
    if (start < end) {
      return minutes >= start && minutes < end;
    }
    // Overnight window (e.g. 22:00 → 06:00).
    return minutes >= start || minutes < end;
  }

  /// Next instant inside the active window at or after [from].
  DateTime nextAllowedTime(DateTime from) {
    if (isWithinActiveWindow(from)) return from;
    final startToday = DateTime(
      from.year,
      from.month,
      from.day,
      startHour,
      startMinute,
    );
    if (startMinutes < endMinutes) {
      // Same-day window: before start → today start; after end → tomorrow start.
      if (from.isBefore(startToday)) return startToday;
      return startToday.add(const Duration(days: 1));
    }
    // Overnight: outside means between end and start same calendar day.
    final endToday = DateTime(
      from.year,
      from.month,
      from.day,
      endHour,
      endMinute,
    );
    if (from.isAfter(endToday) || from.isAtSameMomentAs(endToday)) {
      return startToday;
    }
    // from is before end → already in overnight window (shouldn't reach here).
    return from;
  }

  NotificationPrefs copyWith({
    bool? enabled,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    int? notificationsPerHour,
  }) {
    return NotificationPrefs(
      enabled: enabled ?? this.enabled,
      startHour: startHour ?? this.startHour,
      startMinute: startMinute ?? this.startMinute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      notificationsPerHour:
          notificationsPerHour ?? this.notificationsPerHour,
    );
  }

  Map<String, dynamic> toMap() => {
        'pushNotifications': enabled,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
        'notificationsPerHour': notificationsPerHour,
      };

  factory NotificationPrefs.fromMap(Map<String, dynamic> map) {
    return NotificationPrefs(
      enabled: map['pushNotifications'] as bool? ?? false,
      startHour: map['startHour'] as int? ?? 8,
      startMinute: map['startMinute'] as int? ?? 0,
      endHour: map['endHour'] as int? ?? 21,
      endMinute: map['endMinute'] as int? ?? 0,
      notificationsPerHour: map['notificationsPerHour'] as int? ?? 2,
    );
  }
}

class _Keys {
  const _Keys();

  String get pushNotifications => 'pushNotifications';
  String get startHour => 'startHour';
  String get startMinute => 'startMinute';
  String get endHour => 'endHour';
  String get endMinute => 'endMinute';
  String get notificationsPerHour => 'notificationsPerHour';
}

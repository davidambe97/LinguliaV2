/// New → Mastered spaced-repetition ladder (architecture Phase 6).
///
/// Levels map onto [Mastery.level]. Interval days drive [Mastery.nextReviewAt]
/// after a successful recall; failures step back toward New.
enum MasteryStage {
  neu,
  learning,
  familiar,
  known,
  strong,
  mastered,
}

extension MasteryStageX on MasteryStage {
  int get level {
    switch (this) {
      case MasteryStage.neu:
        return 0;
      case MasteryStage.learning:
        return 1;
      case MasteryStage.familiar:
        return 2;
      case MasteryStage.known:
        return 3;
      case MasteryStage.strong:
        return 4;
      case MasteryStage.mastered:
        return 5;
    }
  }

  /// Display label (New → Mastered).
  String get label {
    switch (this) {
      case MasteryStage.neu:
        return 'New';
      case MasteryStage.learning:
        return 'Learning';
      case MasteryStage.familiar:
        return 'Familiar';
      case MasteryStage.known:
        return 'Known';
      case MasteryStage.strong:
        return 'Strong';
      case MasteryStage.mastered:
        return 'Mastered';
    }
  }

  /// Days until next review after a successful recall at this stage.
  int get intervalDays {
    switch (this) {
      case MasteryStage.neu:
        return 0;
      case MasteryStage.learning:
        return 1;
      case MasteryStage.familiar:
        return 3;
      case MasteryStage.known:
        return 7;
      case MasteryStage.strong:
        return 14;
      case MasteryStage.mastered:
        return 30;
    }
  }

  static MasteryStage fromLevel(int level) {
    final clamped = level.clamp(0, 5).toInt();
    return MasteryStage.values.firstWhere((s) => s.level == clamped);
  }
}

/// Shared scheduling helpers for the Retention Engine.
class MasteryLadder {
  const MasteryLadder._();

  static const int minLevel = 0;
  static const int maxLevel = 5;

  /// Interval for a mastery level (New=0 … Mastered=5).
  static int intervalDaysForLevel(int level) =>
      MasteryStageX.fromLevel(level).intervalDays;

  static String labelForLevel(int level) =>
      MasteryStageX.fromLevel(level).label;

  /// SM-2-ish quality 0–5 → next level after a review.
  ///
  /// - 0–1 fail: step back one stage (floor New)
  /// - 2–3 hard: stay
  /// - 4–5 good/easy: advance one stage (cap Mastered)
  static int nextLevel({required int currentLevel, required int quality}) {
    final q = quality.clamp(0, 5).toInt();
    final level = currentLevel.clamp(minLevel, maxLevel).toInt();
    if (q <= 1) return (level - 1).clamp(minLevel, maxLevel).toInt();
    if (q <= 3) return level;
    return (level + 1).clamp(minLevel, maxLevel).toInt();
  }

  /// Next review timestamp from [asOf] using the interval days for [level].
  /// Failed recalls (quality ≤ 1) are due again immediately (same day).
  ///
  /// [minIntervalDays] floors successful schedules (user cadence preference).
  static DateTime nextReviewAt({
    required int level,
    required int quality,
    DateTime? asOf,
    int minIntervalDays = 0,
  }) {
    final now = asOf ?? DateTime.now();
    final q = quality.clamp(0, 5).toInt();
    if (q <= 1) return now;
    final ladderDays = intervalDaysForLevel(level);
    final days = ladderDays < minIntervalDays ? minIntervalDays : ladderDays;
    if (days <= 0) return now;
    return now.add(Duration(days: days));
  }
}

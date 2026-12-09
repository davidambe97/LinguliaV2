/// Aggregate counts for the Phase 5 progress dashboard placeholder.
class ProgressSummary {
  const ProgressSummary({
    this.vocabularyCount = 0,
    this.masteryCount = 0,
    this.learningAtZero = 0,
    this.learningAboveZero = 0,
    this.recentEventCount = 0,
    this.signedIn = false,
    this.unavailable = false,
  });

  final int vocabularyCount;
  final int masteryCount;

  /// Mastery docs still at level 0 (newly initialised).
  final int learningAtZero;

  /// Mastery docs with level > 0 (touched by [ProgressEngine.updateMastery]).
  final int learningAboveZero;

  final int recentEventCount;
  final bool signedIn;

  /// True when a signed-in summary read failed (do not treat zeros as real).
  final bool unavailable;

  static const empty = ProgressSummary();

  static const ProgressSummary signedInUnavailable = ProgressSummary(
    signedIn: true,
    unavailable: true,
  );
}

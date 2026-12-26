import 'package:LingoMate/engines/progress/progress_summary.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';

export 'package:LingoMate/engines/progress/progress_summary.dart';

/// Progress Engine — mastery + learning events (Phase 5+).
///
/// Retention and Games call [updateMastery] / [recordEvent]; AI practice remains
/// out of scope until Phase 8.
abstract class ProgressEngine {
  Future<Mastery> getMastery(String vocabularyId, {String? uid});

  /// Creates a level-0 mastery doc when missing; no-op if already present.
  Future<Mastery> initialiseMastery(String vocabularyId, {String? uid});

  /// Simple mastery bump API for later Retention / Games phases.
  Future<Mastery> updateMastery(
    String vocabularyId, {
    String? uid,
    int levelDelta = 0,
    int repetitionDelta = 0,
    double? easeFactor,
    int? intervalDays,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  });

  Future<void> recordEvent(LearningEvent event, {String? uid});

  Stream<List<LearningEvent>> watchRecentEvents({int limit = 50, String? uid});

  Stream<List<Mastery>> watchMastery({String? uid});

  /// Vocabulary Engine hook when an item is added.
  ///
  /// [boundUid] pins the write to the account that owned the vocabulary
  /// mutation (avoids cross-account writes if auth changes mid-flight).
  Future<void> onVocabularyAdded({
    required String vocabularyId,
    String? languageCode,
    String? surfaceForm,
    String? boundUid,
  });

  /// Vocabulary Engine hook when an item is hard-deleted.
  Future<void> onVocabularyDeleted({
    required String vocabularyId,
    String? languageCode,
    String? boundUid,
  });

  Future<ProgressSummary> getSummary({String? uid});
}

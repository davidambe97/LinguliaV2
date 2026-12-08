import 'package:LingoMate/engines/progress/progress_summary.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';

export 'package:LingoMate/engines/progress/progress_summary.dart';

/// Progress Engine — mastery + learning events (Phase 5).
///
/// SRS scheduling, Hangman, Sudoku, and AI practice remain out of scope.
abstract class ProgressEngine {
  Future<Mastery> getMastery(String vocabularyId);

  /// Creates a level-0 mastery doc when missing; no-op if already present.
  Future<Mastery> initialiseMastery(String vocabularyId);

  /// Simple mastery bump API for later Retention / Games phases.
  Future<Mastery> updateMastery(
    String vocabularyId, {
    int levelDelta = 0,
    int repetitionDelta = 0,
    double? easeFactor,
    int? intervalDays,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  });

  Future<void> recordEvent(LearningEvent event);

  Stream<List<LearningEvent>> watchRecentEvents({int limit = 50});

  /// Vocabulary Engine hook when an item is added.
  Future<void> onVocabularyAdded({
    required String vocabularyId,
    String? languageCode,
    String? surfaceForm,
  });

  /// Vocabulary Engine hook when an item is hard-deleted.
  Future<void> onVocabularyDeleted({
    required String vocabularyId,
    String? languageCode,
  });

  Future<ProgressSummary> getSummary();
}

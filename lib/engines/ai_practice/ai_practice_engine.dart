import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// AI Practice Engine interface (Phase 8 — server-side credentials only).
///
/// Implementations must never write vocabulary surfaceForm/gloss. Mastery and
/// learning events are updated only for verified answers.
abstract class AiPracticeEngine {
  /// Generate a linked-sentence exercise for [vocabularyIds] owned by [userId].
  Future<PracticeExercise> generateExercise({
    required String userId,
    required List<String> vocabularyIds,
    String? promptHint,
    String? practiceLanguage,
    bool forceRefresh = false,
    bool expansionEnabled = true,
  });

  /// Convenience when the caller already loaded vocabulary items.
  Future<PracticeExercise> generateForItems({
    required String userId,
    required List<VocabularyItem> items,
    String? promptHint,
    String? practiceLanguage,
    String? collection,
    bool forceRefresh = false,
    bool expansionEnabled = true,
  });

  PracticeExercise generateSample({
    required List<VocabularyItem> items,
    String? promptHint,
  });

  Future<PracticeExercise> generateSampleForUser({
    required String userId,
    required List<VocabularyItem> items,
    required String practiceLanguage,
    String? promptHint,
    String? collection,
  });

  Future<void> rememberExercise(PracticeExercise exercise);

  Future<List<PracticeExercise>> loadSavedExercises();

  /// Evaluate a single answer without side effects.
  PracticeAnswerResult evaluateAnswer({
    required PracticeQuestion question,
    required String response,
  });

  /// Check answer in place (autosave + verified mastery). Does not advance.
  Future<PracticeSessionState> checkAnswer({
    required PracticeSessionState state,
    required String response,
  });

  /// Advance to the next question, or complete when finished.
  Future<PracticeSessionState> advance(PracticeSessionState state);

  Future<void> saveSession(PracticeSessionState state);

  Future<PracticeSessionState?> loadUnfinishedSession({String? sessionId});

  Future<List<PracticeSessionState>> loadUnfinishedSessions();

  Future<void> discardSession({String? sessionId});

  Future<bool> hasUnfinishedSession();

  /// Complete session and emit practice_completed event once.
  Future<PracticeSessionState> completeSession(PracticeSessionState state);
}

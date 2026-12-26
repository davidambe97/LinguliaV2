import 'package:LingoMate/engines/retention/retention_config.dart';
import 'package:LingoMate/engines/retention/review_question.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

export 'package:LingoMate/engines/retention/mastery_ladder.dart';
export 'package:LingoMate/engines/retention/retention_config.dart';
export 'package:LingoMate/engines/retention/review_question.dart';

/// Retention / spaced-review engine (Phase 6).
abstract class RetentionEngine {
  /// Due vocabulary from mastery intervals (New → Mastered ladder).
  ///
  /// When [applySessionLimit] is true (default), results are capped by
  /// [limit] or `config.wordsPerSession`. Pass false for an uncapped due count.
  Future<List<VocabularyItem>> getDueVocabulary({
    DateTime? asOf,
    RetentionConfig? config,
    int? limit,
    bool applySessionLimit = true,
  });

  /// Alias used by early Phase 6 stubs.
  Future<List<VocabularyItem>> dueForReview({
    DateTime? asOf,
    RetentionConfig? config,
    int? limit,
    bool applySessionLimit = true,
  });

  /// Schedule next review after recall quality (0–5) and update mastery.
  Future<Mastery> scheduleNextReview({
    required String vocabularyId,
    required int quality,
    String? sessionId,
    DateTime? asOf,
    RetentionConfig? config,
  });

  /// Record a review answer: learning event + mastery scheduling.
  Future<Mastery> recordReview({
    required String vocabularyId,
    required int quality,
    String? sessionId,
    String? response,
    bool? correct,
    DateTime? asOf,
    RetentionConfig? config,
  });

  /// Start a review session from due words (MC or typed).
  Future<ReviewSessionState> startSession({
    RetentionConfig? config,
    DateTime? asOf,
  });

  /// Evaluate a response without persisting.
  ReviewAnswerResult evaluateAnswer({
    required ReviewQuestion question,
    required String response,
  });

  /// Persist evaluation via Progress Engine and return updated mastery.
  Future<Mastery> submitAnswer({
    required ReviewQuestion question,
    required String response,
    required String sessionId,
    DateTime? asOf,
    RetentionConfig? config,
  });

  Future<ReviewSessionState?> loadUnfinishedSession();

  Future<void> saveSession(ReviewSessionState state);

  Future<void> clearSession();
}

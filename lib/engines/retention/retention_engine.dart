import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// Retention / spaced-review engine interface (Phase 6).
abstract class RetentionEngine {
  Future<List<VocabularyItem>> dueForReview({DateTime? asOf});

  Future<Mastery> recordReview({
    required String vocabularyId,
    required int quality,
  });
}

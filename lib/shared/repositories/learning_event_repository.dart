import 'package:LingoMate/shared/models/learning_event.dart';

/// Persists learning events under `users/{uid}/learning_events/{eventId}`.
abstract class LearningEventRepository {
  /// Writes [event]; generates a unique id when [LearningEvent.id] is empty.
  /// Returns the persisted event id.
  Future<String> append(LearningEvent event);

  Future<LearningEvent?> getById(String eventId);

  Stream<List<LearningEvent>> watchRecent({int limit = 50});

  Future<List<LearningEvent>> listRecent({int limit = 50});

  Future<int> countApprox({int limit = 500});
}

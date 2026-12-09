import 'package:LingoMate/shared/models/learning_event.dart';

/// Persists learning events under `users/{uid}/learning_events/{eventId}`.
abstract class LearningEventRepository {
  /// Writes [event]; generates a unique id when [LearningEvent.id] is empty.
  /// Returns the persisted event id.
  Future<String> append(LearningEvent event, {String? uid});

  Future<LearningEvent?> getById(String eventId, {String? uid});

  Stream<List<LearningEvent>> watchRecent({int limit = 50, String? uid});

  Future<List<LearningEvent>> listRecent({int limit = 50, String? uid});

  Future<int> countApprox({int limit = 500, String? uid});
}

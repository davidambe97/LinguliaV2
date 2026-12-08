import 'package:LingoMate/shared/models/mastery.dart';

/// Persists mastery under `users/{uid}/mastery/{wordId}`.
abstract class MasteryRepository {
  Future<Mastery?> get(String wordId, {String? uid});

  Future<void> upsert(Mastery mastery, {String? uid});

  /// Atomically apply level/repetition deltas (transactional).
  Future<Mastery> applyDelta(
    String wordId, {
    String? uid,
    int levelDelta = 0,
    int repetitionDelta = 0,
    double? easeFactor,
    int? intervalDays,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  });

  Future<void> delete(String wordId, {String? uid});

  Stream<List<Mastery>> watchAll({String? uid});

  Future<List<Mastery>> listAll({String? uid});

  Future<int> count({String? uid});
}

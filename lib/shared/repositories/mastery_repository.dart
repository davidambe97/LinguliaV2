import 'package:LingoMate/shared/models/mastery.dart';

/// Persists mastery under `users/{uid}/mastery/{wordId}`.
abstract class MasteryRepository {
  Future<Mastery?> get(String wordId);

  Future<void> upsert(Mastery mastery);

  Future<void> delete(String wordId);

  Stream<List<Mastery>> watchAll();

  Future<List<Mastery>> listAll();

  Future<int> count();
}

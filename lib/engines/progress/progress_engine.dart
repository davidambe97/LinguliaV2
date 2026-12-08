import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';

/// Progress Engine interface (Phase 5 — mastery + learning events).
abstract class ProgressEngine {
  Future<Mastery> getMastery(String vocabularyId);

  Future<void> recordEvent(LearningEvent event);

  Stream<List<LearningEvent>> watchRecentEvents({int limit = 50});
}

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/shared/models/mastery.dart';

export 'package:LingoMate/engines/game/game_config.dart';

/// Shared Game Engine contract (Phase 7).
///
/// Games are independent modules on shared Vocabulary + Progress services.
/// Session lifecycle: create → autosave → resume → complete.
abstract class GameEngine<TState> {
  String get gameId;

  /// Create a new unfinished session from personal vocabulary + config.
  Future<TState> createSession({
    required String userId,
    GameLaunchConfig? config,
  });

  /// Persist letter / grid progress for exact restore.
  Future<void> saveSession(TState state);

  /// Resume an unfinished session, or null if none / completed.
  Future<TState?> resumeSession({String? userId});

  /// Mark complete, clear unfinished snapshot, emit learning events.
  Future<void> completeSession(TState state);

  /// Clear unfinished snapshot without completing.
  Future<void> discardSession();

  Future<bool> hasUnfinishedSession();
}

/// Result of applying a verified game answer toward mastery.
class GameAnswerOutcome {
  const GameAnswerOutcome({
    required this.vocabularyId,
    required this.correct,
    required this.hintAssisted,
    required this.quality,
    this.mastery,
  });

  final String vocabularyId;
  final bool correct;
  final bool hintAssisted;

  /// Progress quality weight (hint-assisted is intentionally lower).
  final int quality;
  final Mastery? mastery;
}

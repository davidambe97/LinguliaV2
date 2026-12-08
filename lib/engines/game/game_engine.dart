/// Game Engine interface (Phase 7 — Hangman, Word Sudoku, etc.).
abstract class GameEngine {
  String get gameId;

  Future<Map<String, dynamic>> startSession({
    required String userId,
    Map<String, dynamic>? config,
  });

  Future<void> saveSession({
    required String sessionId,
    required Map<String, dynamic> state,
  });

  Future<Map<String, dynamic>?> restoreSession(String sessionId);
}

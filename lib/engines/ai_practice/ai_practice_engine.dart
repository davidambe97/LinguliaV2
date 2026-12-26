/// AI Practice Engine interface (Phase 8 — server-side credentials only).
abstract class AiPracticeEngine {
  Future<Map<String, dynamic>> generateExercise({
    required String userId,
    required List<String> vocabularyIds,
    String? promptHint,
  });

  Future<void> submitAnswer({
    required String sessionId,
    required Map<String, dynamic> answer,
  });
}

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/ai_practice/ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/mock_practice_provider.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/engines/notification/continuation_hooks.dart';
import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/session/session_store.dart';

/// Default AI Practice Engine — callable `generatePractice` + local mock fallback.
///
/// Rules:
/// - AI keys stay server-side (never read client secrets).
/// - Never write vocabulary translations / glosses.
/// - Mastery bumps only for verified (correct) answers.
class DefaultAiPracticeEngine implements AiPracticeEngine {
  DefaultAiPracticeEngine({
    ProgressEngine? progressEngine,
    VocabularyEngine? vocabularyEngine,
    SessionStore? sessionStore,
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    MockPracticeProvider? mockProvider,
    this.preferLocalMock = false,
  })  : _progress = progressEngine ?? DefaultProgressEngine(),
        _vocabulary = vocabularyEngine ?? DefaultVocabularyEngine(),
        _sessions = sessionStore ?? SharedPreferencesSessionStore(),
        _auth = auth,
        _functionsOverride = functions,
        _mock = mockProvider ?? const MockPracticeProvider();

  final ProgressEngine _progress;
  final VocabularyEngine _vocabulary;
  final SessionStore _sessions;
  final FirebaseAuth? _auth;
  final FirebaseFunctions? _functionsOverride;
  final MockPracticeProvider _mock;

  FirebaseAuth get _authOrDefault => _auth ?? FirebaseAuth.instance;

  /// Live callable is deployed in us-central1. Pin the region so iOS and web
  /// do not miss the function and fall through to a mock.
  static const functionsRegion = 'us-central1';

  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: functionsRegion);

  /// Force local mock (unsigned web preview / tests).
  final bool preferLocalMock;

  static const _sessionKind = SessionKinds.practice;
  static const _savedKind = 'practice_library';

  bool get _signedIn => _authOrDefault.currentUser != null;

  @override
  Future<PracticeExercise> generateExercise({
    required String userId,
    required List<String> vocabularyIds,
    String? promptHint,
    bool forceRefresh = false,
    bool expansionEnabled = true,
  }) async {
    final items = await _resolveItems(vocabularyIds);
    return generateForItems(
      userId: userId,
      items: items,
      promptHint: promptHint,
      forceRefresh: forceRefresh,
      expansionEnabled: expansionEnabled,
    );
  }

  @override
  Future<PracticeExercise> generateForItems({
    required String userId,
    required List<VocabularyItem> items,
    String? promptHint,
    bool forceRefresh = false,
    bool expansionEnabled = true,
  }) async {
    final trimmed = items
        .where((i) => i.id.isNotEmpty && i.surfaceForm.trim().isNotEmpty)
        .take(8)
        .toList();
    if (trimmed.isEmpty) {
      throw StateError(
        'Select at least one vocabulary item with text. Add phrases on Learn.',
      );
    }

    if (preferLocalMock) {
      return generateSample(items: trimmed, promptHint: promptHint);
    }
    if (_authOrDefault.currentUser?.uid != userId) {
      throw StateError('Sign in to generate AI practice.');
    }

    try {
      final callable = _functions.httpsCallable(
        'generatePractice',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 55)),
      );
      final result = await callable.call(<String, dynamic>{
        'vocabularyIds': trimmed.map((e) => e.id).toList(),
        if (promptHint != null && promptHint.trim().isNotEmpty)
          'promptHint': promptHint.trim(),
        'forceRefresh': forceRefresh,
        'expansionEnabled': expansionEnabled,
      });
      final exercise = PracticeExercise.fromJson(practiceJsonMap(result.data));
      if (exercise.isSample) {
        throw FirebaseFunctionsException(
          code: 'failed-precondition',
          message:
              exercise.configureHint ?? 'Live AI practice is not configured.',
        );
      }
      if (exercise.questions.isEmpty) {
        throw StateError('AI returned no questions.');
      }
      return exercise;
    } on FirebaseFunctionsException {
      rethrow;
    } catch (error) {
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'Could not reach the live generatePractice callable. $error',
      );
    }
  }

  @override
  PracticeExercise generateSample({
    required List<VocabularyItem> items,
    String? promptHint,
  }) =>
      _mock.generate(vocabulary: items, promptHint: promptHint);

  @override
  Future<void> rememberExercise(PracticeExercise exercise) async {
    final previous = await loadSavedExercises();
    await _writeLibrary([
      exercise,
      ...previous.where((e) => e.sessionId != exercise.sessionId).take(19),
    ]);
  }

  Future<void> _writeLibrary(List<PracticeExercise> exercises) async {
    await _sessions.saveUnfinished(SessionSnapshot(
      kind: _savedKind,
      savedAt: DateTime.now(),
      payload: {
        'exercises': exercises.map((exercise) => exercise.toJson()).toList(),
      },
    ));
  }

  Future<void> _markLibraryCompleted(String sessionId) async {
    final previous = await loadSavedExercises();
    final index = previous.indexWhere((e) => e.sessionId == sessionId);
    if (index < 0 || previous[index].completedAt != null) return;
    previous[index] = PracticeExercise.fromJson({
      ...previous[index].toJson(),
      'completedAt': DateTime.now().toIso8601String(),
    });
    await _writeLibrary(previous);
  }

  @override
  Future<List<PracticeExercise>> loadSavedExercises() async {
    final snapshot = await _sessions.loadUnfinished(_savedKind);
    final raw = snapshot?.payload['exercises'];
    if (raw is! List) return [];
    final result = <PracticeExercise>[];
    for (final entry in raw) {
      try {
        final exercise =
            PracticeExercise.fromJson(Map<String, dynamic>.from(entry as Map));
        if (exercise.questions.isNotEmpty) result.add(exercise);
      } catch (_) {
        // A corrupt saved entry must not hide the rest of the library.
      }
    }
    return result;
  }

  Future<List<VocabularyItem>> _resolveItems(List<String> ids) async {
    if (!_signedIn || ids.isEmpty) return const [];
    final collections = await _vocabulary.listCollections();
    final codes = <String>[];
    for (final c in collections) {
      codes.add(c.languageCode ?? c.name);
    }
    if (codes.isEmpty) codes.add('General');

    final wanted = ids.toSet();
    final found = <String, VocabularyItem>{};
    for (final code in codes) {
      try {
        final list = await _vocabulary.repository.listForLanguage(code);
        for (final item in list) {
          if (wanted.contains(item.id)) {
            found[item.id] = item;
          }
        }
      } catch (_) {}
      if (found.length == wanted.length) break;
    }
    return ids.map((id) => found[id]).whereType<VocabularyItem>().toList();
  }

  @override
  PracticeAnswerResult evaluateAnswer({
    required PracticeQuestion question,
    required String response,
  }) {
    final normalizedResponse = _normalize(response);
    final normalizedCorrect = _normalize(question.correctAnswer);
    final correct = normalizedResponse.isNotEmpty &&
        normalizedResponse == normalizedCorrect;
    final verified = correct;
    return PracticeAnswerResult(
      questionId: question.id,
      vocabularyId: question.vocabularyId,
      response: response.trim(),
      correct: correct,
      verified: verified,
      quality: verified ? 4 : 1,
    );
  }

  String _normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  @override
  Future<PracticeSessionState> checkAnswer({
    required PracticeSessionState state,
    required String response,
  }) async {
    final question = state.currentQuestion;
    if (question == null || state.completed) return state;

    PracticeSessionState next = state;
    PracticeAnswerResult evaluated;
    if (state.results.length > state.currentIndex) {
      // Answer already saved — retry pending mastery only.
      evaluated = state.results[state.currentIndex];
    } else {
      evaluated = evaluateAnswer(question: question, response: response);
      next = state.copyWith(results: [...state.results, evaluated]);
      await saveSession(next);
    }

    // Verified-only mastery — never touch vocabulary translations.
    // Introduced Plus vocabulary stays out of dictionary mastery until saved.
    var awarded = [...next.masteryAwardedQuestionIds];
    if (!state.replay &&
        evaluated.verified &&
        evaluated.vocabularyId.isNotEmpty &&
        !evaluated.vocabularyId.startsWith('intro_') &&
        !awarded.contains(question.id)) {
      await _progress.updateMastery(
        evaluated.vocabularyId,
        levelDelta: 1,
        repetitionDelta: 1,
        lastReviewedAt: DateTime.now(),
      );
      awarded = [...awarded, question.id];
      next = next.copyWith(masteryAwardedQuestionIds: awarded);
      await saveSession(next);
    }

    return next;
  }

  @override
  Future<PracticeSessionState> advance(PracticeSessionState state) async {
    if (state.completed) return state;
    if (state.results.length <= state.currentIndex) return state;

    final atEnd = state.currentIndex >= state.exercise.questions.length - 1;
    if (atEnd) {
      return completeSession(state.copyWith(completed: true));
    }

    final next = state.copyWith(currentIndex: state.currentIndex + 1);
    await saveSession(next);
    return next;
  }

  @override
  Future<void> saveSession(PracticeSessionState state) async {
    // Exercise serialization always disables vocabulary writes.
    final safe = state;
    await _sessions.saveUnfinished(
      SessionSnapshot(
        kind: _sessionKind,
        sessionId: safe.sessionId,
        payload: safe.toJson(),
        savedAt: DateTime.now(),
      ),
    );
    if (!safe.completed) {
      await notifyUnfinishedSessionSaved(
        kind: _sessionKind,
        sessionId: safe.sessionId,
        body: 'Continue AI Practice',
      );
    }
  }

  @override
  Future<PracticeSessionState?> loadUnfinishedSession() async {
    final snap = await _sessions.loadUnfinished(_sessionKind);
    if (snap == null) return null;
    try {
      final state = PracticeSessionState.fromJson(snap.payload);
      if (state.completed || state.exercise.questions.isEmpty) {
        await discardSession();
        return null;
      }
      return state;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> discardSession() async {
    await _sessions.clearUnfinished(_sessionKind);
    await notifyUnfinishedSessionCleared(_sessionKind);
  }

  @override
  Future<bool> hasUnfinishedSession() async {
    return (await loadUnfinishedSession()) != null;
  }

  @override
  Future<PracticeSessionState> completeSession(
    PracticeSessionState state,
  ) async {
    var next = state.copyWith(completed: true);
    if (!next.replay && !next.masteryRecorded) {
      // Deterministic id so retries merge instead of duplicating events.
      final eventId = 'practice_completed_${next.sessionId}';
      await _progress.recordEvent(
        LearningEvent(
          id: eventId,
          type: LearningEventType.practiceCompleted,
          sessionId: next.sessionId,
          payload: {
            'provider': next.exercise.provider,
            'questionCount': next.exercise.questions.length,
            'correctCount': next.correctCount,
            'verifiedCount': next.results.where((r) => r.verified).length,
            'vocabularyIds': next.exercise.vocabulary.map((v) => v.id).toList(),
            'vocabularyMutationAllowed': false,
          },
          createdAt: DateTime.now(),
        ),
      );
      next = next.copyWith(masteryRecorded: true);
      await saveSession(next);
    }
    // Library decoration should never prevent completing the session.
    try {
      await _markLibraryCompleted(next.sessionId);
    } catch (_) {}
    await discardSession();
    return next;
  }
}

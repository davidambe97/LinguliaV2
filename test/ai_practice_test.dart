import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/engines/ai_practice/default_ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/mock_practice_provider.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/session/session_store.dart';

class _MemorySessionStore implements SessionStore {
  final Map<String, SessionSnapshot> _byKind = {};

  @override
  Future<void> saveUnfinished(SessionSnapshot snapshot) async {
    _byKind[snapshot.kind] = snapshot;
  }

  @override
  Future<SessionSnapshot?> loadUnfinished(String kind) async => _byKind[kind];

  @override
  Future<void> clearUnfinished(String kind) async {
    _byKind.remove(kind);
  }

  @override
  Future<bool> hasUnfinished(String kind) async => _byKind.containsKey(kind);
}

class _StubVocabularyRepository implements VocabularyRepository {
  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubVocabularyEngine implements VocabularyEngine {
  @override
  VocabularyRepository get repository => _StubVocabularyRepository();

  @override
  Future<List<VocabCollection>> listCollections() async => const [];

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProgressEngine implements ProgressEngine {
  final List<LearningEvent> events = [];
  final Map<String, Mastery> mastery = {};

  @override
  Future<Mastery> getMastery(String vocabularyId, {String? uid}) async =>
      mastery[vocabularyId] ?? Mastery.initial(vocabularyId);

  @override
  Future<Mastery> initialiseMastery(String vocabularyId, {String? uid}) async =>
      getMastery(vocabularyId, uid: uid);

  @override
  Future<Mastery> updateMastery(
    String vocabularyId, {
    String? uid,
    int levelDelta = 0,
    int repetitionDelta = 0,
    double? easeFactor,
    int? intervalDays,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  }) async {
    final current = await getMastery(vocabularyId, uid: uid);
    final updated = current.copyWith(
      level: (current.level + levelDelta).clamp(0, 10).toInt(),
      repetitions:
          (current.repetitions + repetitionDelta).clamp(0, 9999).toInt(),
      lastReviewedAt: lastReviewedAt ?? current.lastReviewedAt,
    );
    mastery[vocabularyId] = updated;
    return updated;
  }

  @override
  Future<void> recordEvent(LearningEvent event, {String? uid}) async {
    events.add(event);
  }

  @override
  Stream<List<LearningEvent>> watchRecentEvents(
          {int limit = 50, String? uid}) =>
      Stream.value(events);

  @override
  Stream<List<Mastery>> watchMastery({String? uid}) =>
      Stream.value(mastery.values.toList());

  @override
  Future<void> onVocabularyAdded({
    required String vocabularyId,
    String? languageCode,
    String? surfaceForm,
    String? boundUid,
  }) async {}

  @override
  Future<void> onVocabularyDeleted({
    required String vocabularyId,
    String? languageCode,
    String? boundUid,
  }) async {}

  @override
  Future<ProgressSummary> getSummary({String? uid}) async =>
      ProgressSummary.empty;
}

void main() {
  group('MockPracticeProvider', () {
    test('builds cloze sentences without revealing answers', () {
      const provider = MockPracticeProvider();
      final exercise = provider.generate(
        vocabulary: const [
          VocabularyItem(
            id: '1',
            surfaceForm: 'casa',
            gloss: 'house',
            languageCode: 'ES',
          ),
          VocabularyItem(
            id: '2',
            surfaceForm: 'perro',
            gloss: 'dog',
            languageCode: 'ES',
          ),
        ],
        promptHint: 'home',
      );

      expect(exercise.vocabularyMutationAllowed, isFalse);
      expect(exercise.needsApiKeyConfig, isTrue);
      expect(exercise.configureHint, contains('AI_API_KEY'));
      expect(exercise.sentences.length, 2);
      expect(exercise.questions.length, 2);
      expect(
          exercise.questions
              .every((q) => q.type == PracticeQuestionType.fillBlank),
          isTrue);
      expect(exercise.questions.first.correctAnswer, 'house');
      expect(exercise.questions.last.correctAnswer, 'dog');
      for (final sentence in exercise.sentences) {
        expect(sentence.text.contains('____'), isFalse);
      }
      expect(exercise.scenario, 'home');
    });
  });

  group('DefaultAiPracticeEngine.evaluateAnswer', () {
    test('verifies exact normalized matches only', () {
      final engine = DefaultAiPracticeEngine(
        preferLocalMock: true,
        progressEngine: _FakeProgressEngine(),
        vocabularyEngine: _StubVocabularyEngine(),
        sessionStore: _MemorySessionStore(),
      );
      const question = PracticeQuestion(
        id: 'q1',
        vocabularyId: '1',
        sentenceIndex: 0,
        type: PracticeQuestionType.fillBlank,
        prompt: 'Type the word',
        correctAnswer: 'Casa',
      );

      final ok = engine.evaluateAnswer(question: question, response: '  casa ');
      expect(ok.correct, isTrue);
      expect(ok.verified, isTrue);
      expect(ok.quality, 4);

      final bad = engine.evaluateAnswer(question: question, response: 'home');
      expect(bad.correct, isFalse);
      expect(bad.verified, isFalse);
    });

    test('awards mastery once per verified question', () async {
      final progress = _FakeProgressEngine();
      final engine = DefaultAiPracticeEngine(
        preferLocalMock: true,
        progressEngine: progress,
        vocabularyEngine: _StubVocabularyEngine(),
        sessionStore: _MemorySessionStore(),
      );
      final exercise = const MockPracticeProvider().generate(
        vocabulary: const [
          VocabularyItem(id: 'a', surfaceForm: 'bonjour', gloss: 'hello'),
        ],
        hint: null,
      );
      // Drop configureHint for cleaner session; mastery path is what we test.
      final state = PracticeSessionState(
        exercise: PracticeExercise(
          sessionId: exercise.sessionId,
          provider: 'mock_local',
          vocabulary: exercise.vocabulary,
          sentences: exercise.sentences,
          questions: exercise.questions,
        ),
        startedAt: DateTime.now(),
      );

      final after = await engine.checkAnswer(
        state: state,
        response: exercise.questions.first.correctAnswer,
      );
      expect(after.results.first.verified, isTrue);
      expect(after.masteryAwardedQuestionIds, [exercise.questions.first.id]);
      expect(progress.mastery['a']?.repetitions, 1);

      // Re-check same slot should no-op (already has result).
      final again = await engine.checkAnswer(
        state: after,
        response: exercise.questions.first.correctAnswer,
      );
      expect(progress.mastery['a']?.repetitions, 1);
      expect(again.masteryAwardedQuestionIds.length, 1);
    });

    test('replay survives completion and does not award mastery twice',
        () async {
      final progress = _FakeProgressEngine();
      final engine = DefaultAiPracticeEngine(
        preferLocalMock: true,
        progressEngine: progress,
        vocabularyEngine: _StubVocabularyEngine(),
        sessionStore: _MemorySessionStore(),
      );
      final exercise = engine.generateSample(
        items: const [
          VocabularyItem(id: 'a', surfaceForm: 'bonjour', gloss: 'hello')
        ],
        promptHint: 'Shopping',
      );
      await engine.rememberExercise(exercise);
      final first = await engine.checkAnswer(
        state: PracticeSessionState(exercise: exercise),
        response: exercise.questions.first.correctAnswer,
      );
      await engine.advance(first);
      expect(await engine.hasUnfinishedSession(), isFalse);
      final saved = (await engine.loadSavedExercises()).single;
      expect(saved.scenario, 'Shopping');
      expect(saved.createdAt, isNotNull);
      expect(saved.completedAt, isNotNull);
      final replayed = await engine.checkAnswer(
        state: PracticeSessionState(exercise: saved, replay: true),
        response: saved.questions.first.correctAnswer,
      );
      expect(replayed.results.single.correct, isTrue);
      expect((await engine.advance(replayed)).completed, isTrue);
      expect(progress.mastery['a']?.repetitions, 1);
      expect(progress.events, hasLength(1));
      expect(
        (await engine.loadSavedExercises()).single.completedAt,
        saved.completedAt,
      );
    });
  });

  group('PracticeSessionState', () {
    test('preserves older unfinished sessions and migrates legacy on next save',
        () async {
      final store = _MemorySessionStore();
      final engine = DefaultAiPracticeEngine(
        progressEngine: _FakeProgressEngine(),
        vocabularyEngine: _StubVocabularyEngine(),
        sessionStore: store,
        getMainLanguage: (_) async => 'fr',
      );
      final older = const MockPracticeProvider().generate(vocabulary: const [
        VocabularyItem(id: '1', surfaceForm: 'arigatō', languageCode: 'JA'),
      ]);
      final initial = PracticeSessionState(exercise: older, results: const [
        PracticeAnswerResult(
          questionId: 'old',
          vocabularyId: '1',
          response: 'arigatō',
          correct: true,
          verified: true,
        ),
      ]);
      await store.saveUnfinished(SessionSnapshot(
        kind: SessionKinds.practice,
        payload: initial.toJson(),
        savedAt: DateTime.now(),
      ));
      expect(
          (await engine.loadUnfinishedSession())?.sessionId, older.sessionId);
      final exercise = await engine.generateSampleForUser(
        userId: 'user',
        items: const [
          VocabularyItem(
            id: '2',
            surfaceForm: 'perro',
            languageCode: 'ES',
            gloss: 'Dog',
            glossLanguage: 'en',
            translatedMeanings: {'fr': 'chien'},
          ),
        ],
        practiceLanguage: 'ES',
      );
      final newer = PracticeSessionState(
          exercise: PracticeExercise.fromJson({
        ...exercise.toJson(),
        'sessionId': 'new',
      }));
      await engine.saveSession(newer);
      expect(
          (await engine.loadUnfinishedSessions()).map((item) => item.sessionId),
          ['new', older.sessionId]);
      expect(
          (await engine.loadUnfinishedSession(sessionId: older.sessionId))
              ?.results
              .single
              .response,
          'arigatō');
      final resumed = (await engine.loadUnfinishedSession())!.exercise;
      expect(resumed.mainLanguage, 'FR');
      expect(resumed.practiceLanguage, 'ES');
      expect(resumed.questions.single.prompt, '“chien” → …');
      expect(resumed.questions.single.correctAnswer, 'perro');
      await engine.discardSession(sessionId: 'new');
      expect(
          (await engine.loadUnfinishedSession())?.sessionId, older.sessionId);
    });

    test('round-trips JSON for autosave', () {
      final exercise = const MockPracticeProvider().generate(
        vocabulary: const [
          VocabularyItem(id: 'a', surfaceForm: 'bonjour', gloss: 'hello'),
        ],
      );
      final original = PracticeSessionState(
        exercise: exercise,
        currentIndex: 0,
        results: const [
          PracticeAnswerResult(
            questionId: 'q',
            vocabularyId: 'a',
            response: 'bonjour',
            correct: true,
            verified: true,
            quality: 4,
          ),
        ],
        masteryAwardedQuestionIds: const ['q'],
        startedAt: DateTime(2026, 12, 9),
      );
      final restored = PracticeSessionState.fromJson(original.toJson());
      expect(restored.exercise.sessionId, original.exercise.sessionId);
      expect(restored.results.first.verified, isTrue);
      expect(restored.exercise.vocabularyMutationAllowed, isFalse);
      expect(restored.masteryAwardedQuestionIds, ['q']);
    });

    test('parses vocabulary-first teaching and keeps dictionary writes off',
        () {
      final exercise = PracticeExercise.fromJson({
        'sessionId': 's1',
        'provider': 'openai',
        'vocabulary': [
          {
            'id': 'mesa',
            'surfaceForm': 'Una mesa para tres, por favor.',
            'gloss': 'A table for three, please.',
            'languageCode': 'ES',
          }
        ],
        'sentences': [
          {
            'index': 0,
            'text': 'You arrive with two friends.',
            'linkedVocabularyIds': ['mesa'],
          }
        ],
        'questions': [
          {
            'id': 'q1',
            'vocabularyId': 'mesa',
            'sentenceIndex': 0,
            'type': 'produce_entry',
            'prompt': 'What would you say?',
            'correctAnswer': 'Una mesa para tres, por favor.',
            'entryKind': 'sentence',
          }
        ],
        'teaching': [
          {
            'vocabularyId': 'intro_1',
            'surfaceForm': 'La cuenta, por favor.',
            'gloss': 'The bill, please.',
          }
        ],
        'relatedAfter': [
          {
            'id': 'intro_1',
            'surfaceForm': 'La cuenta, por favor.',
            'gloss': 'The bill, please.',
          }
        ],
        'vocabularyMutationAllowed': true,
      });
      expect(exercise.vocabularyMutationAllowed, isFalse);
      expect(exercise.questions.single.type, PracticeQuestionType.fillBlank);
      expect(exercise.teaching.single.surfaceForm, 'La cuenta, por favor.');
      expect(exercise.relatedAfter.single.gloss, 'The bill, please.');
    });
  });
}

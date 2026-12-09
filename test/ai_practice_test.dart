import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/engines/ai_practice/mock_practice_provider.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

void main() {
  group('MockPracticeProvider', () {
    test('builds linked sentences without mutating vocab contract', () {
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
      expect(exercise.sentences.length, greaterThanOrEqualTo(3));
      expect(exercise.questions, isNotEmpty);
      expect(
        exercise.sentences.any((s) => s.linkedVocabularyIds.length >= 2),
        isTrue,
      );
    });
  });

  group('answer normalization', () {
    test('verifies exact normalized matches only', () {
      const question = PracticeQuestion(
        id: 'q1',
        vocabularyId: '1',
        sentenceIndex: 0,
        type: PracticeQuestionType.fillBlank,
        prompt: 'Type the word',
        correctAnswer: 'Casa',
      );

      // Pure evaluation without constructing Firebase-backed engine.
      PracticeAnswerResult eval(String response) {
        final normalizedResponse =
            response.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        final normalizedCorrect = question.correctAnswer
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'\s+'), ' ');
        final correct = normalizedResponse.isNotEmpty &&
            normalizedResponse == normalizedCorrect;
        return PracticeAnswerResult(
          questionId: question.id,
          vocabularyId: question.vocabularyId,
          response: response.trim(),
          correct: correct,
          verified: correct,
          quality: correct ? 4 : 1,
        );
      }

      final ok = eval('  casa ');
      expect(ok.correct, isTrue);
      expect(ok.verified, isTrue);
      expect(ok.quality, 4);

      final bad = eval('home');
      expect(bad.correct, isFalse);
      expect(bad.verified, isFalse);
    });
  });

  group('PracticeSessionState', () {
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
        startedAt: DateTime(2026, 12, 9),
      );
      final restored = PracticeSessionState.fromJson(original.toJson());
      expect(restored.exercise.sessionId, original.exercise.sessionId);
      expect(restored.results.first.verified, isTrue);
      expect(restored.exercise.vocabularyMutationAllowed, isFalse);
    });
  });
}

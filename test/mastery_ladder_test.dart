import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/engines/retention/mastery_ladder.dart';
import 'package:LingoMate/engines/retention/retention_config.dart';
import 'package:LingoMate/engines/retention/review_question.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

void main() {
  group('MasteryLadder', () {
    test('New → Mastered intervals', () {
      expect(MasteryLadder.intervalDaysForLevel(0), 0);
      expect(MasteryLadder.intervalDaysForLevel(1), 1);
      expect(MasteryLadder.intervalDaysForLevel(2), 3);
      expect(MasteryLadder.intervalDaysForLevel(3), 7);
      expect(MasteryLadder.intervalDaysForLevel(4), 14);
      expect(MasteryLadder.intervalDaysForLevel(5), 30);
      expect(MasteryLadder.labelForLevel(0), 'New');
      expect(MasteryLadder.labelForLevel(5), 'Mastered');
    });

    test('quality advances and retreats levels', () {
      expect(MasteryLadder.nextLevel(currentLevel: 0, quality: 4), 1);
      expect(MasteryLadder.nextLevel(currentLevel: 2, quality: 2), 2);
      expect(MasteryLadder.nextLevel(currentLevel: 2, quality: 1), 1);
      expect(MasteryLadder.nextLevel(currentLevel: 5, quality: 5), 5);
      expect(MasteryLadder.nextLevel(currentLevel: 0, quality: 0), 0);
    });

    test('failed recall is due immediately; cadence floors success', () {
      final now = DateTime(2026, 12, 8, 12);
      expect(
        MasteryLadder.nextReviewAt(level: 3, quality: 1, asOf: now),
        now,
      );
      expect(
        MasteryLadder.nextReviewAt(level: 3, quality: 4, asOf: now),
        now.add(const Duration(days: 7)),
      );
      expect(
        MasteryLadder.nextReviewAt(
          level: 1,
          quality: 4,
          asOf: now,
          minIntervalDays: 3,
        ),
        now.add(const Duration(days: 3)),
      );
    });
  });

  group('ReviewQuestionBuilder', () {
    test('builds MC foreign→native with real distractors', () {
      const item = VocabularyItem(
        id: '1',
        surfaceForm: 'la estación',
        gloss: 'the season',
        languageCode: 'ES',
      );
      const pool = [
        item,
        VocabularyItem(
          id: '2',
          surfaceForm: 'el tren',
          gloss: 'the train',
          languageCode: 'ES',
        ),
        VocabularyItem(
          id: '3',
          surfaceForm: 'la casa',
          gloss: 'the house',
          languageCode: 'ES',
        ),
        VocabularyItem(
          id: '4',
          surfaceForm: 'el libro',
          gloss: 'the book',
          languageCode: 'ES',
        ),
      ];

      final q = ReviewQuestionBuilder.build(
        item: item,
        config: const RetentionConfig(
          format: ReviewQuestionFormat.multipleChoice,
          direction: ReviewDirection.foreignToNative,
        ),
        distractorPool: pool,
      );

      expect(q, isNotNull);
      expect(q!.prompt, 'la estación');
      expect(q.correctAnswer, 'the season');
      expect(q.format, ReviewQuestionFormat.multipleChoice);
      expect(q.options.length, 4);
      expect(q.options.contains('the season'), isTrue);
      expect(q.options.any((o) => o.startsWith('Option ')), isFalse);
      expect(
        q.options.toSet().intersection({
          'the train',
          'the house',
          'the book',
        }).length,
        3,
      );
    });

    test('skips glossless items', () {
      const item = VocabularyItem(
        id: '1',
        surfaceForm: 'hola',
        languageCode: 'ES',
      );
      final q = ReviewQuestionBuilder.build(
        item: item,
        config: const RetentionConfig(),
        distractorPool: const [item],
      );
      expect(q, isNull);
    });

    test('falls back to typed when distractors are thin', () {
      const item = VocabularyItem(
        id: '1',
        surfaceForm: 'hola',
        gloss: 'hello',
        languageCode: 'ES',
      );
      final q = ReviewQuestionBuilder.build(
        item: item,
        config: const RetentionConfig(
          format: ReviewQuestionFormat.multipleChoice,
        ),
        distractorPool: const [item],
      );
      expect(q, isNotNull);
      expect(q!.format, ReviewQuestionFormat.typed);
      expect(q.options, isEmpty);
    });

    test('typed normalize matches case-insensitively', () {
      const q = ReviewQuestion(
        vocabularyId: '1',
        prompt: 'hola',
        correctAnswer: 'Hello',
        languageCode: 'ES',
        direction: ReviewDirection.foreignToNative,
        format: ReviewQuestionFormat.typed,
      );
      expect(q.matches(' hello '), isTrue);
      expect(q.matches('hi'), isFalse);
    });
  });
}

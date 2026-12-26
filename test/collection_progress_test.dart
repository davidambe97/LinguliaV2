import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/progress/collection_progress.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

void main() {
  const perro = VocabularyItem(id: 'perro', surfaceForm: 'Perro');
  const welcome = VocabularyItem(id: 'welcome', surfaceForm: 'Welcome!');

  test('mastered count uses only real Mastered records', () {
    final progress = collectionProgressFor(
      code: 'General',
      name: 'General',
      items: const [perro, welcome],
      masteryById: {
        'perro': const Mastery(vocabularyId: 'perro', level: 5),
        'welcome': const Mastery(vocabularyId: 'welcome', level: 2),
      },
    );

    expect(progress.wordCount, 2);
    expect(progress.masteredCount, 1);
    expect(progress.isEmpty, isFalse);
  });

  test('missing mastery is not counted as mastered', () {
    final progress = collectionProgressFor(
      code: 'General',
      name: 'General',
      items: const [perro],
      masteryById: const {},
    );

    expect(progress.wordCount, 1);
    expect(progress.masteredCount, 0);
  });

  test('empty collection stays empty', () {
    final progress = collectionProgressFor(
      code: 'FR',
      name: 'French',
      items: const [],
      masteryById: {
        'orphan': const Mastery(vocabularyId: 'orphan', level: 5),
      },
    );

    expect(progress.isEmpty, isTrue);
    expect(progress.wordCount, 0);
    expect(progress.masteredCount, 0);
  });
}

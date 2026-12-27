import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/home/dictionary_bulk_translate.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

void main() {
  const generalSaved = VocabularyItem(
    id: '1',
    surfaceForm: 'Welcome!',
    gloss: 'a greeting',
    languageCode: 'en',
    legacyCollection: 'phrases',
  );
  const generalMissing = VocabularyItem(
    id: '2',
    surfaceForm: 'Perro',
    languageCode: 'es',
    legacyCollection: 'phrases',
  );
  const spanishSaved = VocabularyItem(
    id: '3',
    surfaceForm: 'Casa',
    gloss: 'house',
    glossLanguage: 'en',
    languageCode: 'es',
    legacyCollection: 'ESphrases',
  );
  const spanishMissing = VocabularyItem(
    id: '4',
    surfaceForm: 'Gato',
    languageCode: 'es',
    legacyCollection: 'ESphrases',
  );
  const manual = VocabularyItem(
    id: '5',
    surfaceForm: 'Hola',
    gloss: 'hello there',
    languageCode: 'es',
    legacyCollection: 'phrases',
  );

  test('scope keeps All, General, or one stored collection', () {
    const items = [
      generalSaved,
      generalMissing,
      spanishSaved,
      spanishMissing,
    ];
    expect(
      dictionaryItemsForTranslateScope(items, dictionaryTranslateAllScope)
          .map((item) => item.id),
      ['1', '2', '3', '4'],
    );
    expect(
      dictionaryItemsForTranslateScope(items, 'General').map((item) => item.id),
      ['1', '2'],
    );
    expect(
      dictionaryItemsForTranslateScope(items, 'ES').map((item) => item.id),
      ['2', '3', '4'],
    );
  });

  test('fills only missing meanings and preserves saved or typed ones',
      () async {
    final filled = <String>[];
    final progress = <int>[];
    final result = await runDictionaryBulkTranslate(
      items: const [generalSaved, generalMissing, spanishSaved, manual],
      targetLanguage: 'en',
      fillMissing: (item, target) async {
        expect(target, 'en');
        filled.add(item.id);
        return true;
      },
      onProgress: (update) => progress.add(update.done),
    );

    expect(filled, ['2']);
    expect(result.translated, 1);
    expect(result.skipped, 3);
    expect(result.failed, 0);
    expect(progress, [0, 1, 2, 3, 4]);
  });

  test('counts failures and can retry only those phrases', () async {
    var attempts = 0;
    Future<bool> fill(VocabularyItem item, String target) async {
      attempts += 1;
      if (item.id == '2' && attempts == 1) {
        throw StateError('unavailable');
      }
      return true;
    }

    final first = await runDictionaryBulkTranslate(
      items: const [generalMissing, spanishMissing],
      targetLanguage: 'en',
      fillMissing: fill,
    );
    expect(first.translated, 1);
    expect(first.failed, 1);
    expect(first.failedItems.single.id, '2');

    final retry = await runDictionaryBulkTranslate(
      items: first.failedItems,
      targetLanguage: 'en',
      fillMissing: fill,
    );
    expect(retry.translated, 1);
    expect(retry.failed, 0);
  });

  test('treats a concurrent save as skipped rather than overwritten', () async {
    final result = await runDictionaryBulkTranslate(
      items: const [generalMissing],
      targetLanguage: 'fr',
      fillMissing: (item, target) async => false,
    );
    expect(result.translated, 0);
    expect(result.skipped, 1);
  });
}

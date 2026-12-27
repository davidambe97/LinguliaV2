import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('readCodes starts with General and does not invent languages', () async {
    expect(await LanguageCollectionStore.readCodes(), ['General']);
  });

  test('addLanguageCode writes the existing languageList key', () async {
    expect(await LanguageCollectionStore.addLanguageCode('es'), isNull);
    expect(await LanguageCollectionStore.readCodes(), ['General', 'ES']);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('languageList'), ['General', 'ES']);
  });

  test('addLanguageCode rejects invalid or duplicate codes', () async {
    expect(
      await LanguageCollectionStore.addLanguageCode('Spanish'),
      'Enter a 2-letter language code.',
    );
    expect(await LanguageCollectionStore.addLanguageCode('FR'), isNull);
    expect(
      await LanguageCollectionStore.addLanguageCode('fr'),
      'That collection already exists.',
    );
  });

  test('removing a collection hides its choice but retains its storage path',
      () async {
    SharedPreferences.setMockInitialValues({
      LanguageCollectionStore.prefsKey: ['General', 'ES', 'ZH'],
    });
    expect(await LanguageCollectionStore.removeLanguageCode('zh'), isNull);
    expect(await LanguageCollectionStore.readCodes(), ['General', 'ES']);
    expect(await LanguageCollectionStore.readCodes(includeRemoved: true),
        ['General', 'ES', 'ZH']);
    expect(await LanguageCollectionStore.readRemovedCodes(), {'ZH'});

    expect(await LanguageCollectionStore.addLanguageCode('zh'), isNull);
    expect(await LanguageCollectionStore.readCodes(), ['General', 'ES', 'ZH']);
    expect(await LanguageCollectionStore.readRemovedCodes(), isEmpty);
    expect(
        await LanguageCollectionStore.removeLanguageCode('General'), isNotNull);
    expect(await LanguageCollectionStore.removeLanguageCode('JA'), isNotNull);
  });

  test('dictionary filters combine empty collections with General languages',
      () {
    expect(
      dictionaryFilterCodes(
        collectionCodes: ['General', 'ES', 'ZH', 'FR'],
        phraseCodes: ['en', 'es', 'fr'],
        removedCodes: {'FR'},
      ).map(languageDisplayName),
      ['Chinese', 'English', 'Spanish'],
    );
  });

  test('an inferred collection can be hidden and recreated without phrases',
      () async {
    expect(
        await LanguageCollectionStore.removeLanguageCode(
          'EN',
          inferredFromGeneral: true,
        ),
        isNull);
    expect(await LanguageCollectionStore.readRemovedCodes(), {'EN'});
    expect(await LanguageCollectionStore.readCodes(), ['General']);
    expect(await LanguageCollectionStore.addLanguageCode('EN'), isNull);
    expect(await LanguageCollectionStore.readRemovedCodes(), isEmpty);
    expect(await LanguageCollectionStore.readCodes(), ['General', 'EN']);
  });

  test('standard collection names go beyond the common-language shortcuts', () {
    expect(languageDisplayName('uk'), 'Ukrainian');
    expect(languageDisplayName('vi'), 'Vietnamese');
  });
}

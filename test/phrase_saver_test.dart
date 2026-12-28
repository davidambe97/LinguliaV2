import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

class _Vocabulary extends Fake implements VocabularyEngine {
  @override
  final _VocabularyRepository repository = _VocabularyRepository();

  @override
  Future<VocabularyItem> addManual({
    required String surfaceForm,
    required String languageCode,
    String? phraseLanguageCode,
    String? gloss,
    String? glossLanguage,
    VocabularySource source = VocabularySource.manual,
  }) async {
    final item = VocabularyItem(
      id: 'new',
      surfaceForm: surfaceForm,
      languageCode: languageCode,
      recordedLanguageCode: phraseLanguageCode,
      gloss: gloss,
      glossLanguage: glossLanguage,
      source: source,
    );
    repository.lists.putIfAbsent(languageCode, () => []).add(item);
    return item;
  }
}

class _VocabularyRepository extends Fake implements VocabularyRepository {
  final lists = <String, List<VocabularyItem>>{};
  final reads = <String>[];

  @override
  Future<List<VocabularyItem>> listForLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) async {
    reads.add(languageCode);
    return lists[languageCode] ?? [];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Vocabulary vocabulary;
  late PhraseSaver saver;
  late String? user;
  late List<(String, String, String?)> requests;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      LanguageCollectionStore.prefsKey: ['General', 'ZH', 'FR'],
      LanguageCollectionStore.removedKey: ['FR'],
    });
    vocabulary = _Vocabulary();
    vocabulary.repository.lists['General'] = const [
      VocabularyItem(id: '1', surfaceForm: 'Welcome!', languageCode: 'en'),
      VocabularyItem(id: '2', surfaceForm: 'Perro', languageCode: 'ES'),
      VocabularyItem(id: '3', surfaceForm: 'Bonjour', languageCode: 'FR'),
    ];
    user = 'learner';
    requests = [];
    saver = PhraseSaver(
      vocabulary: vocabulary,
      uid: 'learner',
      currentUserId: () => user,
      getMainLanguage: (uid) async {
        expect(uid, 'learner');
        return 'de';
      },
      translate: (text, target, {sourceLanguage}) async {
        requests.add((text, target, sourceLanguage));
        return 'Vielen Dank';
      },
    );
  });

  test(
      'picker offers empty collections and detected languages, not removed lists',
      () async {
    expect(await saver.collectionChoices(), ['General', 'ZH', 'EN', 'ES']);
    expect(vocabulary.repository.reads, ['General']);

    vocabulary.repository.reads.clear();
    expect(
      await saver.collectionChoices(filterCodes: ['en', 'ES', 'ZH']),
      ['General', 'ZH', 'EN', 'ES'],
    );
    expect(vocabulary.repository.reads, isEmpty);
  });

  test('saving into a filter-only list registers it and keeps typed meaning',
      () async {
    final code = await saver.save(
      phrase: '  Buenos días ',
      collectionCode: 'es',
      typedMeaning: ' An exact custom meaning ',
    );
    expect(code, 'ES');
    final stored = vocabulary.repository.lists['ES']!.single;
    expect(stored.surfaceForm, 'Buenos días');
    expect(stored.gloss, 'An exact custom meaning');
    expect(stored.glossLanguage, isNull);
    expect(requests, isEmpty);
    expect(await LanguageCollectionStore.readCodes(), ['General', 'ZH', 'ES']);
  });

  test('the shared picker sees a new empty collection on its next open',
      () async {
    expect(await saver.collectionChoices(), isNot(contains('JA')));
    expect(await LanguageCollectionStore.addLanguageCode('JA'), isNull);
    expect(
        await saver.collectionChoices(), ['General', 'ZH', 'EN', 'JA', 'ES']);
  });

  test(
      'direct save translates into Settings language, independent of destination',
      () async {
    expect(
      await saver.save(phrase: 'Muchas gracias', collectionCode: 'EN'),
      'EN',
    );
    expect(requests, [('Muchas gracias', 'de', null)]);
    expect(vocabulary.repository.lists['EN']!.single.gloss, 'Vielen Dank');
    expect(await LanguageCollectionStore.readCodes(), contains('EN'));
  });

  test('a blank popup meaning uses the same automatic translation', () async {
    await saver.save(
      phrase: 'Muchas gracias',
      collectionCode: 'ZH',
      typedMeaning: '   ',
    );
    expect(requests, [('Muchas gracias', 'de', null)]);
    expect(vocabulary.repository.lists['ZH']!.single.gloss, 'Vielen Dank');
    expect(vocabulary.repository.lists['ZH']!.single.glossLanguage, 'de');
  });

  test('only reuses a preview in the actual main language', () async {
    await saver.save(
      phrase: 'Muchas gracias',
      collectionCode: 'ZH',
      sourceLanguage: 'ES',
      previewMeaning: (text: 'Danke schön', language: 'de'),
    );
    expect(vocabulary.repository.lists['ZH']!.single.gloss, 'Danke schön');
    expect(requests, isEmpty);
    await saver.save(
      phrase: 'Muchas gracias',
      collectionCode: 'ZH',
      sourceLanguage: 'ES',
      previewMeaning: (text: 'Thanks', language: 'en'),
    );
    expect(vocabulary.repository.lists['ZH']!.last.gloss, 'Vielen Dank');
    expect(requests, [('Muchas gracias', 'de', 'es')]);
  });

  test('a removed list is not restored by a stale save choice', () async {
    await expectLater(
      saver.save(
          phrase: 'Bonjour', collectionCode: 'FR', typedMeaning: 'Hello'),
      throwsA(isA<PhraseSaveException>()),
    );
    expect(vocabulary.repository.lists, isNot(contains('FR')));
    expect(await LanguageCollectionStore.readRemovedCodes(), {'FR'});
  });

  test('changing accounts during translation does not register or save a list',
      () async {
    final switchingSaver = PhraseSaver(
      vocabulary: vocabulary,
      uid: 'learner',
      currentUserId: () => user,
      getMainLanguage: (_) async => 'en',
      translate: (_, __, {sourceLanguage}) async {
        user = 'someoneElse';
        return 'Thank you';
      },
    );
    await expectLater(
      switchingSaver.save(phrase: 'Gracias', collectionCode: 'EN'),
      throwsA(isA<PhraseSaveException>()),
    );
    expect(await LanguageCollectionStore.readCodes(), isNot(contains('EN')));
    expect(vocabulary.repository.lists, isNot(contains('EN')));
  });
}

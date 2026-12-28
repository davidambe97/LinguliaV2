import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/sentence_builder/sentence_builder_engine.dart';
import 'package:LingoMate/engines/game/sentence_builder/sentence_builder_generator.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/games_hub/sentence_builder/sentence_builder_screen.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/theme/app_theme.dart';

const _fixture = [
  VocabularyItem(
    id: 'sentence',
    surfaceForm: 'Una mesa para tres, por favor.',
    languageCode: 'ES',
    gloss: 'A table for three, please.',
    glossLanguage: 'en',
    translatedMeanings: {'fr': 'Une table pour trois, s’il vous plaît.'},
  ),
  VocabularyItem(
    id: 'table',
    surfaceForm: 'Mesa',
    languageCode: 'es',
    gloss: 'Table',
    translatedMeanings: {'fr': 'table'},
  ),
  VocabularyItem(
    id: 'three',
    surfaceForm: 'tres',
    languageCode: 'ES',
    gloss: 'three',
    glossLanguage: 'en',
    translatedMeanings: {'fr': 'trois'},
  ),
  VocabularyItem(
    id: 'please',
    surfaceForm: 'por favor',
    languageCode: 'ES',
    gloss: 'please',
    glossLanguage: 'en',
    translatedMeanings: {'fr': 's’il vous plaît'},
  ),
  VocabularyItem(
      id: 'dog', surfaceForm: 'perro', languageCode: 'ES', gloss: 'dog'),
  VocabularyItem(
      id: 'cat', surfaceForm: 'gato', languageCode: 'ES', gloss: 'cat'),
];

void main() {
  late SentenceBuilderGenerator generator;
  setUp(() => generator = SentenceBuilderGenerator(random: Random(4)));

  test('uses the exact saved sentence and whole saved word and phrase spans',
      () {
    final round = generator.generate(_fixture, mainLanguage: 'en').single;
    expect(round.meaning, 'A table for three, please.');
    expect(round.sentence, 'Una mesa para tres, por favor.');
    expect(round.language, 'es');
    expect(round.blanks.map(round.originalText), ['mesa', 'tres', 'por favor']);
    expect(
        round.choices.map((tile) => tile.key), containsAll(['perro', 'gato']));
    expect(round.choices.map((tile) => tile.key).toSet().length,
        round.choices.length);
    expect(round.choices.where((tile) => tile.isNew), hasLength(2));
  });

  test('uses curated translations for the actual main language', () {
    const knownSpanish = ['montaña', 'nube', 'isla', 'bosque', 'puente'];
    final round = generator.generate(
      [
        ..._fixture,
        for (final word in knownSpanish)
          VocabularyItem(id: word, surfaceForm: word, languageCode: 'ES'),
      ],
      mainLanguage: 'fr',
    ).single;
    expect(round.meaning, 'Une table pour trois, s’il vous plaît.');
    expect(round.blanks.first.answer.meaning, 'table');
    expect(round.choices.singleWhere((tile) => tile.isNew).text, 'cuchara');
    expect(round.choices.singleWhere((tile) => tile.isNew).meaning, 'cuillère');
  });

  test(
      'single words, substrings, languages and wrong-target glosses cannot build a round',
      () {
    const unusable = [
      VocabularyItem(
          id: 'wrong',
          surfaceForm: 'Necesito una mesa.',
          languageCode: 'ES',
          gloss: 'J’ai besoin d’une table.',
          glossLanguage: 'fr'),
      VocabularyItem(
          id: 'source',
          surfaceForm: 'Veo una casa.',
          languageCode: 'ES',
          gloss: 'I see a house.'),
      VocabularyItem(
          id: 'fragment',
          surfaceForm: 'asa',
          languageCode: 'ES',
          gloss: 'handle'),
      VocabularyItem(
          id: 'cross', surfaceForm: 'casa', languageCode: 'IT', gloss: 'house'),
      VocabularyItem(
          id: 'empty', surfaceForm: 'una casa', languageCode: 'ES', gloss: ' '),
      VocabularyItem(
          id: 'untranslated',
          surfaceForm: 'Veo',
          languageCode: 'ES',
          gloss: 'Je vois.',
          glossLanguage: 'fr'),
    ];
    expect(generator.generate(unusable, mainLanguage: 'en'), isEmpty);
    expect(generator.generate(_fixture.skip(1), mainLanguage: 'en'), isEmpty);
  });

  test('saved-only round supports repeats and Unicode without a curated pair',
      () {
    const items = [
      VocabularyItem(
          id: 'sentence',
          surfaceForm: 'Я знаю, знаю ответ!',
          languageCode: 'RU',
          gloss: 'I know, I know the answer!'),
      VocabularyItem(
          id: 'know', surfaceForm: 'знаю', languageCode: 'ru', gloss: 'I know'),
      VocabularyItem(
          id: 'answer',
          surfaceForm: 'ответ',
          languageCode: 'RU',
          gloss: 'answer'),
    ];
    final round = generator.generate(items, mainLanguage: 'en').single;
    expect(round.blanks.map(round.originalText), ['знаю', 'знаю', 'ответ']);
    expect(round.choices.map((tile) => tile.text),
        unorderedEquals(['знаю', 'ответ']));
    expect(round.choices.every((tile) => !tile.isNew), isTrue);
    expect(generator.generate(items.take(2), mainLanguage: 'en'), isEmpty);
  });

  test('selection filters mismatched languages inside an explicit collection',
      () async {
    final vocabulary = _Vocabulary({
      'FR': _fixture,
      'ES': _fixture.sublist(1),
      'General': _fixture.take(1).toList(),
    });
    final engine = _engine(vocabulary, generator);
    expect(await engine.load(const GameLaunchConfig(collectionKey: 'FR')),
        isEmpty);
    expect(await engine.load(const GameLaunchConfig(collectionKey: 'General')),
        isEmpty);
    expect(await engine.load(const GameLaunchConfig(collectionKey: 'ES')),
        hasLength(1));
    expect(await engine.load(const GameLaunchConfig()), hasLength(1));
  });

  test('General board skips suggestions already known in dedicated collections',
      () async {
    final vocabulary = _Vocabulary({
      'General': _fixture,
      'ES': [
        for (final word in ['montaña', 'nube', 'isla', 'bosque', 'puente'])
          VocabularyItem(id: word, surfaceForm: '$word!', languageCode: 'ES'),
      ],
    });
    final rounds = await _engine(vocabulary, generator).load(
      const GameLaunchConfig(collectionKey: 'General'),
    );
    expect(rounds.single.choices.where((tile) => tile.isNew).single.text,
        'cuchara');
    expect(vocabulary.added, isEmpty);
  });

  test(
      'save uses the vocabulary engine and prevents a duplicate or cross-user save',
      () async {
    final vocabulary = _Vocabulary({'ES': _fixture});
    String? uid = 'player';
    final destinations = <String>[];
    final engine = _engine(
      vocabulary,
      generator,
      uid: () => uid,
      ensureDestination: (code) async {
        destinations.add(code);
        return null;
      },
    );
    final round = (await engine.load(const GameLaunchConfig())).single;
    final tile = round.choices.firstWhere((tile) => tile.isNew);
    await engine.saveNewWord(round, tile);
    await engine.saveNewWord(round, tile);
    expect(destinations, ['ES']);
    expect(vocabulary.added.single.surfaceForm, tile.text);
    expect(vocabulary.added.single.gloss, tile.meaning);
    expect(vocabulary.added.single.glossLanguage, 'en');
    expect(vocabulary.added.single.languageCode, 'ES');
    await expectLater(
      engine.saveNewWord(round, round.blanks.first.answer),
      throwsArgumentError,
    );
    uid = 'different-player';
    await expectLater(engine.saveNewWord(round, tile), throwsStateError);
  });

  testWidgets(
      'plays, toggles translations, resets and retries a dictionary save',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final round = generator.generate(_fixture, mainLanguage: 'en').single;
    var saveCalls = 0;
    await tester.pumpWidget(MaterialApp(
      theme: LinguliaThemes.auroraLight,
      home: SentenceBuilderScreen(
        loadRounds: () async => [round],
        saveNewWord: (_, tile) async {
          expect(tile.isNew, isTrue);
          if (++saveCalls == 1) throw StateError('First save failed.');
        },
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(round.meaning), findsOneWidget);
    expect(find.text('dog'), findsNothing);
    await tester.tap(find.text('Show translations'));
    await tester.pumpAndSettle();
    expect(find.text('dog'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sentence_builder_tile_perro')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Try another.'), findsOneWidget);
    expect(find.text('Blank 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sentence_builder_tile_mesa')));
    await tester.pumpAndSettle();
    expect(find.text('Blank 1'), findsNothing);

    await tester.ensureVisible(find.text('Reset'));
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Blank 1'), findsOneWidget);
    expect(find.text('dog'), findsOneWidget);
    for (final key in ['mesa', 'tres', 'por favor']) {
      await tester.tap(find.byKey(Key('sentence_builder_tile_$key')));
      await tester.pumpAndSettle();
    }
    expect(find.text(round.sentence), findsOneWidget);
    expect(find.text('Correct! You rebuilt the sentence.'), findsOneWidget);

    final newWord = round.choices.firstWhere((tile) => tile.isNew);
    final save = find.byKey(Key('sentence_builder_save_${newWord.key}'));
    await tester.scrollUntilVisible(save, 150);
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Could not save this word. Try again.'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Saved to dictionary'), findsOneWidget);
    expect(saveCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows an explicit empty state', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SentenceBuilderScreen(
        loadRounds: () async => [],
        saveNewWord: (_, __) async => fail('No word should be saved'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sentence_builder_empty')), findsOneWidget);
    expect(find.textContaining('No suitable material'), findsOneWidget);
  });
}

SentenceBuilderEngine _engine(
  _Vocabulary vocabulary,
  SentenceBuilderGenerator generator, {
  String? Function()? uid,
  Future<String?> Function(String)? ensureDestination,
}) =>
    SentenceBuilderEngine(
      userId: 'player',
      vocabulary: vocabulary,
      generator: generator,
      currentUserId: uid ?? () => 'player',
      getMainLanguage: (_) async => 'en',
      ensureDestination: ensureDestination ?? (_) async => null,
    );

class _Vocabulary implements VocabularyEngine {
  _Vocabulary(Map<String, List<VocabularyItem>> lists)
      : repository = _Repository(lists);

  @override
  final _Repository repository;
  final added = <VocabularyItem>[];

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
      gloss: gloss,
      glossLanguage: glossLanguage,
      source: source,
    );
    added.add(item);
    repository.lists.putIfAbsent(languageCode, () => []).add(item);
    return item;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repository implements VocabularyRepository {
  _Repository(Map<String, List<VocabularyItem>> data)
      : lists = data.map((code, items) => MapEntry(code, [...items]));

  final Map<String, List<VocabularyItem>> lists;

  @override
  Future<List<VocabularyItem>> listForLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) async =>
      lists[languageCode] ?? [];

  @override
  Future<List<VocabCollection>> listCollections() async =>
      lists.keys.map(VocabCollection.fromLanguageCode).toList();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

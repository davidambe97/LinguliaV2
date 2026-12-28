// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/ai_practice/ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/default_ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/mock_practice_provider.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_home.dart';
import 'package:LingoMate/features/ai_practice/choose_practice_words_screen.dart';
import 'package:LingoMate/features/ai_practice/practice_chrome.dart';
import 'package:LingoMate/features/ai_practice/practice_vocabulary.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';
import 'package:LingoMate/features/shell/wave_bottom_nav.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/theme/app_theme.dart';

const _words = [
  VocabularyItem(
      id: '1', surfaceForm: 'alquiler', gloss: 'Rent', languageCode: 'ES'),
  VocabularyItem(
      id: '2',
      surfaceForm: '¿Cuánto es?',
      gloss: 'How much is it?',
      languageCode: 'ES'),
  VocabularyItem(
      id: '3', surfaceForm: 'puedo', gloss: 'I can', languageCode: 'ES'),
  VocabularyItem(
      id: '4', surfaceForm: 'perro', gloss: 'Dog', languageCode: 'ES'),
  VocabularyItem(id: '5', surfaceForm: 'sol', gloss: 'Sun', languageCode: 'ES'),
  VocabularyItem(
      id: '6', surfaceForm: 'tres', gloss: 'Three', languageCode: 'ES'),
  VocabularyItem(
      id: '7', surfaceForm: 'perdón', gloss: 'Sorry', languageCode: 'ES'),
  VocabularyItem(
      id: '8', surfaceForm: 'quiero', gloss: 'I want', languageCode: 'ES'),
  VocabularyItem(
      id: '9',
      surfaceForm: 'café',
      gloss: 'Coffee',
      languageCode: 'ES',
      translatedMeanings: {'fr': 'Café'}),
  VocabularyItem(
      id: '10', surfaceForm: 'école', gloss: 'School', languageCode: 'FR'),
];

class _Auth extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues(
          {PigeonUserDetails? currentUser, String? languageCode}) =>
      this;

  @override
  late final UserPlatform currentUser = _User(this);
}

class _MultiFactor extends MultiFactorPlatform {
  _MultiFactor(super.auth);
}

class _User extends UserPlatform {
  _User(FirebaseAuthPlatform auth)
      : super(
            auth,
            _MultiFactor(auth),
            PigeonUserDetails(
              userInfo: PigeonUserInfo(
                  uid: 'practice-test',
                  isAnonymous: false,
                  isEmailVerified: true),
              providerData: [],
            ));
}

class _Vocabulary implements VocabularyEngine, VocabularyRepository {
  _Vocabulary({
    this.general = _words,
    this.collections = const {},
  });

  final List<VocabularyItem> general;
  final Map<String, List<VocabularyItem>> collections;
  final reads = <String>[];
  final unavailable = <String>{};

  @override
  VocabularyRepository get repository => this;

  @override
  Future<List<VocabularyItem>> listForLanguage(String languageCode,
      {bool includeArchived = false}) async {
    reads.add(languageCode);
    if (unavailable.contains(languageCode)) {
      throw StateError('Test read failure');
    }
    return languageCode == 'General'
        ? general
        : collections[languageCode] ?? [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Progress implements ProgressEngine {
  @override
  Stream<List<LearningEvent>> watchRecentEvents(
          {int limit = 50, String? uid}) =>
      Stream.value([]);

  @override
  Stream<List<Mastery>> watchMastery({String? uid}) => Stream.value([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CallableResult<T> extends Fake implements HttpsCallableResult<T> {
  _CallableResult(this.data);
  @override
  final T data;
}

class _Functions extends Fake implements FirebaseFunctions {
  String? name;
  final callable = _Callable();
  Map<Object?, Object?>? get payload => callable.payload;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    this.name = name;
    return callable;
  }
}

class _Callable extends Fake implements HttpsCallable {
  Map<Object?, Object?>? payload;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    payload = Map<Object?, Object?>.from(parameters as Map);
    return _CallableResult({
      ..._exercise().toJson(),
      'mainLanguage': payload!['mainLanguage'],
      'practiceLanguage': payload!['practiceLanguage'],
    } as T);
  }
}

class _Practice implements AiPracticeEngine {
  PracticeSessionState? state;
  List<PracticeExercise> saved = [];
  int generations = 0;
  int sessionWrites = 0;
  bool failNextSave = false;
  bool? expanded;
  String? prompt;
  String? practiceLanguage;
  String? collection;
  List<PracticeSessionState> otherSessions = [];
  List<VocabularyItem> generatedItems = [];
  final request = Completer<PracticeExercise>();

  @override
  Future<PracticeExercise> generateForItems({
    required String userId,
    required List<VocabularyItem> items,
    String? promptHint,
    String? practiceLanguage,
    String? collection,
    bool forceRefresh = false,
    bool expansionEnabled = true,
  }) {
    generations++;
    expanded = expansionEnabled;
    generatedItems = items;
    prompt = promptHint;
    this.practiceLanguage = practiceLanguage;
    this.collection = collection;
    return request.future;
  }

  @override
  Future<void> rememberExercise(PracticeExercise exercise) async {
    saved = [
      exercise,
      ...saved.where((e) => e.sessionId != exercise.sessionId)
    ];
  }

  @override
  Future<PracticeSessionState?> loadUnfinishedSession(
      {String? sessionId}) async {
    final states = await loadUnfinishedSessions();
    return sessionId == null
        ? states.firstOrNull
        : states.where((item) => item.sessionId == sessionId).firstOrNull;
  }

  @override
  Future<List<PracticeSessionState>> loadUnfinishedSessions() async =>
      [if (state case final active?) active, ...otherSessions];

  @override
  Future<List<PracticeExercise>> loadSavedExercises() async => saved;

  @override
  Future<PracticeSessionState> checkAnswer({
    required PracticeSessionState state,
    required String response,
  }) async {
    final question = state.currentQuestion!;
    final correct = response == question.correctAnswer;
    final next = state.copyWith(results: [
      ...state.results,
      PracticeAnswerResult(
        questionId: question.id,
        vocabularyId: question.vocabularyId,
        response: response,
        correct: correct,
        verified: correct,
      ),
    ]);
    await saveSession(next);
    return next;
  }

  @override
  Future<void> saveSession(PracticeSessionState state) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('Test storage failure');
    }
    sessionWrites++;
    otherSessions = [
      if (this.state case final previous?
          when previous.sessionId != state.sessionId)
        previous,
      ...otherSessions.where((item) => item.sessionId != state.sessionId),
    ];
    this.state = state;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PracticeExercise _exercise() => const MockPracticeProvider().generate(
      vocabulary: _words.take(8).toList(),
      promptHint: 'Shopping',
      provider: 'test',
    );

Finder _sheetText(String text) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

Future<void> _pickCollection(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.text('Collection'));
  await tester.tap(find.text('Collection'));
  await tester.pumpAndSettle();
  await tester.tap(_sheetText(name));
  await tester.pumpAndSettle();
}

Future<void> _pumpHome(WidgetTester tester, _Practice practice,
    {_Vocabulary? vocab, ThemeData? theme, bool embedded = false}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final home = AiPracticeHome(
    embedded: embedded,
    practiceEngine: practice,
    progressEngine: _Progress(),
    vocabularyEngine: vocab ?? _Vocabulary(),
    refreshBilling: () async => const BillingStatus(
      plus: true,
      adFree: true,
      remaining: 0,
      used: 100,
      allowance: 100,
      purchasedCredits: 0,
      resetDate: '',
    ),
  );
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme ?? LinguliaThemes.cosmicLight,
    home: embedded
        ? Scaffold(
            body: home,
            bottomNavigationBar: WaveBottomNav(
              selectedIndex: 1,
              onDestinationSelected: (_) {},
            ),
          )
        : home,
  ));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  expect(find.byType(CircularProgressIndicator), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _Auth();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'languageList': ['ES', 'FR', 'IT'],
      'ai_practice_expansion_enabled': false,
    });
    await SharedPreferences.getInstance();
  });

  test('canonically folds accents without stripping non-Latin marks', () {
    expect(practiceSearchText('  CUÁNTO CAFe\u0301, Đ  '), 'cuanto cafe, đ');
    expect(practiceSearchText('Tiếng Việt'), 'tieng viet');
    expect(practiceSearchText('καφές'), 'καφες');
    expect(practiceSearchText('हिन्दी'), isNot(practiceSearchText('हनद')));
  });

  test('catalogue counts reuse General and include inferred memberships',
      () async {
    final vocab = _Vocabulary(collections: {
      'ES': [_words.first]
    });
    final result = await loadPracticeCollections(vocab);
    final catalogue = result.collections;
    expect(vocab.reads.toSet(), {'General', 'ES', 'FR', 'IT'});
    expect(vocab.reads, hasLength(4));
    expect(catalogue['ES'], hasLength(9));
    expect(catalogue['IT'], isNull);
    expect(catalogue['General'], hasLength(10));
    expect(result.unavailable, isEmpty);
  });

  test('assigned phrase language stays independent of its collection',
      () async {
    final old = VocabularyItem.fromLegacyPhrase(
        'old',
        {
          'phrase': 'Bonjour',
          'language': 'EN',
        },
        languageCode: 'EN',
        legacyCollection: 'ENphrases');
    final assigned = VocabularyItem.fromLegacyPhrase(
        'new',
        {
          'phrase': 'Bonjour',
          'language': 'EN',
          'phraseLanguageCode': 'FR',
        },
        languageCode: 'EN',
        legacyCollection: 'ENphrases');
    expect(old.languageCode, 'FR');
    expect(practiceWordLanguage(old), isNull);
    expect(assigned.legacyCollection, 'ENphrases');
    expect(practiceWordLanguage(assigned), 'FR');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('languageList', ['EN']);
    final result = await loadPracticeCollections(
      _Vocabulary(general: [], collections: {
        'EN': [old, assigned]
      }),
    );
    final catalog = result.collections;
    expect(catalog.keys, ['EN']);
    expect(catalog['EN'], [old, assigned]);
    expect(
        matchesPracticeLanguage(old, collection: 'EN', language: 'EN'), isTrue);
    expect(matchesPracticeLanguage(assigned, collection: 'EN', language: 'EN'),
        isFalse);
  });

  test('a display inference neither guesses nor vetoes stored phrase language',
      () async {
    const generalRecords = [
      ('Perro', null),
      ('muchos', null),
      ('la cuenta es para el', 'en'),
      ('eso', 'en'),
      ('Cuanto es el pollo aqui', 'en'),
      ('Queiro mi cuenta', 'en'),
    ];
    final old = [
      for (final (text, code) in generalRecords)
        VocabularyItem.fromLegacyPhrase(
            text,
            {
              'phrase': text,
              'language': 'General',
              if (code != null) 'languageCode': code,
            },
            legacyCollection: 'phrases'),
    ];
    expect(old.map((item) => item.languageCode), everyElement('ES'));
    expect(old.map(practiceWordLanguage), everyElement(isNull));

    final declared = VocabularyItem.fromLegacyPhrase('declared', {
      'phrase': 'Perro',
      'language': 'fr',
    });
    final secondary = VocabularyItem.fromLegacyPhrase(
      'secondary',
      {'phrase': 'Hola', 'language': 'ES', 'languageCode': 'pt'},
      languageCode: 'ES',
      legacyCollection: 'ESphrases',
    );
    final english = VocabularyItem.fromLegacyPhrase('english', {
      'phrase': 'Welcome!',
      'language': 'General',
      'languageCode': 'en',
    });
    expect(practiceWordLanguage(declared), 'FR');
    expect(declared.languageCode, 'ES');
    expect(practiceWordLanguage(secondary), 'PT');
    expect(practiceWordLanguage(english), 'EN');
    expect(
      old.every((word) =>
          matchesPracticeLanguage(word, collection: 'General', language: 'ES')),
      isTrue,
    );
    expect(
      old.any((word) =>
          matchesPracticeLanguage(word, collection: 'General', language: 'EN')),
      isFalse,
    );
  });

  testWidgets('selection count stays above Generate in embedded practice',
      (tester) async {
    final practice = _Practice()
      ..state = PracticeSessionState(exercise: _exercise());
    await _pumpHome(tester, practice,
        vocab: _Vocabulary(general: [
          ..._words.take(2),
          VocabularyItem.fromLegacyPhrase('unassigned', {'phrase': 'Perro'}),
        ]),
        embedded: true);
    await _pickCollection(tester, 'Spanish');
    final count = find.text('3 of 3 selected');
    final footer = find.byType(PracticeFooter);
    final generate = find.widgetWithText(FilledButton, 'Generate practice');
    expect(find.descendant(of: footer, matching: count).hitTestable(),
        findsOneWidget);
    expect(tester.getBottomLeft(count).dy,
        lessThan(tester.getTopLeft(generate).dy));
    final position = tester.getTopLeft(count);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(count), position);
    expect(tester.takeException(), isNull);
  });

  for (final theme in [LinguliaThemes.cosmicLight, LinguliaThemes.cosmicDark]) {
    testWidgets('scroll hint tracks remaining content in ${theme.brightness}',
        (tester) async {
      final practice = _Practice()
        ..state = PracticeSessionState(exercise: _exercise());
      await _pumpHome(tester, practice, theme: theme);
      const tall = Size(390, 1100);
      const short = Size(390, 640);
      tester.view.physicalSize = tall;
      await tester.pumpAndSettle();
      await _pickCollection(tester, 'Spanish');

      final hint = find.text('Scroll down for more').hitTestable();
      final list = find.byType(ListView);
      final generate = find.widgetWithText(FilledButton, 'Generate practice');
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(scroll.position.extentAfter, 0);
      expect(hint, findsNothing);

      tester.view.physicalSize = short;
      await tester.pumpAndSettle();
      expect(scroll.position.extentAfter, greaterThan(0));
      expect(hint, findsOneWidget);
      expect(tester.getRect(hint).top,
          greaterThanOrEqualTo(tester.getRect(list).bottom));
      expect(
          tester.getRect(hint).bottom, lessThan(tester.getRect(generate).top));
      final viewport = tester.getRect(list);
      final footer = tester.getRect(generate);

      await tester.drag(list, const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(scroll.position.extentAfter, 0);
      expect(hint, findsNothing);
      expect(find.text('Vocabulary').hitTestable(), findsOneWidget);
      expect(tester.getRect(list), viewport);
      expect(tester.getRect(generate), footer);

      await tester.drag(list, const Offset(0, 450));
      await tester.pumpAndSettle();
      expect(hint, findsOneWidget);

      tester.view.physicalSize = tall;
      await tester.pumpAndSettle();
      expect(hint, findsNothing);
    });
  }

  test('the callable receives both language codes, never a mixed word list',
      () async {
    final functions = _Functions();
    final engine = DefaultAiPracticeEngine(
      functions: functions,
      getMainLanguage: (_) async => 'fr',
      vocabularyEngine: _Vocabulary(),
      progressEngine: _Progress(),
    );
    await expectLater(
      engine.generateForItems(
        userId: 'practice-test',
        items: [_words.first, _words.last],
        practiceLanguage: 'ES',
      ),
      throwsStateError,
    );
    expect(functions.payload, isNull);
    final result = await engine.generateForItems(
      userId: 'practice-test',
      items: [_words.first],
      practiceLanguage: 'ES',
      promptHint: 'Shopping',
    );
    expect(functions.name, 'generateMultilingualPractice');
    expect(functions.payload, containsPair('vocabularyIds', ['1']));
    expect(functions.payload, containsPair('mainLanguage', 'FR'));
    expect(functions.payload, containsPair('practiceLanguage', 'ES'));
    expect(result.mainLanguage, 'FR');
    expect(result.practiceLanguage, 'ES');
  });

  test('collection callable receives exact membership for untagged words',
      () async {
    final functions = _Functions();
    final engine = DefaultAiPracticeEngine(
      functions: functions,
      getMainLanguage: (_) async => 'en',
      vocabularyEngine: _Vocabulary(),
      progressEngine: _Progress(),
    );
    final items = [
      VocabularyItem.fromLegacyPhrase('in-collection', {'phrase': '¡Hola!'},
          legacyCollection: 'ESphrases'),
      VocabularyItem.fromLegacyPhrase('from-general', {'phrase': 'Perro'},
          legacyCollection: 'phrases'),
    ];
    expect(items.map(practiceWordLanguage), everyElement(isNull));
    await engine.generateForItems(
      userId: 'practice-test',
      items: items,
      practiceLanguage: 'ES',
      collection: 'ES',
    );
    expect(functions.name, 'generateCollectionPractice');
    expect(functions.payload, containsPair('collection', 'ES'));
    expect(functions.payload, containsPair('practiceLanguage', 'ES'));
    expect(functions.payload,
        containsPair('vocabularyIds', ['in-collection', 'from-general']));
    expect(functions.payload,
        containsPair('generalVocabularyIds', ['from-general']));
    final sample = await engine.generateSampleForUser(
      userId: 'practice-test',
      items: items,
      practiceLanguage: 'ES',
      collection: 'ES',
    );
    expect(
        sample.vocabulary.map((item) => item.languageCode), everyElement('ES'));
    expect(items.map(practiceWordLanguage), everyElement(isNull));
  });

  test('automatic vocabulary retains choices and prioritises learning data',
      () {
    final now = DateTime(2026, 12, 27);
    final time = now.subtract(const Duration(days: 1));
    final choices = fillPracticeWords([
      for (final item in _words)
        item.id == '5' ? item.copyWith(createdAt: time) : item,
    ], retain: [
      '8',
      'missing'
    ], incorrect: {
      '3'
    }, mastery: [
      Mastery(vocabularyId: '4', nextReviewAt: time),
    ], now: now, random: Random(4));
    expect(choices.take(4).toList(), ['8', '3', '4', '5']);
    expect(choices, hasLength(8));
    expect(choices.contains('missing'), isFalse);
  });

  testWidgets(
      'word picker searches both forms, preserves checked state and enforces the limit',
      (tester) async {
    Set<String>? confirmed;
    await tester.pumpWidget(MaterialApp(
      theme: LinguliaThemes.cosmicDark,
      home: Builder(
          builder: (context) => FilledButton(
                onPressed: () async {
                  confirmed = await Navigator.push<Set<String>>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChoosePracticeWordsScreen(
                          items: _words,
                          selected: _words.take(8).map((w) => w.id).toSet(),
                        ),
                      ));
                },
                child: const Text('Open picker'),
              )),
    ));
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    final search = find.byType(TextField);
    await tester.enterText(search, 'CAFE');
    await tester.pumpAndSettle();
    await tester.tap(find.text('café'));
    await tester.pump();
    expect(find.text('Unselect a word to choose another.'), findsOneWidget);
    await tester.enterText(search, 'HOW MUCH');
    await tester.pumpAndSettle();
    await tester.tap(find.text('¿Cuánto es?'));
    await tester.pump();
    expect(find.text('7 of 10 selected'), findsOneWidget);
    await tester.enterText(search, 'cafe\u0301');
    await tester.pumpAndSettle();
    await tester.tap(find.text('café'));
    await tester.pump();
    await tester.tap(find.text('Use 8 words'));
    await tester.pumpAndSettle();
    expect(confirmed, contains('9'));
    expect(confirmed, isNot(contains('2')));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'empty practice has a Dictionary entry point and saved empty state',
      (tester) async {
    await _pumpHome(tester, _Practice(), vocab: _Vocabulary(general: []));
    expect(
        find.text('Add some vocabulary to start practising.'), findsOneWidget);
    expect(find.text('Add words'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Generate practice'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Saved practice'));
    await tester.pumpAndSettle();
    expect(find.text('No saved practice yet'), findsOneWidget);
  });

  testWidgets(
      'picker remains usable on a narrow phone with large text and keyboard',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 650);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(MaterialApp(
      theme: LinguliaThemes.cosmicDark,
      builder: (context, child) => MediaQuery(
        data:
            MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.7)),
        child: child!,
      ),
      home: ChoosePracticeWordsScreen(items: _words, selected: {'2'}),
    ));
    await tester.enterText(find.byType(TextField), 'cuanto');
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await tester.pumpAndSettle();
    expect(find.text('Use 1 word').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back discards picker changes; collection fills remaining spaces',
      (tester) async {
    await _pumpHome(tester, _Practice());
    await _pickCollection(tester, 'Spanish');
    await tester.ensureVisible(find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Use 0 words'))
            .onPressed,
        isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('8 of 9 selected'), findsOneWidget);
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    expect(_sheetText('9 words'), findsOneWidget);
    expect(_sheetText('10 words'), findsOneWidget);
    expect(_sheetText('1 word'), findsOneWidget);
    expect(_sheetText('Italian'), findsNothing);
    await tester.tap(_sheetText('French'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 selected'), findsOneWidget);
    expect(find.text('école'), findsOneWidget);
    await _pickCollection(tester, 'Spanish');
    expect(find.text('8 of 9 selected'), findsOneWidget);
  });

  testWidgets(
      'resume restores feedback; saved practice replays without generation',
      (tester) async {
    final exercise = _exercise();
    final question = exercise.questions.first;
    final practice = _Practice()
      ..saved = [exercise]
      ..state = PracticeSessionState(exercise: exercise, results: [
        PracticeAnswerResult(
          questionId: question.id,
          vocabularyId: question.vocabularyId,
          response: question.correctAnswer,
          correct: true,
          verified: true,
        ),
      ]);
    await _pumpHome(tester, practice, theme: LinguliaThemes.cosmicDark);
    expect(find.text('Continue Spanish practice'), findsOneWidget);
    expect(find.text('1 of 8 complete'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Correct!'), findsOneWidget);
    expect(find.text(question.correctAnswer), findsOneWidget);
    expect(practice.generations, 0);
    expect(practice.sessionWrites, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    practice.state = null;
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Continue Spanish practice'), findsNothing);
    await tester.tap(find.text('Saved practice'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping'), findsOneWidget);
    await tester.tap(find.text('Replay'));
    await tester.pumpAndSettle();
    expect(practice.generations, 0);
    expect(practice.sessionWrites, 1);
    expect(practice.state?.replay, isTrue);
    expect(practice.state?.results, isEmpty);
  });

  testWidgets(
      'generation allows cached use, locks duplicate taps and retries saving locally',
      (tester) async {
    final practice = _Practice()..failNextSave = true;
    await _pumpHome(tester, practice);
    await _pickCollection(tester, 'Spanish');
    await tester.tap(find.text('Scenario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping'));
    await tester.pumpAndSettle();
    final generate = find.text('Generate practice');
    await tester.tap(generate);
    await tester.tap(generate);
    await tester.pump();
    expect(find.text('Creating your practice…'), findsOneWidget);
    expect(practice.generations, 1);
    expect(practice.generatedItems, hasLength(8));
    expect(practice.generatedItems.every((item) => item.languageCode == 'ES'),
        isTrue);
    expect(practice.practiceLanguage, 'ES');
    expect(practice.collection, 'ES');
    expect(practice.expanded, isFalse);
    expect(practice.prompt, 'Shopping');
    practice.request.complete(_exercise());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry saving practice'));
    await tester.pumpAndSettle();
    expect(practice.generations, 1);
    expect(practice.saved, hasLength(1));
    expect(practice.sessionWrites, 1);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets(
      'picker lists every nonempty collection, including untagged words',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('languageList', ['ES', 'EN', 'ZH', 'IT']);
    const untagged = VocabularyItem(
        id: 'legacy', surfaceForm: '...', recordedLanguageCode: 'General');
    await _pumpHome(tester, _Practice(),
        vocab: _Vocabulary(general: [
          untagged
        ], collections: {
          'ES': [untagged],
          'EN': [untagged],
          'ZH': [untagged],
        }));
    expect(find.text('Choose a collection'), findsOneWidget);
    expect(find.text('Language'), findsNothing);
    expect(find.text('Vocabulary'), findsNothing);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Generate practice'))
            .onPressed,
        isNull);
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    for (final name in ['General', 'Chinese', 'English', 'Spanish']) {
      expect(_sheetText(name), findsOneWidget);
    }
    expect(_sheetText('1 word'), findsNWidgets(4));
    expect(_sheetText('Italian'), findsNothing);
    expect(find.text('All dictionary words'), findsNothing);
  });

  testWidgets('empty Chinese is omitted and an unavailable read is identified',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('languageList', ['ES', 'ZH']);
    final vocab = _Vocabulary(collections: {'ZH': []});
    await _pumpHome(tester, _Practice(), vocab: vocab);
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    expect(_sheetText('Chinese'), findsNothing);
    expect(_sheetText('Only collections with saved words are shown.'),
        findsOneWidget);
    expect(find.textContaining('Could not load Chinese'), findsNothing);

    vocab.unavailable.add('ZH');
    await tester.tap(_sheetText('Refresh vocabulary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    expect(_sheetText('Chinese'), findsNothing);
    expect(find.textContaining('Could not load Chinese'), findsOneWidget);

    vocab.unavailable.clear();
    vocab.collections['ZH']!.add(const VocabularyItem(
        id: 'legacy-zh', surfaceForm: '早上好', recordedLanguageCode: 'General'));
    await tester.tap(_sheetText('Refresh vocabulary'));
    await tester.pumpAndSettle();
    await _pickCollection(tester, 'Chinese');
    expect(find.text('早上好'), findsOneWidget);
    expect(find.text('1 of 1 selected'), findsOneWidget);
  });

  testWidgets('legacy session uses saved vocabulary to recover its collection',
      (tester) async {
    final spanish = List.generate(
      17,
      (index) => VocabularyItem(
        id: 'spanish-$index',
        surfaceForm: index == 0 ? 'alquiler' : 'frase $index',
        languageCode: 'ES',
        recordedLanguageCode: 'General',
      ),
    );
    final legacy = const MockPracticeProvider().generate(
      vocabulary: [
        for (final item in spanish.take(8))
          item.copyWith(languageCode: 'General'),
      ],
      provider: 'test',
    );
    final question = legacy.questions.first;
    final practice = _Practice()
      ..state = PracticeSessionState.fromJson(PracticeSessionState(
        exercise: legacy,
        results: [
          PracticeAnswerResult(
            questionId: question.id,
            vocabularyId: question.vocabularyId,
            response: question.correctAnswer,
            correct: true,
            verified: true,
          ),
        ],
      ).toJson());
    await _pumpHome(
      tester,
      practice,
      vocab: _Vocabulary(general: [...spanish, _words.last]),
    );
    expect(find.text('Continue Spanish practice'), findsOneWidget);
    expect(find.text('1 of 8 complete'), findsOneWidget);
    expect(find.text('Choose a collection'), findsOneWidget);

    await _pickCollection(tester, 'Spanish');
    expect(find.text('8 of 17 selected'), findsOneWidget);
    await tester.ensureVisible(find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('8 of 17 selected'), findsOneWidget);
    expect(find.text('Choose up to 8 per practice.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'frase 16');
    await tester.pumpAndSettle();
    final word = find.widgetWithText(ListTile, 'frase 16');
    expect(word, findsOneWidget);
    expect(find.text('8 of 17 selected'), findsOneWidget);
    await tester.tap(find.text('Clear all'));
    await tester.tap(word);
    await tester.pumpAndSettle();
    expect(find.text('1 of 17 selected'), findsOneWidget);
    await tester.tap(find.text('Use 1 word'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 17 selected'), findsOneWidget);
    await tester.ensureVisible(find.text('Resume'));
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Correct!'), findsOneWidget);
    expect(practice.sessionWrites, 0);
    expect(practice.generations, 0);
  });

  test('legacy collection inference requires all saved words', () {
    final exercise = const MockPracticeProvider().generate(
      vocabulary: [_words.first, _words.last],
    );
    expect(
      inferPracticeCollection(exercise, {
        'ES': [_words.first],
        'FR': [_words.last],
      }),
      isNull,
    );
  });

  testWidgets('Spanish practices an untagged word and names its continue card',
      (tester) async {
    final legacy = VocabularyItem.fromLegacyPhrase(
        'legacy', {'phrase': 'Bonjour, comment allez-vous ?'},
        languageCode: 'ES', legacyCollection: 'ESphrases');
    expect(practiceWordLanguage(legacy), isNull);
    final practice = _Practice();
    await _pumpHome(tester, practice,
        vocab: _Vocabulary(general: [
          _words.last
        ], collections: {
          'ES': [legacy, _words.first]
        }));
    await _pickCollection(tester, 'Spanish');
    expect(find.text('Language'), findsNothing);
    expect(find.text(legacy.surfaceForm), findsOneWidget);
    expect(find.text('école'), findsNothing);
    await tester.tap(find.text('Generate practice'));
    await tester.pump();
    expect(practice.generatedItems.map((item) => item.id),
        unorderedEquals(['legacy', '1']));
    expect(practice.practiceLanguage, 'ES');
    expect(practice.collection, 'ES');
    final exercise = const MockPracticeProvider()
        .generate(vocabulary: practice.generatedItems, provider: 'test');
    practice.request.complete(exercise);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextField), exercise.questions.first.correctAnswer);
    await tester.ensureVisible(find.text('Check'));
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(find.text('Correct!'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Continue Spanish practice'), findsOneWidget);
    expect(find.text('1 of 2 complete'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Correct!'), findsOneWidget);
    expect(practice.generations, 1);
    expect(practiceWordLanguage(legacy), isNull);
  });

  testWidgets('General asks once and remembers its language across visits',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('preferred_learning_language.practice-test', 'FR');
    final vocab = _Vocabulary(general: [
      VocabularyItem.fromLegacyPhrase('old', {'phrase': 'Hola, buenos días.'}),
      const VocabularyItem(id: 'unknown', surfaceForm: '12345'),
      _words.last,
    ], collections: {
      'ES': [_words.first],
    });
    final practice = _Practice();
    await _pumpHome(tester, practice, vocab: vocab);
    await _pickCollection(tester, 'General');
    expect(find.text('Choose a practice language'), findsOneWidget);
    await tester.tap(_sheetText('Spanish'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 3 selected'), findsOneWidget);
    expect(find.text('Hola, buenos días.'), findsOneWidget);
    expect(find.text('12345'), findsOneWidget);
    expect(find.text('école'), findsNothing);
    expect(find.text('alquiler'), findsNothing);
    await _pickCollection(tester, 'French');
    await _pickCollection(tester, 'General');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('2 of 3 selected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _pumpHome(tester, practice, vocab: vocab);
    await _pickCollection(tester, 'General');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Spanish'), findsOneWidget);
    await tester.tap(find.text('Generate practice'));
    await tester.pump();
    expect(practice.generatedItems.map((item) => item.id),
        unorderedEquals(['old', 'unknown']));
    expect(practice.practiceLanguage, 'ES');
    expect(practice.collection, 'General');
    practice.request.complete(const MockPracticeProvider()
        .generate(vocabulary: practice.generatedItems, provider: 'test'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    final reloaded = PracticeSessionState.fromJson(practice.state!.toJson());
    practice.state = reloaded;
    await tester.pumpWidget(const SizedBox());
    await _pumpHome(tester, practice, vocab: vocab);
    expect(find.text('Continue General practice'), findsOneWidget);
    expect(find.text('Continue Spanish practice'), findsNothing);
  });

  testWidgets(
      'legacy unknown resumes without guessing; older sessions are saved',
      (tester) async {
    final legacy = const MockPracticeProvider().generate(vocabulary: const [
      VocabularyItem(id: 'legacy', surfaceForm: 'hola'),
    ]);
    final older = PracticeExercise.fromJson({
      ..._exercise().toJson(),
      'sessionId': 'older',
    });
    final practice = _Practice()
      ..state = PracticeSessionState(exercise: legacy)
      ..otherSessions = [PracticeSessionState(exercise: older)];
    await _pumpHome(tester, practice);
    expect(find.text('Continue practice'), findsOneWidget);
    await tester.tap(find.text('Saved practice'));
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsNWidgets(2));
    final spanishCard = find
        .ancestor(of: find.text('Shopping'), matching: find.byType(Padding))
        .first;
    await tester.ensureVisible(
        find.descendant(of: spanishCard, matching: find.text('Resume')));
    await tester
        .tap(find.descendant(of: spanishCard, matching: find.text('Resume')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(practice.generations, 0);
  });
}

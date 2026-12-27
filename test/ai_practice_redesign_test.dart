// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:math';

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/ai_practice/ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/mock_practice_provider.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_home.dart';
import 'package:LingoMate/features/ai_practice/choose_practice_words_screen.dart';
import 'package:LingoMate/features/ai_practice/practice_vocabulary.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';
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

  @override
  VocabularyRepository get repository => this;

  @override
  Future<List<VocabularyItem>> listForLanguage(String languageCode,
      {bool includeArchived = false}) async {
    reads.add(languageCode);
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

class _Practice implements AiPracticeEngine {
  PracticeSessionState? state;
  List<PracticeExercise> saved = [];
  int generations = 0;
  int sessionWrites = 0;
  bool failNextSave = false;
  bool? expanded;
  String? prompt;
  List<VocabularyItem> generatedItems = [];
  final request = Completer<PracticeExercise>();

  @override
  Future<PracticeExercise> generateForItems({
    required String userId,
    required List<VocabularyItem> items,
    String? promptHint,
    bool forceRefresh = false,
    bool expansionEnabled = true,
  }) {
    generations++;
    expanded = expansionEnabled;
    generatedItems = items;
    prompt = promptHint;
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
  Future<PracticeSessionState?> loadUnfinishedSession() async => state;

  @override
  Future<List<PracticeExercise>> loadSavedExercises() async => saved;

  @override
  Future<void> saveSession(PracticeSessionState state) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('Test storage failure');
    }
    sessionWrites++;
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

Future<void> _pumpHome(WidgetTester tester, _Practice practice,
    {_Vocabulary? vocab, ThemeData? theme}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? LinguliaThemes.cosmicLight,
    home: AiPracticeHome(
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
    ),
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
    final catalogue = await loadPracticeCollections(vocab);
    expect(vocab.reads.toSet(), {'General', 'ES', 'FR', 'IT'});
    expect(vocab.reads, hasLength(4));
    expect(catalogue['ES'], hasLength(9));
    expect(catalogue['IT'], isEmpty);
    expect(catalogue[allPracticeWords], hasLength(10));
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
    expect(find.text('7 of 8 selected'), findsOneWidget);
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
    expect(find.text('Let’s build your vocabulary'), findsOneWidget);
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
    expect(find.text('8 of 8 selected'), findsOneWidget);
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    expect(find.text('9 words'), findsOneWidget);
    await tester.tap(find.text('Spanish'));
    await tester.pumpAndSettle();
    expect(find.text('8 of 8 selected'), findsOneWidget);
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Italian'));
    await tester.pumpAndSettle();
    expect(find.text('No words in this collection yet.'), findsOneWidget);
    expect(find.text('Choose another collection'), findsOneWidget);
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
    expect(find.text('Spanish practice'), findsOneWidget);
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
    expect(find.text('Spanish practice'), findsNothing);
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
}

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/features/shell/wave_bottom_nav.dart';
import 'package:LingoMate/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    setupFirebaseCoreMocks();
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'test',
          appId: '1:test:web:test',
          messagingSenderId: 'test',
          projectId: 'test',
        ),
      );
    } catch (_) {
      // Already initialized by a prior suite in the same process.
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpShell(
    WidgetTester tester, {
    Size size = const Size(402, 874),
    ShellFeature? feature,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicLight,
        home: MainShell(initialFeature: feature),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('Wave bottom nav shows Add Home Menu with Home center',
      (tester) async {
    await pumpShell(tester);

    expect(find.byType(WaveBottomNav), findsOneWidget);
    expect(find.text('Add'), findsWidgets);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Menu'), findsWidgets);
    expect(find.text('Lingulia'), findsOneWidget);
    expect(find.text('Memorising Made Simple'), findsOneWidget);
    expect(find.text('Word of the Day'), findsOneWidget);
    expect(find.text('Daily Review'), findsOneWidget);
    expect(find.text('My Dictionary'), findsOneWidget);
    expect(find.byKey(const Key('home_quick_add_field')), findsOneWidget);
    expect(find.byKey(const Key('home_quick_add_button')), findsOneWidget);
    expect(find.byTooltip('Add'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    expect(find.byKey(const Key('lingulia_logo')), findsOneWidget);
    expect(find.text('Enter a word or phrase'), findsOneWidget);
    expect(find.byKey(const Key('home_dictionary_search')), findsOneWidget);
    expect(find.byKey(const Key('home_filter_all')), findsOneWidget);
    expect(find.byKey(const Key('home_dictionary_page_next')), findsNothing);
    expect(find.byKey(const Key('word_of_the_day_speaker')), findsOneWidget);
    final wordOfTheDay = tester.widget<Text>(
      find.byKey(const Key('word_of_the_day_phrase')),
    );
    expect(wordOfTheDay.textAlign, TextAlign.center);
    expect(find.byKey(const Key('shortcut_dictionary')), findsNothing);
    expect(find.byKey(const Key('shortcut_collections')), findsOneWidget);
    expect(find.byKey(const Key('shortcut_remember')), findsOneWidget);
    expect(find.byKey(const Key('shortcut_games')), findsOneWidget);
    expect(find.byKey(const Key('shortcut_ai')), findsOneWidget);
    expect(find.byKey(const Key('shortcut_progress')), findsNothing);
    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('Remember'), findsOneWidget);
    expect(find.text('Games'), findsOneWidget);
    expect(find.text('AI Practice'), findsOneWidget);
    expect(find.text('General'), findsNothing);
  });

  test('Language filters come from saved phrase languages, not collections', () {
    expect(
      languageFilterCodesFromPhrases(['General', 'ES', 'EN', 'es', 'General']),
      ['EN', 'ES'],
    );
    expect(languageDisplayName('ES'), 'Spanish');
    expect(languageDisplayName('EN'), 'English');
    expect(languageDisplayName('en'), 'English');
  });

  test('Home language uses phrase text before a stored en code', () {
    final spanishStoredAsEnglish = VocabularyItem.fromLegacyPhrase(
      'de-vino',
      {
        'phrase': 'de vino',
        'language': 'General',
        'languageCode': 'en',
        'translation': null,
      },
    );
    expect(spanishStoredAsEnglish.languageCode, 'ES');
    expect(spanishStoredAsEnglish.gloss, isNull);
    expect(languageDisplayName(spanishStoredAsEnglish.languageCode), 'Spanish');

    final englishPhrase = VocabularyItem.fromLegacyPhrase(
      'welcome',
      {
        'phrase': 'Welcome!',
        'language': 'General',
      },
    );
    expect(englishPhrase.languageCode, 'EN');
    expect(englishPhrase.gloss, isNull);
    expect(languageDisplayName(englishPhrase.languageCode), 'English');

    final uncertain = VocabularyItem.fromLegacyPhrase(
      'ok',
      {
        'phrase': 'ok',
        'language': 'General',
      },
    );
    expect(uncertain.languageCode, 'General');
    expect(uncertain.gloss, isNull);

    final uncertainWithStoredCode = VocabularyItem.fromLegacyPhrase(
      'ok-en',
      {
        'phrase': 'ok',
        'language': 'General',
        'languageCode': 'en',
      },
    );
    expect(uncertainWithStoredCode.languageCode, 'en');

    expect(
      languageFilterCodesFromPhrases([
        spanishStoredAsEnglish.languageCode,
        englishPhrase.languageCode,
        uncertain.languageCode,
      ]),
      ['EN', 'ES'],
    );

    final perro = VocabularyItem.fromLegacyPhrase(
      'perro',
      {
        'phrase': 'Perro',
        'language': 'General',
      },
    );
    expect(perro.languageCode, 'ES');
    expect(perro.gloss, isNull);

    final savedMeaning = VocabularyItem.fromLegacyPhrase(
      'alquiler',
      {
        'phrase': 'alquiler',
        'language': 'General',
        'translation': 'Hire ',
      },
    );
    expect(savedMeaning.gloss, 'Hire');
    expect(savedMeaning.languageCode, 'ES');
  });

  testWidgets('Shortcut labels stay fully visible at iPhone width',
      (tester) async {
    await pumpShell(tester, size: const Size(375, 812));

    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('Remember'), findsOneWidget);
    expect(find.text('Games'), findsOneWidget);
    expect(find.text('AI Practice'), findsOneWidget);
    expect(find.byKey(const Key('home_filter_all')), findsOneWidget);
    expect(find.text('General'), findsNothing);
  });

  testWidgets('Add and Menu tabs switch without Material NavigationBar',
      (tester) async {
    await pumpShell(tester);

    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.text('Add').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Translate and Add Phrase'), findsOneWidget);
    expect(find.text('Quick Languages'), findsOneWidget);
    expect(find.text('Save to Collection'), findsOneWidget);
    expect(find.text('Add to Collection'), findsOneWidget);
    expect(find.byKey(const Key('add_swap_languages')), findsOneWidget);
    expect(find.byKey(const Key('add_to_collection_button')), findsOneWidget);
    // Quick Languages must appear above Save to Collection in the tree.
    final quickY = tester.getTopLeft(find.text('Quick Languages')).dy;
    final saveY = tester.getTopLeft(find.text('Save to Collection')).dy;
    expect(quickY < saveY, isTrue);

    await tester.tap(find.text('Menu').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Jump into any Lingulia feature'), findsOneWidget);

    await tester.tap(find.text('Home').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Memorising Made Simple'), findsOneWidget);
  });

  testWidgets('Home dictionary search plus and collapse stay usable',
      (tester) async {
    await pumpShell(tester);

    expect(find.text('Sign in to see your dictionary'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('home_quick_add_field')),
      'hola',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('home_quick_add_button')));
    await tester.pump();
    expect(find.text('Please sign in to add phrases.'), findsOneWidget);
    expect(find.text('hola'), findsWidgets);
    expect(find.text('Sign in to see your dictionary'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('home_quick_add_field')), '');
    await tester.pump();
    await tester.tap(find.byKey(const Key('home_quick_add_button')));
    await tester.pump();
    expect(find.text('Sign in to see your dictionary'), findsOneWidget);
    expect(find.text('No meaning saved'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('home_dictionary_search')),
      'perro',
    );
    await tester.pump();
    expect(find.text('perro'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home_filter_all')));
    await tester.pump();

    await tester.drag(
      find.byKey(const Key('home_scroll_view')),
      const Offset(0, -280),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('My Dictionary'), findsOneWidget);
    expect(find.byKey(const Key('home_quick_add_field')), findsOneWidget);
    expect(find.byKey(const Key('home_dictionary_search')), findsOneWidget);
    expect(find.byType(WaveBottomNav), findsOneWidget);

    await tester.tap(find.text('Add').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Translate and Add Phrase'), findsOneWidget);
  });

  testWidgets('Games Hub feature keeps wave bottom nav', (tester) async {
    await pumpShell(tester, feature: ShellFeature.gamesHub);

    expect(find.byType(WaveBottomNav), findsOneWidget);
    expect(find.text('Games Hub'), findsOneWidget);
    expect(find.byKey(const Key('learn_home_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('learn_home_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Memorising Made Simple'), findsOneWidget);
  });

  testWidgets('Desktop sidebar exposes same destinations', (tester) async {
    await pumpShell(tester, size: const Size(1100, 800));

    expect(find.byType(WaveBottomNav), findsNothing);
    expect(find.text('Add'), findsWidgets);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Menu'), findsWidgets);
    expect(find.text('Dictionary'), findsWidgets);
    expect(find.text('Games Hub'), findsWidgets);
  });

  testWidgets('Menu Dictionary shows a table and All filter', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.text('Menu').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('All saved phrases with language filters'), findsOneWidget);

    await tester.tap(find.text('Dictionary'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('dictionary_filter_all')), findsOneWidget);
    expect(find.byKey(const Key('dictionary_table_header')), findsOneWidget);
    expect(find.text('Phrase'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Meaning'), findsOneWidget);
    expect(
      find.text('Sign in to see your saved phrases. Nothing is shown until then.'),
      findsOneWidget,
    );
    expect(find.text('Enter your phrase'), findsNothing);

    await tester.tap(find.byKey(const Key('dictionary_filter_all')));
    await tester.pump();
    expect(find.byKey(const Key('dictionary_filter_all')), findsOneWidget);
  });

  testWidgets('Collections keeps the list and offers create', (tester) async {
    await pumpShell(tester, feature: ShellFeature.collections);

    expect(find.text('Collections'), findsWidgets);
    expect(find.text('General'), findsWidgets);
    expect(find.byKey(const Key('collections_create_cta')), findsOneWidget);

    await tester.tap(find.byKey(const Key('collections_create_cta')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Create collection'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('collections_create_code_field')),
      'FR',
    );
    await tester.tap(find.byKey(const Key('collections_create_confirm')));
    await tester.pump();
    expect(find.text('Please sign in to create a collection.'), findsOneWidget);
    expect(find.text('FR'), findsWidgets);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('languageList'), isNull);
  });

  testWidgets('Tapping outside Home fields dismisses focus', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.byKey(const Key('home_quick_add_field')));
    await tester.pump();
    expect(
      tester.testTextInput.isVisible ||
          FocusManager.instance.primaryFocus?.hasFocus == true,
      isTrue,
    );

    await tester.tap(find.text('Memorising Made Simple'));
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;
    expect(focused?.context?.widget, isNot(isA<EditableText>()));
    expect(find.byKey(const Key('home_quick_add_field')), findsOneWidget);
    expect(find.text('My Dictionary'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home_dictionary_search')));
    await tester.pump();
    await tester.tap(find.text('Memorising Made Simple'));
    await tester.pump();
    expect(find.text('My Dictionary'), findsOneWidget);
    expect(find.byType(WaveBottomNav), findsOneWidget);
  });

  testWidgets('Progress shows collection progress without invented counts',
      (tester) async {
    await pumpShell(tester, feature: ShellFeature.progress);

    expect(find.text('Progress'), findsWidgets);
    expect(find.byKey(const Key('progress_collections_heading')), findsOneWidget);
    expect(
      find.text('Sign in to see collection progress. Nothing is counted until then.'),
      findsOneWidget,
    );
    expect(find.textContaining('mastered'), findsNothing);
  });

  testWidgets('Lingulia header uses the brand purple with readable text',
      (tester) async {
    await pumpShell(tester);

    final header = tester.widget<SliverPersistentHeader>(
      find.byType(SliverPersistentHeader).first,
    );
    expect(header.delegate, isNotNull);

    final title = tester.widget<Text>(find.text('Lingulia'));
    expect(title.style?.color, Colors.white);
    expect(find.byKey(const Key('lingulia_header')), findsOneWidget);
  });
}

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';
import 'package:LingoMate/features/phrase_management/change_phrase_category_dialog.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';
import 'package:LingoMate/theme/app_theme.dart';

class _Vocabulary extends Fake implements VocabularyEngine {
  _Vocabulary(this.repository);

  @override
  final _VocabularyRepository repository;

  VocabularyItem? lastUpdate;

  @override
  Future<VocabularyItem> updateItem(VocabularyItem item) async {
    lastUpdate = item;
    return item;
  }
}

class _VocabularyRepository extends Fake implements VocabularyRepository {
  @override
  Future<List<VocabularyItem>> listForLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) async =>
      const [];
}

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
    } catch (_) {}
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      LanguageCollectionStore.prefsKey: ['General', 'ES'],
    });
  });

  testWidgets('Welcome scaffold stays transparent so app bar corners show the page',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      theme: LinguliaThemes.cosmicDark,
      home: const WelcomeScreen(firebaseInitialized: false),
    ));
    await tester.pump();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, Colors.transparent);
    expect(LinguliaThemes.cosmicDark.scaffoldBackgroundColor, Colors.transparent);
    expect(find.text('Learning Made Simple'), findsOneWidget);
  });

  testWidgets('Translate flags stay square and unstretched', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      theme: LinguliaThemes.cosmicDark,
      home: const PhraseManagementScreen(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Auto-detect'), findsOneWidget);
    expect(find.text('Spanish'), findsOneWidget);

    final images = tester.widgetList<Image>(find.byType(Image)).where((image) {
      final provider = image.image;
      return provider is AssetImage &&
          provider.assetName.contains('languageImage');
    });
    expect(images, isNotEmpty);
    for (final image in images) {
      expect(image.width, image.height);
      expect(image.fit, BoxFit.contain);
    }
  });

  testWidgets('category popup saves a new collection for the card',
      (tester) async {
    final vocabulary = _Vocabulary(_VocabularyRepository());
    const item = VocabularyItem(
      id: 'sol',
      surfaceForm: 'Sol',
      languageCode: 'General',
      legacyCollection: 'phrases',
    );

    await tester.pumpWidget(MaterialApp(
      theme: LinguliaThemes.cosmicDark,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showChangePhraseCategoryDialog(
            context,
            vocabulary: vocabulary,
            item: item,
            filterCodes: const ['ES'],
          ),
          child: const Text('Open'),
        ),
      ),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Change category'), findsOneWidget);

    await tester.tap(find.byKey(const Key('change_category_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spanish').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('change_category_save')));
    await tester.pumpAndSettle();

    expect(vocabulary.lastUpdate?.languageCode, 'ES');
    expect(vocabulary.lastUpdate?.legacyCollection, 'phrases');
    expect(find.text('Change category'), findsNothing);
  });
}

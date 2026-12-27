import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/home/dictionary_translate_dialog.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/theme/app_theme.dart';

void main() {
  const items = [
    VocabularyItem(
      id: '1',
      surfaceForm: 'Welcome!',
      gloss: 'a greeting',
      languageCode: 'en',
      legacyCollection: 'phrases',
    ),
    VocabularyItem(
      id: '2',
      surfaceForm: 'Perro',
      languageCode: 'es',
      legacyCollection: 'phrases',
    ),
    VocabularyItem(
      id: '3',
      surfaceForm: 'Casa',
      gloss: 'house',
      glossLanguage: 'en',
      languageCode: 'es',
      legacyCollection: 'ESphrases',
    ),
  ];

  Future<void> pumpDialog(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.themeFor(
          family: LinguliaThemeFamily.cosmic,
          brightness: Brightness.light,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDictionaryTranslateDialog(
                context: context,
                items: items,
                collectionCodes: const ['General'],
                loadMainLanguage: () async => 'en',
                loadCollections: () async => const ['General', 'ES'],
                fillMissing: (item, target) async {
                  expect(target, 'en');
                  return item.meaningIn(target) == null;
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('opens with main language and skips existing meanings',
      (tester) async {
    await pumpDialog(tester);

    expect(find.byKey(const Key('dictionary_translate_dialog')), findsOneWidget);
    expect(find.byKey(const Key('dictionary_translate_scope_dropdown')), findsOneWidget);
    expect(find.text('All collections'), findsOneWidget);
    await tester.tap(find.byKey(const Key('dictionary_translate_scope_dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('General'), findsWidgets);
    expect(find.text('Spanish'), findsWidgets);
    await tester.tap(find.text('All collections').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const Key('dictionary_translate_language_toggle')),
          )
          .value,
      isFalse,
    );

    await tester.tap(find.byKey(const Key('dictionary_translate_language_toggle')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('dictionary_translate_language_dropdown')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('dictionary_translate_language_toggle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dictionary_translate_apply')));
    await tester.pumpAndSettle();

    expect(
      find.text('Translated 1 · Skipped 2 · Failed 0'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('dictionary_translate_retry')), findsNothing);
  });

  testWidgets('shows retry when any entry fails', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.themeFor(
          family: LinguliaThemeFamily.cosmic,
          brightness: Brightness.light,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDictionaryTranslateDialog(
                context: context,
                items: items,
                collectionCodes: const ['General'],
                loadMainLanguage: () async => 'en',
                loadCollections: () async => const ['General', 'ES'],
                fillMissing: (item, target) async {
                  throw StateError('unavailable');
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dictionary_translate_apply')));
    await tester.pumpAndSettle();

    expect(find.text('Translated 0 · Skipped 2 · Failed 1'), findsOneWidget);
    expect(find.byKey(const Key('dictionary_translate_retry')), findsOneWidget);
    expect(find.text('Retry failed'), findsOneWidget);
  });

  testWidgets('lists a newly created empty collection', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.themeFor(
          family: LinguliaThemeFamily.cosmic,
          brightness: Brightness.light,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDictionaryTranslateDialog(
                context: context,
                items: items,
                collectionCodes: const ['General'],
                loadMainLanguage: () async => 'en',
                loadCollections: () async => const ['General', 'ES', 'FR'],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dictionary_translate_scope_dropdown')), findsOneWidget);
    expect(find.text('All collections'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dictionary_translate_scope_dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('General'), findsWidgets);
    expect(find.text('Spanish'), findsWidgets);
    expect(find.text('French'), findsWidgets);

    await tester.tap(find.text('French').last);
    await tester.pumpAndSettle();
    expect(find.text('French'), findsOneWidget);
  });
}

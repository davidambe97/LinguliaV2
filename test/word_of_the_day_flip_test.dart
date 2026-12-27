import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/word_of_the_day_flip.dart';
import 'package:LingoMate/theme/app_theme.dart';

void main() {
  const item = VocabularyItem(
    id: 'gracias',
    surfaceForm: 'Muchas gracias',
    gloss: 'Thank you very much',
    languageCode: 'ES',
  );

  testWidgets('flips to the saved translation and closes when tapped away',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.auroraLight,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showWordOfTheDayFlip(
                  context,
                  item: item,
                  phrase: item.surfaceForm,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('word_of_the_day_flip')), findsOneWidget);
    expect(find.byKey(const Key('word_of_the_day_back')), findsOneWidget);
    expect(find.text('Thank you very much'), findsOneWidget);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('word_of_the_day_flip')), findsNothing);
    expect(find.text('Thank you very much'), findsNothing);
  });
}

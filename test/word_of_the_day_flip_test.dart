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

  testWidgets('card front hides the translation until the card flips',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.auroraLight,
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: WordOfTheDayCardFace(
                phrase: 'Muchas gracias',
                item: item,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Muchas gracias'), findsOneWidget);
    expect(find.text('Thank you very much'), findsNothing);
    expect(find.text('Tap for translation'), findsNothing);
    expect(find.text('Tap for original'), findsNothing);
  });

  testWidgets('the same card comes forward, flips, and reverses on tap away',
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
                  origin: const Rect.fromLTWH(40, 120, 320, 168),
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
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('word_of_the_day_front')), findsOneWidget);
    expect(find.text('Muchas gracias'), findsWidgets);
    expect(find.text('Thank you very much'), findsNothing);

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('word_of_the_day_flip')), findsOneWidget);
    expect(find.byKey(const Key('word_of_the_day_back')), findsOneWidget);
    expect(find.text('Thank you very much'), findsOneWidget);
    expect(find.text('Word of the Day'), findsWidgets);
    expect(find.text('Tap for original'), findsNothing);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('word_of_the_day_flip')), findsNothing);
    expect(find.text('Thank you very much'), findsNothing);
  });

  testWidgets('dark mode shows the header hint and swaps it on the back face',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicDark,
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: WordOfTheDayCardFace(
                phrase: 'Muchas gracias',
                item: item,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Tap for translation'), findsOneWidget);
    expect(find.text('Tap for original'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicDark,
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: WordOfTheDayCardFace(
                phrase: 'Muchas gracias',
                item: item,
                back: true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Tap for original'), findsOneWidget);
    expect(find.text('Tap for translation'), findsNothing);
  });
}

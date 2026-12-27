import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/home/dictionary_membership.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

VocabularyItem phraseIn(String collection, String phrase) =>
    VocabularyItem.fromLegacyPhrase(
      phrase,
      {'phrase': phrase, 'language': collection},
      legacyCollection:
          collection == 'General' ? 'phrases' : '${collection}phrases',
    );

void main() {
  test('explicit collections do not overlap just because of detected language',
      () {
    final spanishInEnglish = phraseIn('EN', 'Muchas gracias');
    final englishInSpanish = phraseIn('ES', 'Hello');

    expect(spanishInEnglish.languageCode, 'ES');
    expect(englishInSpanish.languageCode, 'EN');
    expect(storedCollectionCode(spanishInEnglish), 'EN');
    expect(matchesDictionaryCollection(spanishInEnglish, 'EN'), isTrue);
    expect(matchesDictionaryCollection(englishInSpanish, 'EN'), isFalse);
    expect(matchesDictionaryCollection(spanishInEnglish, 'ES'), isFalse);
    expect(matchesDictionaryCollection(englishInSpanish, 'ES'), isTrue);
    expect(matchesDictionaryCollection(spanishInEnglish, 'General'), isFalse);
    expect(
      dictionaryCardLabel(spanishInEnglish),
      'English collection · Spanish text',
    );
    expect(dictionaryCardLabel(phraseIn('EN', 'Welcome!')), 'English');
  });

  test('General keeps its phrases and supplies inferred language lists', () {
    final english = phraseIn('General', 'Welcome!');
    final spanish = phraseIn('General', 'Perro');
    final unknown = phraseIn('General', 'XYZ');

    expect(matchesDictionaryCollection(english, 'EN'), isTrue);
    expect(matchesDictionaryCollection(spanish, 'EN'), isFalse);
    expect(matchesDictionaryCollection(spanish, 'ES'), isTrue);
    expect(matchesDictionaryCollection(unknown, 'EN'), isFalse);
    for (final item in [english, spanish, unknown]) {
      expect(matchesDictionaryCollection(item, 'General'), isTrue);
    }
  });
}

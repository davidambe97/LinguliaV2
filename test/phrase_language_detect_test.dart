import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/shared/language/phrase_language_detect.dart';

void main() {
  test('detects Spanish phrases even when they are short', () {
    expect(detectPhraseLanguage('de vino'), 'ES');
    expect(detectPhraseLanguage('perdon'), 'ES');
    expect(detectPhraseLanguage('Quiero'), 'ES');
    expect(detectPhraseLanguage('Perro'), 'ES');
    expect(detectPhraseLanguage('Tres'), 'ES');
  });

  test('detects an English greeting', () {
    expect(detectPhraseLanguage('Welcome!'), 'EN');
  });

  test('leaves an uncertain short token undetected', () {
    expect(detectPhraseLanguage('ok'), isNull);
    expect(detectPhraseLanguage('Sol'), isNull);
  });
}

import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech_settings.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech_voice.dart';
import 'package:LingoMate/shared/language/phrase_language_detect.dart';

void main() {
  test('normalizes regional speech locales', () {
    expect(normalizeSpeechLocale('es_ES'), 'es-ES');
    expect(normalizeSpeechLocale('zh-hant'), 'zh-Hant');
    expect(normalizeSpeechLocale('General'), '');
  });

  test('prefers a local matching voice over a remote one', () {
    const voices = [
      _Voice('remote-es', 'es-ES', false),
      _Voice('local-es', 'es-MX', true),
      _Voice('local-fr', 'fr-FR', true),
    ];
    final match = bestSpeechVoice(
      voices,
      'es-ES',
      localeOf: (voice) => voice.locale,
      isLocal: (voice) => voice.local,
    );
    expect(match?.name, 'local-es');
  });

  test('does not pick a different language', () {
    const voices = [_Voice('en', 'en-US', true)];
    expect(
      bestSpeechVoice(
        voices,
        'de-DE',
        localeOf: (voice) => voice.locale,
        isLocal: (voice) => voice.local,
      ),
      isNull,
    );
  });

  test('falls back to another language voice when the match is missing', () {
    const voices = [_Voice('en', 'en-US', true)];
    final match = resolveSpeechVoice(
      voices,
      'es-ES',
      localeOf: (voice) => voice.locale,
      isLocal: (voice) => voice.local,
    );
    expect(match?.name, 'en');
  });

  test('uses a remote voice of the same language before another language', () {
    const voices = [
      _Voice('remote-es', 'es-ES', false),
      _Voice('local-en', 'en-US', true),
    ];
    final match = resolveSpeechVoice(
      voices,
      'es-ES',
      localeOf: (voice) => voice.locale,
      isLocal: (voice) => voice.local,
    );
    expect(match?.name, 'remote-es');
  });

  test('uses the saved word language, then the phrase text', () {
    expect(speechLocaleFor('ES'), 'es-ES');
    expect(speechLocaleFor('FR'), 'fr-FR');
    expect(speechLocaleFor('DE'), 'de-DE');
    expect(speechLocaleFor('EN'), 'en-US');
    expect(speechLocaleFor('General', text: 'Tres'), 'es-ES');
    expect(speechLocaleFor('General', text: 'Bonjour'), 'fr-FR');
    expect(speechLocaleFor('General', text: 'Danke'), 'de-DE');
    expect(speechLocaleFor('General', text: 'Hello'), 'en-US');
    expect(speechLocaleFor('General', text: 'Sol'), 'en-US');
    expect(detectPhraseLanguage('Tres'), 'ES');
    expect(detectPhraseLanguage('Sol'), isNull);
  });

  test('maps pronunciation speeds for web and native speech', () {
    expect(PronunciationSpeed.slow.webRate, 0.75);
    expect(PronunciationSpeed.normal.webRate, 1.0);
    expect(PronunciationSpeed.fast.webRate, 1.25);
    expect(PronunciationSpeed.normal.nativeRate, 0.5);
  });
}

class _Voice {
  const _Voice(this.name, this.locale, this.local);
  final String name;
  final String locale;
  final bool local;
}

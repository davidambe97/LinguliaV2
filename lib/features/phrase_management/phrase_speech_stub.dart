import 'package:flutter_tts/flutter_tts.dart';

import 'phrase_speech_settings.dart';
import 'phrase_speech_voice.dart';

final _tts = FlutterTts();
int _request = 0;

class _DeviceVoice {
  const _DeviceVoice({
    required this.name,
    required this.locale,
    required this.isLocal,
  });

  final String name;
  final String locale;
  final bool? isLocal;
}

Future<void> speakPhrase(String text, String languageCode) async {
  final phrase = text.trim();
  if (phrase.isEmpty) return;
  final locale = normalizeSpeechLocale(languageCode);
  if (locale.isEmpty) throw StateError('No language voice.');
  final request = ++_request;
  await _tts.stop();
  if (request != _request) return;

  final speed = await loadPronunciationSpeed();
  if (request != _request) return;
  await _tts.setSpeechRate(speed.nativeRate);
  if (request != _request) return;

  final voices = await _deviceVoices();
  if (request != _request) return;
  final match = bestSpeechVoice(
    voices,
    locale,
    localeOf: (voice) => voice.locale,
    isLocal: (voice) => voice.isLocal,
  );
  if (match != null) {
    await _tts.setVoice({'name': match.name, 'locale': match.locale});
    if (request != _request) return;
  } else {
    final available = await _tts.isLanguageAvailable(locale);
    if (request != _request) return;
    if (available != true) throw StateError('No voice for $locale.');
    await _tts.setLanguage(locale);
    if (request != _request) return;
  }

  if (await _tts.speak(phrase) != 1 && request == _request) {
    throw StateError('Speech could not start.');
  }
}

Future<List<_DeviceVoice>> _deviceVoices() async {
  try {
    final raw = await _tts.getVoices;
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map)
          _DeviceVoice(
            name: '${item['name'] ?? ''}',
            locale: '${item['locale'] ?? item['lang'] ?? ''}',
            isLocal: _isLocalVoice(item),
          ),
    ];
  } catch (_) {
    return const [];
  }
}

bool? _isLocalVoice(Map<dynamic, dynamic> voice) {
  final network = voice['network_required'] ?? voice['networkRequired'];
  if (network == true || network == 1 || network == '1' || network == 'true') {
    return false;
  }
  if (network == false ||
      network == 0 ||
      network == '0' ||
      network == 'false') {
    return true;
  }
  final features = '${voice['features'] ?? ''}'.toLowerCase();
  if (features.contains('network')) return false;
  return null;
}

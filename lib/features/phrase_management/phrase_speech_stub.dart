import 'package:flutter_tts/flutter_tts.dart';

final _tts = FlutterTts();
int _request = 0;

Future<void> speakPhrase(String text, String languageCode) async {
  final phrase = text.trim();
  if (phrase.isEmpty) return;
  final request = ++_request;
  await _tts.stop();
  if (request != _request) return;
  final available = await _tts.isLanguageAvailable(languageCode);
  if (request != _request) return;
  if (available != true) throw StateError('No voice for $languageCode.');
  await _tts.setLanguage(languageCode);
  if (request != _request) return;
  if (await _tts.speak(phrase) != 1 && request == _request) {
    throw StateError('Speech could not start.');
  }
}

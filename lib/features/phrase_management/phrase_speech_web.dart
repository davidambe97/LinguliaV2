import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'phrase_speech_settings.dart';
import 'phrase_speech_voice.dart';

html.SpeechSynthesisUtterance? _active;

Future<void> speakPhrase(String text, String languageCode) async {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return;
  final locale = normalizeSpeechLocale(languageCode);
  if (locale.isEmpty) throw StateError('No language voice.');
  final synthesis = html.window.speechSynthesis;
  if (synthesis == null) throw StateError('Browser speech is unavailable.');

  synthesis.cancel();
  final speed = await loadPronunciationSpeed();
  final voices = await _browserVoices(synthesis);
  final match = bestSpeechVoice(
    voices,
    locale,
    localeOf: (voice) => voice.lang ?? '',
    isLocal: (voice) => voice.localService,
  );
  if (voices.isNotEmpty && match == null) {
    throw StateError('No voice for $locale.');
  }

  final utterance = html.SpeechSynthesisUtterance(trimmed);
  utterance.lang = locale;
  utterance.rate = speed.webRate;
  if (match != null) utterance.voice = match;

  final finished = Completer<void>();
  final end = utterance.onEnd.listen((_) {
    if (!finished.isCompleted) finished.complete();
  });
  final error = utterance.onError.listen((_) {
    if (finished.isCompleted) return;
    if (_active == utterance) {
      finished.completeError(StateError('Browser speech could not play.'));
    } else {
      finished.complete();
    }
  });
  _active = utterance;
  try {
    synthesis.speak(utterance);
    await finished.future.timeout(const Duration(seconds: 60));
  } finally {
    if (_active == utterance) _active = null;
    await end.cancel();
    await error.cancel();
  }
}

Future<List<html.SpeechSynthesisVoice>> _browserVoices(
  html.SpeechSynthesis synthesis,
) async {
  var voices = synthesis.getVoices();
  if (voices.isNotEmpty) return voices;
  final ready = Completer<void>();
  late StreamSubscription<html.Event> sub;
  sub = synthesis.on['voiceschanged'].listen((_) {
    if (!ready.isCompleted) ready.complete();
  });
  try {
    await ready.future.timeout(const Duration(milliseconds: 800));
  } on TimeoutException {
    // Some browsers never fire voiceschanged; speak with the language tag.
  } finally {
    await sub.cancel();
  }
  return synthesis.getVoices();
}

import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

html.SpeechSynthesisUtterance? _active;

Future<void> speakPhrase(String text, String languageCode) async {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return;
  final synthesis = html.window.speechSynthesis;
  if (synthesis == null) throw StateError('Browser speech is unavailable.');
  final utterance = html.SpeechSynthesisUtterance(trimmed);
  utterance.lang = languageCode;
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
    synthesis.cancel();
    synthesis.speak(utterance);
    await finished.future.timeout(const Duration(seconds: 60));
  } finally {
    if (_active == utterance) _active = null;
    await end.cancel();
    await error.cancel();
  }
}

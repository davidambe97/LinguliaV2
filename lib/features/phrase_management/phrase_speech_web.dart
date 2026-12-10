// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

void speakPhrase(String text, String languageCode) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return;
  final utterance = html.SpeechSynthesisUtterance(trimmed);
  utterance.lang = languageCode;
  html.window.speechSynthesis?.cancel();
  html.window.speechSynthesis?.speak(utterance);
}

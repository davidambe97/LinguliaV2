final _languageTag = RegExp(r'^[a-z]{2,3}(?:-[a-z0-9]{2,8})*$');
final _scriptTag = RegExp(r'^[a-z]{4}$');
final _regionTag = RegExp(r'^[a-z]{2}$');

/// Keep explicit regional/script tags (e.g. pt-BR and zh-Hant).
String normalizeSpeechLocale(String locale) {
  final normalized = locale.trim().replaceAll('_', '-').toLowerCase();
  if (!_languageTag.hasMatch(normalized)) return '';
  final parts = normalized.split('-');
  for (var i = 1; i < parts.length; i++) {
    final part = parts[i];
    if (_scriptTag.hasMatch(part)) {
      parts[i] = '${part[0].toUpperCase()}${part.substring(1)}';
    } else if (_regionTag.hasMatch(part)) {
      parts[i] = part.toUpperCase();
    }
  }
  return parts.join('-');
}

String? _script(String locale) {
  for (final part in locale.split('-').skip(1)) {
    if (_scriptTag.hasMatch(part.toLowerCase())) return part;
  }
  return null;
}

/// Order the matching device voices, preferring a known local voice and then
/// an exact locale. Never select a different language or a known remote voice.
T? bestSpeechVoice<T>(
  Iterable<T> voices,
  String requestedLocale, {
  required String Function(T) localeOf,
  required bool? Function(T) isLocal,
}) {
  final requested = normalizeSpeechLocale(requestedLocale);
  if (requested.isEmpty) return null;
  final language = requested.split('-').first;
  final script = _script(requested);
  T? best;
  var bestScore = -1;
  for (final voice in voices) {
    final local = isLocal(voice);
    if (local == false) continue;
    final locale = normalizeSpeechLocale(localeOf(voice));
    if (locale.split('-').first != language) continue;
    final voiceScript = _script(locale);
    if (script != null && voiceScript != null && voiceScript != script) {
      continue;
    }
    final score = (local == true ? 3 : 0) +
        (locale == requested
            ? 2
            : script != null && script == voiceScript
                ? 1
                : 0);
    if (score > bestScore) {
      best = voice;
      bestScore = score;
    }
  }
  return best;
}

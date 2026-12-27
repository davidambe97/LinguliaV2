import 'dart:convert';

import 'package:http/http.dart' as http;

import 'phrase_translation_cache.dart';

/// Shared Google Translate path for the Add preview and saved meanings.
/// Uses the official Cloud Translation API v2, not translate.google.com.
Future<String> translatePhrase(
  String text,
  String targetLanguage, {
  String? sourceLanguage,
  http.Client? client,
}) {
  final cache = PhraseTranslationCache.instance;
  final key = cache.keyFor(text, targetLanguage, sourceLanguage);
  return cache.remember(key, () async {
    // The existing Add screen's Google Translate credential.
    const apiKey = 'AIzaSyDPijw5ElVuJfSPjkVNDYdrctZtXRRuy9Q';
    final uri = Uri.https(
      'translation.googleapis.com',
      '/language/translate/v2',
      {'key': apiKey},
    );
    final body = jsonEncode({
      'q': text,
      'target': targetLanguage,
      'format': 'text',
      if (sourceLanguage != null && sourceLanguage.isNotEmpty)
        'source': sourceLanguage,
    });
    final response = await (client?.post ?? http.post)(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: body,
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('Translation unavailable (${response.statusCode}).');
    }
    final data = jsonDecode(response.body);
    final translation =
        (data['data']['translations'][0]['translatedText'] as String).trim();
    if (translation.isEmpty) throw StateError('Empty translation.');
    return translation;
  });
}

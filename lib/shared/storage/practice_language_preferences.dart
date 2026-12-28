import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Dictionary language codes, never a placeholder collection or unknown code.
String? practiceLanguageCode(String? raw) {
  final code = LanguageCollectionStore.normalizeCode(
    (raw ?? '').replaceAll('_', '-'),
  );
  return switch (code) {
    'General' || 'UND' || 'MUL' || 'ZXX' => null,
    _ => code,
  };
}

class PracticeLanguagePreferences {
  const PracticeLanguagePreferences(this.uid);

  final String uid;

  String get _lastKey => 'ai_practice_language.$uid';
  String get _preferredKey => 'preferred_learning_language.$uid';
  String _wordsKey(String language) => 'ai_practice_words.$uid.$language';

  String? last(SharedPreferences prefs) =>
      practiceLanguageCode(prefs.getString(_lastKey));

  String? preferred(SharedPreferences prefs) =>
      practiceLanguageCode(prefs.getString(_preferredKey));

  Set<String> selectedWords(SharedPreferences prefs, String language) =>
      prefs.getStringList(_wordsKey(language))?.toSet() ?? {};

  Future<void> saveWords(
      SharedPreferences prefs, String language, Set<String> words) async {
    var saved = false;
    try {
      saved = await prefs.setStringList(_wordsKey(language), words.toList());
    } finally {
      if (!saved) await prefs.reload();
    }
    if (!saved) throw StateError('Could not save your practice words.');
  }

  Future<void> saveLast(SharedPreferences prefs, String code) =>
      _save(prefs, _lastKey, code);

  Future<void> savePreferred(SharedPreferences prefs, String? code) =>
      _save(prefs, _preferredKey, code);

  Future<void> _save(SharedPreferences prefs, String key, String? code) async {
    var saved = false;
    try {
      saved = code == null
          ? await prefs.remove(key)
          : await prefs.setString(key, code);
    } finally {
      if (!saved) await prefs.reload();
    }
    if (!saved) throw StateError('Could not save your language preference.');
  }
}

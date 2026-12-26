import 'package:shared_preferences/shared_preferences.dart';

/// Existing collection storage: SharedPreferences `languageList`.
///
/// Home already saves language collections this way. New collections are
/// added only when the user creates one; this store never invents lists.
class LanguageCollectionStore {
  static const String prefsKey = 'languageList';
  static const String removedKey = 'removedLanguageCollections';

  static final RegExp _codePattern = RegExp(r'^[A-Z]{2}$');

  static Future<List<String>> readCodes({bool includeRemoved = false}) async {
    final prefs = await SharedPreferences.getInstance();
    return _codes(prefs, includeRemoved: includeRemoved);
  }

  static Future<Set<String>> readRemovedCodes() async =>
      _removed(await SharedPreferences.getInstance());

  static Set<String> _removed(SharedPreferences prefs) =>
      (prefs.getStringList(removedKey) ?? const <String>[]).toSet();

  static List<String> _codes(
    SharedPreferences prefs, {
    bool includeRemoved = false,
  }) {
    final removed = includeRemoved ? const <String>{} : _removed(prefs);
    return {
      'General',
      for (final raw in prefs.getStringList(prefsKey) ?? const <String>[])
        if (_codePattern.hasMatch(raw.trim().toUpperCase()) &&
            !removed.contains(raw.trim().toUpperCase()))
          raw.trim().toUpperCase(),
    }.toList();
  }

  /// Adds a 2-letter language collection to the existing `languageList`.
  ///
  /// Returns an error message, or null when the collection was saved.
  static Future<String?> addLanguageCode(String raw) async {
    final code = raw.trim().toUpperCase();
    if (!_codePattern.hasMatch(code)) {
      return 'Enter a 2-letter language code.';
    }

    final prefs = await SharedPreferences.getInstance();
    final codes = _codes(prefs, includeRemoved: true);
    final removed = _removed(prefs);
    // Recreating a removed collection makes its original list available again.
    if (removed.remove(code)) {
      return _save(prefs, removedKey, removed.toList(),
          'Could not restore that collection.');
    }
    if (codes.contains(code)) {
      return 'That collection already exists.';
    }

    codes.add(code);
    return _save(prefs, prefsKey, codes, 'Could not create that collection.');
  }

  /// Hides the collection from pickers without touching its phrase documents.
  /// Keep the original code so all-phrase views can still read its legacy path.
  static Future<String?> removeLanguageCode(String raw) async {
    final code = raw.trim().toUpperCase();
    if (!_codePattern.hasMatch(code)) {
      return 'That collection cannot be deleted.';
    }
    final prefs = await SharedPreferences.getInstance();
    if (!_codes(prefs, includeRemoved: true).contains(code)) {
      return 'That collection no longer exists.';
    }
    final removed = _removed(prefs)..add(code);
    return _save(prefs, removedKey, removed.toList(),
        'Could not delete that collection.');
  }

  static Future<String?> _save(
    SharedPreferences prefs,
    String key,
    List<String> codes,
    String error,
  ) async {
    var saved = false;
    try {
      saved = await prefs.setStringList(key, codes);
    } finally {
      // Re-read storage on failure: SharedPreferences updates its cache
      // before the platform confirms the write.
      if (!saved) await prefs.reload();
    }
    return saved ? null : error;
  }
}

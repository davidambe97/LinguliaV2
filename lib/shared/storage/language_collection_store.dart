import 'package:shared_preferences/shared_preferences.dart';

/// Existing collection storage: SharedPreferences `languageList`.
///
/// A language filter becomes a persisted collection when a phrase is saved
/// into it. General and removed lists retain their original storage paths.
class LanguageCollectionStore {
  static const String prefsKey = 'languageList';
  static const String removedKey = 'removedLanguageCollections';

  static final RegExp _codePattern = RegExp(r'^[A-Z]{2}$');
  static final RegExp _savedCodePattern =
      RegExp(r'^[A-Z]{2,3}(?:[-_][A-Z0-9]{2,8})*$');

  static String? normalizeCode(String raw) {
    final code = raw.trim().toUpperCase();
    if (code == 'GENERAL') return 'General';
    return _savedCodePattern.hasMatch(code) ? code : null;
  }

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
    final known = prefs.getStringList(prefsKey) ?? const <String>[];
    return {
      'General',
      ...known.map(normalizeCode).whereType<String>().where(
            (code) => !removed.contains(code),
          ),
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
      if (!codes.contains(code)) {
        final error = await _save(prefs, prefsKey, [...codes, code],
            'Could not restore that collection.');
        if (error != null) return error;
      }
      return _save(prefs, removedKey, removed.toList(),
          'Could not restore that collection.');
    }
    if (codes.contains(code)) {
      return 'That collection already exists.';
    }

    codes.add(code);
    return _save(prefs, prefsKey, codes, 'Could not create that collection.');
  }

  /// Ensure a filter-only language's phrase path remains discoverable on
  /// future visits. Do not silently restore a collection the user removed.
  static Future<String?> ensureSaveDestination(String code) async {
    if (code == 'General') return null;
    if (normalizeCode(code) != code) return 'That collection cannot be used.';
    final prefs = await SharedPreferences.getInstance();
    if (_removed(prefs).contains(code)) {
      return 'That collection was deleted. Choose a different collection.';
    }
    final codes = _codes(prefs, includeRemoved: true);
    if (codes.contains(code)) return null;
    return _save(
      prefs,
      prefsKey,
      [...codes, code],
      'Could not save that collection.',
    );
  }

  /// Hides the collection from pickers without touching its phrase documents.
  /// Keep the original code so all-phrase views can still read its legacy path.
  static Future<String?> removeLanguageCode(
    String raw, {
    bool inferredFromGeneral = false,
  }) async {
    final code = normalizeCode(raw);
    if (code == null || code == 'General') {
      return 'That collection cannot be deleted.';
    }
    final prefs = await SharedPreferences.getInstance();
    if (!inferredFromGeneral &&
        !_codes(prefs, includeRemoved: true).contains(code)) {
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

import 'package:shared_preferences/shared_preferences.dart';

/// Existing collection storage: SharedPreferences `languageList`.
///
/// Home already saves language collections this way. New collections are
/// added only when the user creates one; this store never invents lists.
class LanguageCollectionStore {
  static const String prefsKey = 'languageList';

  static final RegExp _codePattern = RegExp(r'^[A-Z]{2}$');

  static Future<List<String>> readCodes() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(prefsKey);
    final codes = (saved == null || saved.isEmpty)
        ? <String>['General']
        : List<String>.from(saved);
    if (!codes.contains('General')) {
      codes.insert(0, 'General');
    }
    return codes;
  }

  /// Adds a 2-letter language collection to the existing `languageList`.
  ///
  /// Returns an error message, or null when the collection was saved.
  static Future<String?> addLanguageCode(String raw) async {
    final code = raw.trim().toUpperCase();
    if (!_codePattern.hasMatch(code)) {
      return 'Enter a 2-letter language code.';
    }

    final codes = await readCodes();
    if (codes.contains(code)) {
      return 'That collection already exists.';
    }

    codes.add(code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(prefsKey, codes);
    return null;
  }
}

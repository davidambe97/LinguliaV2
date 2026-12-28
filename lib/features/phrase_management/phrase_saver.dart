import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/phrase_management/phrase_translation.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

String? signedInVocabularyUserId() {
  try {
    return FirebaseAuth.instance.currentUser?.uid;
  } catch (_) {
    return null;
  }
}

class PhraseSaveException implements Exception {
  const PhraseSaveException(this.message, {this.translationFailed = false});

  final String message;
  final bool translationFailed;
}

typedef TranslateMeaning = Future<String> Function(
  String text,
  String target, {
  String? sourceLanguage,
});

/// Shared save path for the picker and a quick add to an already selected list.
class PhraseSaver {
  PhraseSaver({
    required String uid,
    required VocabularyEngine vocabulary,
    String? Function() currentUserId = signedInVocabularyUserId,
    Future<String> Function(String) getMainLanguage = _getMainLanguage,
    TranslateMeaning translate = translatePhrase,
  })  : _uid = uid,
        _vocabulary = vocabulary,
        _currentUserId = currentUserId,
        _mainLanguage = getMainLanguage,
        _translate = translate;

  final String _uid;
  final VocabularyEngine _vocabulary;
  final String? Function() _currentUserId;
  final Future<String> Function(String) _mainLanguage;
  final TranslateMeaning _translate;

  static Future<String> _getMainLanguage(String uid) =>
      FirestoreUserSettingsRepository().getMainLanguage(uid);

  void _requireSameUser() {
    if (_currentUserId() != _uid) {
      throw const PhraseSaveException('Please sign in to add phrases.');
    }
  }

  /// General is always an option. Other destinations are exactly the active
  /// collections and the language lists shown as Dictionary filters.
  Future<List<String>> collectionChoices(
      {Iterable<String>? filterCodes}) async {
    _requireSameUser();
    final choices = await loadCollectionChoices(
      _vocabulary.repository,
      generalPhraseCodes: filterCodes,
    );
    _requireSameUser();
    return choices;
  }

  /// Returns the canonical storage code, not the detected phrase language.
  Future<String> save({
    required String phrase,
    required String collectionCode,
    String? typedMeaning,
    String? sourceLanguage,
    ({String text, String language})? previewMeaning,
    VocabularySource source = VocabularySource.manual,
  }) async {
    _requireSameUser();
    final code = LanguageCollectionStore.normalizeCode(collectionCode);
    if (code == null) {
      throw const PhraseSaveException('That collection cannot be used.');
    }

    final text = phrase.trim();
    if (text.isEmpty) {
      throw const PhraseSaveException('Enter a phrase to save.');
    }
    var meaning = typedMeaning?.trim() ?? '';
    String? glossLanguage;
    if (meaning.isEmpty) {
      try {
        final target = await _mainLanguage(_uid);
        final sourceCode = sourceLanguage?.trim().toLowerCase();
        meaning = sourceCode == target
            ? text
            : previewMeaning?.language == target &&
                    previewMeaning!.text.trim().isNotEmpty
                ? previewMeaning.text.trim()
                : (await _translate(text, target, sourceLanguage: sourceCode))
                    .trim();
        if (meaning.isEmpty) throw StateError('Empty meaning.');
        glossLanguage = target;
      } catch (_) {
        throw const PhraseSaveException(
          'Could not translate this phrase.',
          translationFailed: true,
        );
      }
    }

    _requireSameUser();
    final error = await LanguageCollectionStore.ensureSaveDestination(code);
    if (error != null) throw PhraseSaveException(error);
    _requireSameUser();
    await _vocabulary.addManual(
      surfaceForm: text,
      languageCode: code,
      phraseLanguageCode: sourceLanguage,
      gloss: meaning,
      glossLanguage: glossLanguage,
      source: source,
    );
    return code;
  }
}

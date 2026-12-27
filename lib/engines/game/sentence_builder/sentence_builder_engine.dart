import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/game_vocabulary.dart';
import 'package:LingoMate/engines/game/sentence_builder/sentence_builder_generator.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_vocabulary.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Loads the saved dictionary and main-language setting. Game generation and
/// play use no translation provider or AI; only an explicit save adds a word.
class SentenceBuilderEngine {
  SentenceBuilderEngine({
    required this.userId,
    required this.vocabulary,
    String? Function() currentUserId = signedInVocabularyUserId,
    Future<String> Function(String) getMainLanguage = _mainLanguage,
    Future<String?> Function(String) ensureDestination =
        LanguageCollectionStore.ensureSaveDestination,
    SentenceBuilderGenerator? generator,
  })  : _currentUserId = currentUserId,
        _getMainLanguage = getMainLanguage,
        _ensureDestination = ensureDestination,
        _generator = generator ?? SentenceBuilderGenerator();

  final String userId;
  final VocabularyEngine vocabulary;
  final String? Function() _currentUserId;
  final Future<String> Function(String) _getMainLanguage;
  final Future<String?> Function(String) _ensureDestination;
  final SentenceBuilderGenerator _generator;

  static Future<String> _mainLanguage(String uid) =>
      FirestoreUserSettingsRepository().getMainLanguage(uid);

  void _requireSameUser() {
    if (userId.isEmpty || _currentUserId() != userId) {
      throw StateError('Sign in to continue Sentence Builder.');
    }
  }

  Future<List<SentenceBuilderRound>> load(GameLaunchConfig config) async {
    _requireSameUser();
    final mainLanguage = (await _getMainLanguage(userId)).trim().toLowerCase();
    _requireSameUser();
    final items = await loadGameVocabulary(vocabulary.repository, config);
    _requireSameUser();

    final collection = config.collectionKey;
    final alsoKnown = <VocabularyItem>[];
    final noSuggestionsFor = <String>{};
    if (collection == 'General') {
      // The board uses General only, but a word in its dedicated language
      // collection is not new to the dictionary.
      final languages =
          items.map((item) => item.languageCode.trim().toLowerCase()).toSet();
      for (final language in languages) {
        if (!SentenceBuilderGenerator.supportsNewWords(
            language, mainLanguage)) {
          continue;
        }
        try {
          alsoKnown.addAll(
            await vocabulary.repository.listForLanguage(language.toUpperCase()),
          );
        } catch (_) {
          noSuggestionsFor.add(language);
        }
        _requireSameUser();
      }
    }

    final useAllLanguages = collection == GameLaunchConfig.allCollectionsKey ||
        collection == 'General';
    return _generator.generate(
      useAllLanguages
          ? items
          : items.where(
              (item) => languageCodesMatch(item.languageCode, collection)),
      mainLanguage: mainLanguage,
      alsoKnown: alsoKnown,
      noSuggestionsFor: noSuggestionsFor,
    );
  }

  Future<void> saveNewWord(
    SentenceBuilderRound round,
    SentenceBuilderTile tile,
  ) async {
    _requireSameUser();
    if (!tile.isNew || !round.choices.contains(tile)) {
      throw ArgumentError('Choose a new word from this round.');
    }

    final code = round.language.toUpperCase();
    final existing =
        await readCollectionVocabulary(vocabulary.repository, code);
    _requireSameUser();
    if (existing.any((item) =>
        languageCodesMatch(item.languageCode, code) &&
        sentenceBuilderWordKey(item.surfaceForm) == tile.key)) {
      return;
    }
    final error = await _ensureDestination(code);
    _requireSameUser();
    if (error != null) throw StateError(error);
    await vocabulary.addManual(
      surfaceForm: tile.text,
      languageCode: code,
      gloss: tile.meaning,
      glossLanguage: round.mainLanguage,
    );
  }
}

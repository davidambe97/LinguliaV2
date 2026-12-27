import 'package:LingoMate/features/home/collection_vocabulary.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

import 'game_config.dart';

/// Games only use saved vocabulary and meanings. Loading a pool never
/// triggers translation or an AI request.
Future<List<VocabularyItem>> loadGameVocabulary(
  VocabularyRepository repository,
  GameLaunchConfig config,
) async {
  if (config.collectionKey != GameLaunchConfig.allCollectionsKey) {
    return readCollectionVocabulary(repository, config.collectionKey);
  }
  final collections = await repository.listCollections();
  final codes = {
    'General',
    ...collections.map((c) => c.languageCode ?? c.name)
  };
  final results = <VocabularyItem>[];
  var readable = false;
  for (final code in codes) {
    try {
      results.addAll(await repository.listForLanguage(code));
      readable = true;
    } catch (_) {
      // Other readable collections remain playable.
    }
  }
  if (!readable) throw StateError('Could not load vocabulary collections.');
  return results;
}

String? savedGameMeaning(VocabularyItem item, String mainLanguage) {
  final meaning = item.meaningIn(mainLanguage)?.trim();
  if (meaning == null ||
      meaning.isEmpty ||
      (item.languageCode.toLowerCase() == mainLanguage.toLowerCase() &&
          meaning.toLowerCase() == item.surfaceForm.trim().toLowerCase())) {
    return null;
  }
  return meaning;
}

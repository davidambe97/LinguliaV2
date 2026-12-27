import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Read the current catalogue each time so an empty collection is available as
/// soon as it is created. Live dictionary screens can reuse their snapshots.
Future<List<String>> loadCollectionChoices(
  VocabularyRepository vocabulary, {
  Iterable<String>? generalPhraseCodes,
}) async {
  final collections = await LanguageCollectionStore.readCodes();
  final removed = await LanguageCollectionStore.readRemovedCodes();
  final phrases = generalPhraseCodes ??
      (await vocabulary.listForLanguage('General'))
          .map((item) => item.languageCode);
  return collectionChoiceCodes(
    collectionCodes: collections,
    generalPhraseCodes: phrases,
    removedCodes: removed,
  );
}

List<String> collectionChoiceCodes({
  required Iterable<String> collectionCodes,
  required Iterable<String> generalPhraseCodes,
  required Set<String> removedCodes,
}) =>
    [
      'General',
      ...dictionaryFilterCodes(
        collectionCodes: collectionCodes,
        phraseCodes: generalPhraseCodes,
        removedCodes: removedCodes,
      ),
    ];

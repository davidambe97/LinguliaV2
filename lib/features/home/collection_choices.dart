import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Shared choices for saving and reviewing. Read the current catalogue each
/// time so an empty collection is available as soon as it is created.
Future<List<String>> loadCollectionChoices(
  VocabularyRepository vocabulary, {
  Iterable<String>? filterCodes,
}) async {
  final codes = await LanguageCollectionStore.readCodes();
  final removed = await LanguageCollectionStore.readRemovedCodes();
  final visible = filterCodes ??
      (await vocabulary.listForLanguage('General'))
          .map((item) => item.languageCode);
  return [
    'General',
    ...dictionaryFilterCodes(
      collectionCodes: codes,
      phraseCodes: visible,
      removedCodes: removed,
    ),
  ];
}

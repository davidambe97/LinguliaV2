import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// The legacy storage bucket, also used to address the original document.
String storedCollectionCode(VocabularyItem item) {
  const suffix = 'phrases';
  final path = item.legacyCollection ?? '';
  if (!path.endsWith(suffix) || path.length == suffix.length) return 'General';
  return path.substring(0, path.length - suffix.length);
}

/// Explicit membership wins. Only General phrases also appear in their
/// language's list, preserving the existing filters for uncategorized words.
bool matchesDictionaryCollection(VocabularyItem item, String filter) {
  final collection = storedCollectionCode(item);
  return languageCodesMatch(collection, filter) ||
      (isCollectionOnlyLanguage(collection) &&
          languageCodesMatch(item.languageCode, filter));
}

/// Keep the phrase language honest while explaining an intentional mismatch.
String dictionaryCardLabel(VocabularyItem item) {
  final collection = storedCollectionCode(item);
  final language = languageDisplayName(item.languageCode);
  if (isCollectionOnlyLanguage(collection) ||
      languageCodesMatch(collection, item.languageCode)) {
    return language;
  }
  return '${languageDisplayName(collection)} collection · $language text';
}

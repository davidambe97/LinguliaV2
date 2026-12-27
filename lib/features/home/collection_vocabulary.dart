import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

/// Read a selected list like Dictionary: explicit members plus phrases in
/// General inferred to belong to that language. Do not copy or move records.
Future<List<VocabularyItem>> readCollectionVocabulary(
  VocabularyRepository vocabulary,
  String code, {
  List<VocabularyItem>? generalItems,
}) async {
  final stored = code == 'General' && generalItems != null
      ? generalItems
      : await vocabulary.listForLanguage(code);
  if (code == 'General') return stored;

  try {
    final general = generalItems ?? await vocabulary.listForLanguage('General');
    return [
      ...stored,
      ...general.where((item) => languageCodesMatch(item.languageCode, code)),
    ];
  } catch (_) {
    // A failed legacy lookup should not make a readable explicit list unusable.
    if (stored.isNotEmpty) return stored;
    rethrow;
  }
}

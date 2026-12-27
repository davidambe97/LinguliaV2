import 'package:LingoMate/features/home/dictionary_membership.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

const dictionaryTranslateAllScope = '__all__';

/// Phrases in All collections, General, or one Dictionary collection/language.
List<VocabularyItem> dictionaryItemsForTranslateScope(
  Iterable<VocabularyItem> items,
  String scope,
) {
  if (scope == dictionaryTranslateAllScope) {
    return items.toList();
  }
  if (isCollectionOnlyLanguage(scope) || languageCodesMatch(scope, 'General')) {
    return items
        .where((item) => isCollectionOnlyLanguage(storedCollectionCode(item)))
        .toList();
  }
  return items
      .where((item) => matchesDictionaryCollection(item, scope))
      .toList();
}

class DictionaryTranslateProgress {
  const DictionaryTranslateProgress({
    required this.done,
    required this.total,
    required this.phrase,
  });

  final int done;
  final int total;
  final String phrase;
}

class DictionaryTranslateResult {
  const DictionaryTranslateResult({
    required this.translated,
    required this.skipped,
    required this.failed,
    required this.failedItems,
  });

  final int translated;
  final int skipped;
  final int failed;
  final List<VocabularyItem> failedItems;
}

typedef FillMissingMeaning = Future<bool> Function(
  VocabularyItem item,
  String target,
);

/// Translate only missing meanings. Existing and manual values stay as saved.
Future<DictionaryTranslateResult> runDictionaryBulkTranslate({
  required List<VocabularyItem> items,
  required String targetLanguage,
  required FillMissingMeaning fillMissing,
  void Function(DictionaryTranslateProgress progress)? onProgress,
}) async {
  var translated = 0;
  var skipped = 0;
  final failedItems = <VocabularyItem>[];
  final target = targetLanguage.trim().toLowerCase();

  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    onProgress?.call(
      DictionaryTranslateProgress(
        done: i,
        total: items.length,
        phrase: item.surfaceForm,
      ),
    );
    try {
      if (item.meaningIn(target) != null) {
        skipped += 1;
        continue;
      }
      final wrote = await fillMissing(item, target);
      if (wrote) {
        translated += 1;
      } else {
        skipped += 1;
      }
    } catch (_) {
      failedItems.add(item);
    }
  }

  onProgress?.call(
    DictionaryTranslateProgress(
      done: items.length,
      total: items.length,
      phrase: '',
    ),
  );

  return DictionaryTranslateResult(
    translated: translated,
    skipped: skipped,
    failed: failedItems.length,
    failedItems: failedItems,
  );
}

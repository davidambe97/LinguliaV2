import 'package:LingoMate/engines/retention/mastery_ladder.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// One collection's mastered-word count from real vocabulary + mastery data.
class CollectionProgress {
  const CollectionProgress({
    required this.code,
    required this.name,
    required this.wordCount,
    required this.masteredCount,
  });

  final String code;
  final String name;
  final int wordCount;
  final int masteredCount;

  bool get isEmpty => wordCount == 0;
}

/// A word counts as mastered only when a real mastery record is at Mastered.
int masteredWordCount({
  required Iterable<VocabularyItem> items,
  required Map<String, Mastery> masteryById,
}) {
  var count = 0;
  for (final item in items) {
    final mastery = masteryById[item.id];
    if (mastery != null && mastery.level >= MasteryLadder.maxLevel) {
      count++;
    }
  }
  return count;
}

CollectionProgress collectionProgressFor({
  required String code,
  required String name,
  required List<VocabularyItem> items,
  required Map<String, Mastery> masteryById,
}) {
  return CollectionProgress(
    code: code,
    name: name,
    wordCount: items.length,
    masteredCount: masteredWordCount(
      items: items,
      masteryById: masteryById,
    ),
  );
}

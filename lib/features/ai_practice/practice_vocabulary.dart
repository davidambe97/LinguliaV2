import 'dart:math';

import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';
import 'package:unorm_dart/unorm_dart.dart' as unicode;

const allPracticeWords = '__all__';
const minPracticeWords = 1;
const maxPracticeWords = 8;

final _accentedLetter = RegExp(
  r'([\p{Script=Latin}\p{Script=Greek}\p{Script=Cyrillic}])\p{M}+',
  unicode: true,
);

String practiceSearchText(String value) => unicode
    .nfd(value.toLowerCase())
    .replaceAllMapped(_accentedLetter, (match) => match[1]!)
    .trim();

bool isPracticeWord(VocabularyItem item) =>
    item.id.trim().isNotEmpty && item.surfaceForm.trim().isNotEmpty;

/// One read per existing dictionary path. Reuse General for its inferred
/// language memberships and keep removed collections discoverable in All.
Future<Map<String, List<VocabularyItem>>> loadPracticeCollections(
  VocabularyRepository repository,
) async {
  final general = await repository.listForLanguage('General');
  final codes = await loadCollectionChoices(
    repository,
    generalPhraseCodes: general.map((item) => item.languageCode),
  );
  final storedCodes =
      await LanguageCollectionStore.readCodes(includeRemoved: true);
  final paths = {...codes, ...storedCodes}..remove('General');
  final byCode = Map.fromEntries(
    await Future.wait(paths.map((code) async {
      try {
        return MapEntry(code, await repository.listForLanguage(code));
      } catch (_) {
        // Keep readable words available without displaying a false zero count.
        return MapEntry<String, List<VocabularyItem>?>(code, null);
      }
    })),
  );

  List<VocabularyItem> eligible(Iterable<VocabularyItem> items) {
    final seen = <String>{};
    return items.where((i) => isPracticeWord(i) && seen.add(i.id)).toList()
      ..sort((a, b) =>
          a.surfaceForm.toLowerCase().compareTo(b.surfaceForm.toLowerCase()));
  }

  return {
    allPracticeWords: eligible([
      ...general,
      for (final items in byCode.values)
        if (items != null) ...items,
    ]),
    'General': eligible(general),
    for (final code in codes.where((code) => code != 'General'))
      if (byCode[code] case final stored?)
        code: eligible([
          ...stored,
          ...general
              .where((item) => languageCodesMatch(item.languageCode, code)),
        ]),
  };
}

Set<String> practiceMistakes(Iterable<LearningEvent> recentEvents) {
  final seen = <String>{};
  return {
    // The existing watchRecentEvents API returns newest first.
    for (final event in recentEvents)
      if (event.type == LearningEventType.vocabularyReviewed &&
          event.vocabularyId != null &&
          seen.add(event.vocabularyId!) &&
          (event.payload['correct'] == false ||
              (event.payload['correct'] == null &&
                  event.payload['quality'] is num &&
                  (event.payload['quality'] as num) < 3)))
        event.vocabularyId!,
  };
}

Set<String> fillPracticeWords(
  List<VocabularyItem> items, {
  Iterable<String> retain = const [],
  Set<String> incorrect = const {},
  List<Mastery> mastery = const [],
  required DateTime now,
  bool prioritise = true,
  Random? random,
}) {
  final due = {
    for (final row in mastery)
      if (row.nextReviewAt case final date? when !date.isAfter(now))
        row.vocabularyId,
  };
  final recentCutoff = now.subtract(const Duration(days: 14));
  int priority(VocabularyItem item) {
    if (!prioritise) return 3;
    if (incorrect.contains(item.id)) return 0;
    if (due.contains(item.id)) return 1;
    if (item.createdAt?.isAfter(recentCutoff) == true) return 2;
    return 3;
  }

  final buckets = List.generate(4, (_) => <String>[]);
  final eligible = <String>{};
  for (final item in items) {
    if (isPracticeWord(item) && eligible.add(item.id)) {
      buckets[priority(item)].add(item.id);
    }
  }
  for (final bucket in buckets) {
    bucket.shuffle(random);
  }
  return {
    ...{
      ...retain.where(eligible.contains),
      ...buckets.expand((bucket) => bucket),
    }.take(maxPracticeWords),
  };
}

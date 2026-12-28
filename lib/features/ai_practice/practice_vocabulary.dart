import 'dart:math';

import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/iso_language_names.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';
import 'package:LingoMate/shared/storage/practice_language_preferences.dart';
import 'package:unorm_dart/unorm_dart.dart' as unicode;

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

String? practiceWordLanguage(VocabularyItem item) =>
    practiceLanguageCode(item.recordedLanguageCode ?? item.languageCode);

String? collectionPracticeLanguage(String? collection) {
  final code = practiceLanguageCode(collection);
  final base = code?.split('-').first;
  return isoLanguageNames.containsKey(base) ||
          kLanguageDisplayNames.containsKey(base)
      ? code
      : null;
}

bool matchesPracticeLanguage(
  VocabularyItem item, {
  required String collection,
  required String language,
}) {
  // A named collection supplies the language for unassigned phrases.
  // In a mixed collection, use the display language as a hint for legacy
  // entries, and let the user's choice supply the language if still unknown.
  final code = practiceWordLanguage(item) ??
      (collectionPracticeLanguage(collection) == null
          ? practiceLanguageCode(item.languageCode)
          : null);
  return code == null || code == language;
}

Map<String, int> mixedPracticeLanguageOptions(List<VocabularyItem> items,
    {String? preferred}) {
  final byLanguage = <String, int>{};
  var unknown = 0;
  for (final item in items) {
    final code =
        practiceWordLanguage(item) ?? practiceLanguageCode(item.languageCode);
    if (code == null) {
      unknown++;
    } else {
      byLanguage.update(code, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  final codes = {
    if (preferred != null) preferred,
    ...byLanguage.keys,
    ...kLanguageDisplayNames.keys,
    ...isoLanguageNames.keys,
  };
  int rank(String code) {
    if (code == preferred) return 0;
    if (byLanguage.containsKey(code)) return 1;
    if (kLanguageDisplayNames.containsKey(code)) return 2;
    return 3;
  }

  final ordered =
      codes.where((code) => practiceLanguageCode(code) != null).toList()
        ..sort((a, b) {
          final byRank = rank(a).compareTo(rank(b));
          return byRank != 0
              ? byRank
              : languageDisplayName(a).compareTo(languageDisplayName(b));
        });
  return {
    for (final code in ordered)
      if (unknown + (byLanguage[code] ?? 0) case final count when count > 0)
        code: count,
  };
}

/// Reuse General for its inferred Dictionary memberships. Only offer active,
/// nonempty collections; membership does not depend on stored phrase language.
Future<
    ({
      Map<String, List<VocabularyItem>> collections,
      List<String> unavailable,
    })> loadPracticeCollections(
  VocabularyRepository repository,
) async {
  final general = await repository.listForLanguage('General');
  final codes = await loadCollectionChoices(
    repository,
    generalPhraseCodes: general.map((item) => item.languageCode),
  );
  final storedCodes = await LanguageCollectionStore.readCodes();
  final paths = storedCodes.where((code) => code != 'General');
  final byCode = Map.fromEntries(
    await Future.wait(paths.map((code) async {
      try {
        return MapEntry(code, await repository.listForLanguage(code));
      } catch (_) {
        // Keep readable words available without treating a failed read as empty.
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

  final collections = Map<String, List<VocabularyItem>>.fromEntries({
    'General': eligible(general),
    for (final code in codes.where((code) => code != 'General'))
      code: eligible([
        ...?byCode[code],
        ...general.where((item) => languageCodesMatch(item.languageCode, code)),
      ]),
  }.entries.where((entry) => entry.value.isNotEmpty));
  return (
    collections: collections,
    unavailable: [
      for (final code in codes)
        if (byCode.containsKey(code) && byCode[code] == null) code,
    ],
  );
}

/// Recover a collection for older exercises that didn't save one. Require all
/// saved word IDs, not just the answered question. General entries can also
/// appear in their named Dictionary list; prefer that more specific match.
String? inferPracticeCollection(
  PracticeExercise exercise,
  Map<String, List<VocabularyItem>> collections,
) {
  final ids = {
    if (exercise.vocabulary.isNotEmpty)
      for (final word in exercise.vocabulary) word.id
    else
      for (final question in exercise.questions)
        if (question.source == 'saved') question.vocabularyId,
  };
  if (ids.isEmpty || ids.contains('')) return null;

  final matches = [
    for (final entry in collections.entries)
      if (entry.value.map((item) => item.id).toSet().containsAll(ids))
        entry.key,
  ];
  final named = matches.where((code) => code != 'General').toList();
  if (named.length == 1) return named.single;
  return matches.length == 1 ? matches.single : null;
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

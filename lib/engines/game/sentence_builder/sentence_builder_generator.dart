import 'dart:math';

import 'package:LingoMate/engines/game/game_vocabulary.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

class SentenceBuilderTile {
  const SentenceBuilderTile(this.text, this.meaning, {this.isNew = false});

  final String text;
  final String meaning;
  final bool isNew;

  String get key => sentenceBuilderKey(text);
}

class SentenceBuilderBlank {
  const SentenceBuilderBlank(this.start, this.end, this.answer);

  final int start;
  final int end;
  final SentenceBuilderTile answer;
}

class SentenceBuilderRound {
  SentenceBuilderRound._({
    required this.sentence,
    required this.meaning,
    required this.language,
    required this.mainLanguage,
    required List<SentenceBuilderBlank> blanks,
    required List<SentenceBuilderTile> choices,
  })  : blanks = List.unmodifiable(blanks),
        choices = List.unmodifiable(choices);

  final String sentence;
  final String meaning;
  final String language;
  final String mainLanguage;
  final List<SentenceBuilderBlank> blanks;
  final List<SentenceBuilderTile> choices;

  String originalText(SentenceBuilderBlank blank) =>
      sentence.substring(blank.start, blank.end);
}

String sentenceBuilderKey(String text) => text
    .trim()
    .toLowerCase()
    .replaceAll('’', "'")
    .replaceAll(RegExp(r'\s+'), ' ');

final _word = RegExp(
  r"\p{L}[\p{L}\p{M}]*(?:[’'-][\p{L}\p{M}]+)*",
  unicode: true,
);
final _languageCode = RegExp(r'^[a-z]{2,3}(?:[-_][a-z0-9]{2,8})*$');

String sentenceBuilderWordKey(String text) {
  final words = _word.allMatches(text).toList();
  return words.length == 1
      ? sentenceBuilderKey(words.single.group(0)!)
      : sentenceBuilderKey(text);
}

/// Makes cloze exercises from exact spans of user-saved sentences. It does not
/// combine unrelated fragments, infer grammar or translate missing meanings.
class SentenceBuilderGenerator {
  SentenceBuilderGenerator({Random? random}) : _random = random ?? Random();

  final Random _random;

  static bool supportsNewWords(String language, String target) =>
      language != target &&
      _curatedWords.first.containsKey(language) &&
      _curatedWords.first.containsKey(target);

  List<SentenceBuilderRound> generate(
    Iterable<VocabularyItem> vocabulary, {
    required String mainLanguage,
    Iterable<VocabularyItem> alsoKnown = const [],
    Set<String> noSuggestionsFor = const {},
  }) {
    final target = mainLanguage.trim().toLowerCase();
    if (target.isEmpty) return const [];
    final byLanguage = <String, Map<String, SentenceBuilderTile>>{};
    final known = <String, Set<String>>{};
    for (final item in [...vocabulary, ...alsoKnown]) {
      final language = item.languageCode.trim().toLowerCase();
      known
          .putIfAbsent(language, () => {})
          .add(sentenceBuilderWordKey(item.surfaceForm));
    }

    for (final item in vocabulary) {
      final language = item.languageCode.trim().toLowerCase();
      final text = item.surfaceForm.trim();
      // An explicitly saved target-language meaning is more precise than an
      // unlabelled primary gloss on an older dictionary entry.
      final localized = item.translatedMeanings[target]?.trim();
      final meaning = localized != null && localized.isNotEmpty
          ? localized
          : savedGameMeaning(item, target);
      if (!_languageCode.hasMatch(language) ||
          text.isEmpty ||
          text.length > 220 ||
          meaning == null ||
          (language == target &&
              sentenceBuilderKey(meaning) == sentenceBuilderKey(text))) {
        continue;
      }
      final tile = SentenceBuilderTile(text, meaning);
      byLanguage
          .putIfAbsent(language, () => {})
          .putIfAbsent(tile.key, () => tile);
    }

    final rounds = <SentenceBuilderRound>[];
    for (final entry in byLanguage.entries) {
      final language = entry.key;
      final entries = entry.value.values.toList()..shuffle(_random);
      final lexicon = <String, SentenceBuilderTile>{};
      for (final tile in entries) {
        final words = _word.allMatches(tile.text).toList();
        if (words.isEmpty || words.length > 4 || tile.text.length > 48) {
          continue;
        }
        // A saved entry may end with punctuation; punctuation from the full
        // sentence still stays visible outside the blank.
        final text = tile.text.substring(words.first.start, words.last.end);
        final key = sentenceBuilderKey(text);
        lexicon.putIfAbsent(key, () => SentenceBuilderTile(text, tile.meaning));
      }
      for (final sentence in entries) {
        final words = _word.allMatches(sentence.text).toList();
        if (words.length < 2 || words.length > 20) continue;

        final used = <int>{};
        final blanks = <SentenceBuilderBlank>[];
        final sentenceSpans = <String>{};
        // Match whole word spans, preferring a saved phrase over its individual
        // words. Keep some original context visible in every round.
        for (var length = min(words.length, 4); length > 0; length--) {
          for (var i = 0; i + length <= words.length; i++) {
            final start = words[i].start;
            final end = words[i + length - 1].end;
            final key = sentenceBuilderKey(sentence.text.substring(start, end));
            sentenceSpans.add(key);
            final answer = lexicon[key];
            if (answer == null ||
                blanks.length == 3 ||
                used.length + length >= words.length ||
                List.generate(length, (offset) => i + offset)
                    .any(used.contains)) {
              continue;
            }
            used.addAll(List.generate(length, (offset) => i + offset));
            blanks.add(SentenceBuilderBlank(start, end, answer));
          }
        }
        if (blanks.isEmpty) continue;
        blanks.sort((a, b) => a.start.compareTo(b.start));

        final choices = <String, SentenceBuilderTile>{
          for (final blank in blanks) blank.answer.key: blank.answer,
        };
        for (final tile in lexicon.values
            .where((tile) => !sentenceSpans.contains(tile.key))
            .take(2)) {
          choices[tile.key] = tile;
        }

        if (supportsNewWords(language, target) &&
            !noSuggestionsFor.contains(language)) {
          final suggestions = [
            for (final row in _curatedWords)
              if (row[language] case final String text)
                if (row[target] case final String meaning)
                  SentenceBuilderTile(text, meaning, isNew: true),
          ]..shuffle(_random);
          for (final tile in suggestions
              .where((tile) =>
                  !known[language]!.contains(tile.key) &&
                  !sentenceSpans.contains(tile.key) &&
                  !choices.containsKey(tile.key))
              .take(2)) {
            choices[tile.key] = tile;
          }
        }
        if (choices.length < 2) continue;

        rounds.add(SentenceBuilderRound._(
          sentence: sentence.text,
          meaning: sentence.meaning,
          language: language,
          mainLanguage: target,
          blanks: blanks,
          choices: choices.values.toList()..shuffle(_random),
        ));
      }
    }
    return rounds..shuffle(_random);
  }
}

// Each row is a common noun with an explicitly authored equivalent in each
// language. Unsupported language pairs use only the player's saved tiles.
const _curatedWords = [
  {
    'en': 'mountain',
    'es': 'montaña',
    'fr': 'montagne',
    'de': 'Berg',
    'it': 'montagna',
    'pt': 'montanha'
  },
  {
    'en': 'spoon',
    'es': 'cuchara',
    'fr': 'cuillère',
    'de': 'Löffel',
    'it': 'cucchiaio',
    'pt': 'colher'
  },
  {
    'en': 'cloud',
    'es': 'nube',
    'fr': 'nuage',
    'de': 'Wolke',
    'it': 'nuvola',
    'pt': 'nuvem'
  },
  {
    'en': 'island',
    'es': 'isla',
    'fr': 'île',
    'de': 'Insel',
    'it': 'isola',
    'pt': 'ilha'
  },
  {
    'en': 'forest',
    'es': 'bosque',
    'fr': 'forêt',
    'de': 'Wald',
    'it': 'foresta',
    'pt': 'floresta'
  },
  {
    'en': 'bridge',
    'es': 'puente',
    'fr': 'pont',
    'de': 'Brücke',
    'it': 'ponte',
    'pt': 'ponte'
  },
];

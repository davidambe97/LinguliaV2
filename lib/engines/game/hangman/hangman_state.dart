import 'dart:math';

import 'package:characters/characters.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

enum HangmanStatus { playing, won, lost }

/// Serializable Hangman round (letter autosave payload).
class HangmanSessionState {
  const HangmanSessionState({
    required this.sessionId,
    required this.vocabularyId,
    required this.secretWord,
    required this.languageCode,
    this.userId,
    this.hint,
    this.contextBlurb,
    this.guessedLetters = const [],
    this.extraLetters = const [],
    this.maxWrong = 6,
    this.hintRevealed = false,
    this.letterRevealUsed = false,
    this.contextRevealed = false,
    this.difficulty = GameDifficulty.beginner,
    this.collectionKey = GameLaunchConfig.allCollectionsKey,
    this.startedAt,
    this.completed = false,
    this.masteryRecorded = false,
  });

  final String sessionId;

  /// Auth uid that owns this round (cross-account restore rejected).
  final String? userId;
  final String vocabularyId;

  /// Uppercase answer with the original word breaks and punctuation.
  final String secretWord;
  final String languageCode;

  /// Always-on saved translation into the learner's main language.
  final String? hint;

  /// Extra word context shown when the Word context power is used.
  final String? contextBlurb;
  final List<String> guessedLetters;
  final List<String> extraLetters;
  final int maxWrong;

  /// Legacy flag: older sessions gated the gloss behind a reveal button.
  /// New rounds always show [hint]; powers set [letterRevealUsed] /
  /// [contextRevealed] instead.
  final bool hintRevealed;

  /// One-shot power: a letter was revealed for free.
  final bool letterRevealUsed;

  /// One-shot power: language / list / gloss-direction context was shown.
  final bool contextRevealed;
  final GameDifficulty difficulty;
  final String collectionKey;
  final DateTime? startedAt;
  final bool completed;
  final bool masteryRecorded;

  HangmanDifficultyDefaults get defaults =>
      HangmanDifficultyDefaults.forDifficulty(difficulty);

  /// True when optional powers (or a legacy hint reveal) assisted the round.
  bool get powerAssisted => letterRevealUsed || contextRevealed || hintRevealed;

  static final _letter = RegExp(r'\p{L}', unicode: true);
  static bool isLetter(String value) => _letter.hasMatch(value);

  Set<String> get secretLetters =>
      secretWord.characters.where(isLetter).toSet();

  bool get advancedPowerUsed =>
      difficulty == GameDifficulty.advanced && powerAssisted;

  bool get canRevealLetter =>
      status == HangmanStatus.playing &&
      !letterRevealUsed &&
      !advancedPowerUsed;

  bool get canRevealContext =>
      status == HangmanStatus.playing && !contextRevealed && !advancedPowerUsed;

  List<String> get wrongLetters => guessedLetters
      .where((l) => !secretLetters.contains(l))
      .toList(growable: false);

  int get wrongCount => wrongLetters.length;

  int get remainingLives => (maxWrong - wrongCount).clamp(0, maxWrong).toInt();

  bool get isWon =>
      secretLetters.isNotEmpty && secretLetters.every(guessedLetters.contains);

  bool get isLost => wrongCount >= maxWrong;

  HangmanStatus get status {
    if (isWon) return HangmanStatus.won;
    if (isLost) return HangmanStatus.lost;
    return HangmanStatus.playing;
  }

  /// Letters still hidden on the board (candidates for Reveal 1 letter).
  List<String> get unrevealedLetters {
    final pending = secretLetters
        .where((l) => !guessedLetters.contains(l))
        .toList()
      ..sort();
    return pending;
  }

  /// Display slots for the secret (underscore or revealed letter).
  List<String> get displaySlots {
    return secretWord.characters.map((ch) {
      return !isLetter(ch) || guessedLetters.contains(ch) ? ch : '_';
    }).toList(growable: false);
  }

  /// Keep older previews readable; new games require a saved translation.
  static String meaningHintFor(
    VocabularyItem item, {
    required String secret,
  }) {
    final gloss = item.gloss?.trim();
    if (gloss != null && gloss.isNotEmpty) return gloss;
    final lemma = item.lemma?.trim();
    if (lemma != null && lemma.isNotEmpty) {
      return 'Related form: $lemma';
    }
    final lang = languageDisplayName(item.languageCode);
    final n = secret.isEmpty ? item.surfaceForm.trim().length : secret.length;
    return '$lang word · $n letters (no gloss saved)';
  }

  /// Context lines for the Word context power (language / list / gloss).
  static String contextBlurbFor(
    VocabularyItem item,
    GameLaunchConfig config,
  ) {
    final lines = <String>[];
    final lang =
        item.languageCode.trim().isEmpty ? 'General' : item.languageCode.trim();
    lines.add('Language: $lang');

    final listLabel = () {
      final legacy = item.legacyCollection?.trim();
      if (legacy != null && legacy.isNotEmpty) return legacy;
      if (item.collectionIds.isNotEmpty) {
        return item.collectionIds.join(', ');
      }
      if (config.collectionKey == GameLaunchConfig.allCollectionsKey) {
        return 'All collections';
      }
      return config.collectionKey;
    }();
    lines.add('List: $listLabel');

    if (config.difficulty == GameDifficulty.advanced) {
      lines.add(
          'Words: ${item.surfaceForm.trim().split(RegExp(r'\s+')).length}');
    }
    return lines.join('\n');
  }

  HangmanSessionState copyWith({
    String? sessionId,
    String? userId,
    String? vocabularyId,
    String? secretWord,
    String? languageCode,
    String? hint,
    String? contextBlurb,
    List<String>? guessedLetters,
    int? maxWrong,
    bool? hintRevealed,
    bool? letterRevealUsed,
    bool? contextRevealed,
    GameDifficulty? difficulty,
    String? collectionKey,
    DateTime? startedAt,
    bool? completed,
    bool? masteryRecorded,
    bool clearHint = false,
    bool clearContextBlurb = false,
  }) {
    return HangmanSessionState(
      sessionId: sessionId ?? this.sessionId,
      userId: userId ?? this.userId,
      vocabularyId: vocabularyId ?? this.vocabularyId,
      secretWord: secretWord ?? this.secretWord,
      languageCode: languageCode ?? this.languageCode,
      hint: clearHint ? null : (hint ?? this.hint),
      contextBlurb:
          clearContextBlurb ? null : (contextBlurb ?? this.contextBlurb),
      guessedLetters: guessedLetters ?? this.guessedLetters,
      extraLetters: extraLetters,
      maxWrong: maxWrong ?? this.maxWrong,
      hintRevealed: hintRevealed ?? this.hintRevealed,
      letterRevealUsed: letterRevealUsed ?? this.letterRevealUsed,
      contextRevealed: contextRevealed ?? this.contextRevealed,
      difficulty: difficulty ?? this.difficulty,
      collectionKey: collectionKey ?? this.collectionKey,
      startedAt: startedAt ?? this.startedAt,
      completed: completed ?? this.completed,
      masteryRecorded: masteryRecorded ?? this.masteryRecorded,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        if (userId != null) 'userId': userId,
        'vocabularyId': vocabularyId,
        'secretWord': secretWord,
        'languageCode': languageCode,
        if (hint != null) 'hint': hint,
        if (contextBlurb != null) 'contextBlurb': contextBlurb,
        'guessedLetters': guessedLetters,
        'extraLetters': extraLetters,
        'maxWrong': maxWrong,
        'hintRevealed': hintRevealed,
        'letterRevealUsed': letterRevealUsed,
        'contextRevealed': contextRevealed,
        'difficulty': difficulty.storageKey,
        'collectionKey': collectionKey,
        if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
        'completed': completed,
        'masteryRecorded': masteryRecorded,
      };

  factory HangmanSessionState.fromJson(Map<String, dynamic> json) {
    return HangmanSessionState(
      sessionId: json['sessionId'] as String? ?? '',
      userId: json['userId'] as String?,
      vocabularyId: json['vocabularyId'] as String? ?? '',
      secretWord: json['secretWord'] as String? ?? '',
      languageCode: json['languageCode'] as String? ?? 'General',
      hint: json['hint'] as String?,
      contextBlurb: json['contextBlurb'] as String?,
      guessedLetters: (json['guessedLetters'] as List<dynamic>?)
              ?.map((e) => e.toString().toUpperCase())
              .toList() ??
          const [],
      extraLetters: (json['extraLetters'] as List<dynamic>?)
              ?.whereType<String>()
              .toList() ??
          const [],
      maxWrong: (json['maxWrong'] as num?)?.toInt() ?? 6,
      hintRevealed: json['hintRevealed'] as bool? ?? false,
      letterRevealUsed: json['letterRevealUsed'] as bool? ?? false,
      contextRevealed: json['contextRevealed'] as bool? ?? false,
      difficulty: GameDifficultyX.fromStorage(json['difficulty'] as String?),
      collectionKey: json['collectionKey'] as String? ??
          GameLaunchConfig.allCollectionsKey,
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
      completed: json['completed'] as bool? ?? false,
      masteryRecorded: json['masteryRecorded'] as bool? ?? false,
    );
  }

  static String normalizeSecret(String surface) =>
      surface.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase();

  /// Extra keyboard letters beyond A–Z present in [secretWord].
  List<String> get extraKeyboardLetters {
    final extras = <String>{...extraLetters};
    for (final ch in secretLetters) {
      if (!RegExp(r'^[A-Z]$').hasMatch(ch)) {
        extras.add(ch);
      }
    }
    final list = extras.toList()..sort();
    return list;
  }

  /// Pure letter guess (no I/O). Used by UI + engine so clicks always work.
  HangmanSessionState applyGuess(String letter) {
    if (status != HangmanStatus.playing) return this;
    final normalized = letter.trim().toUpperCase();
    if (normalized.characters.length != 1 || !isLetter(normalized)) {
      return this;
    }
    if (guessedLetters.contains(normalized)) return this;
    final next = copyWith(
      guessedLetters: [...guessedLetters, normalized],
    );
    if (next.status != HangmanStatus.playing) {
      return next.copyWith(completed: true);
    }
    return next;
  }

  /// Pure one-shot letter reveal power.
  HangmanSessionState applyRevealLetter(Random random) {
    if (!canRevealLetter) return this;
    final pending = unrevealedLetters;
    if (pending.isEmpty) return this;
    final pick = pending[random.nextInt(pending.length)];
    final next = copyWith(
      letterRevealUsed: true,
      guessedLetters: [...guessedLetters, pick],
    );
    if (next.status != HangmanStatus.playing) {
      return next.copyWith(completed: true);
    }
    return next;
  }

  /// Pure one-shot word-context power.
  HangmanSessionState applyRevealContext() {
    if (!canRevealContext) return this;
    if (contextBlurb == null || contextBlurb!.trim().isEmpty) {
      return copyWith(
        contextRevealed: true,
        contextBlurb: 'Language: $languageCode\nList: $collectionKey',
      );
    }
    return copyWith(contextRevealed: true);
  }
}

import 'package:LingoMate/engines/game/game_config.dart';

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
    this.guessedLetters = const [],
    this.maxWrong = 6,
    this.hintRevealed = false,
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

  /// Normalized uppercase letters A–Z only (spaces / punctuation stripped).
  final String secretWord;
  final String languageCode;
  final String? hint;
  final List<String> guessedLetters;
  final int maxWrong;
  final bool hintRevealed;
  final GameDifficulty difficulty;
  final String collectionKey;
  final DateTime? startedAt;
  final bool completed;
  final bool masteryRecorded;

  HangmanDifficultyDefaults get defaults =>
      HangmanDifficultyDefaults.forDifficulty(difficulty);

  Set<String> get secretLetters => secretWord.split('').toSet();

  List<String> get wrongLetters => guessedLetters
      .where((l) => !secretLetters.contains(l))
      .toList(growable: false);

  int get wrongCount => wrongLetters.length;

  int get remainingLives => (maxWrong - wrongCount).clamp(0, maxWrong).toInt();

  bool get isWon =>
      secretLetters.isNotEmpty &&
      secretLetters.every(guessedLetters.contains);

  bool get isLost => wrongCount >= maxWrong;

  HangmanStatus get status {
    if (isWon) return HangmanStatus.won;
    if (isLost) return HangmanStatus.lost;
    return HangmanStatus.playing;
  }

  /// Display slots for the secret (underscore or revealed letter).
  List<String> get displaySlots {
    return secretWord.split('').map((ch) {
      return guessedLetters.contains(ch) ? ch : '_';
    }).toList(growable: false);
  }

  HangmanSessionState copyWith({
    String? sessionId,
    String? userId,
    String? vocabularyId,
    String? secretWord,
    String? languageCode,
    String? hint,
    List<String>? guessedLetters,
    int? maxWrong,
    bool? hintRevealed,
    GameDifficulty? difficulty,
    String? collectionKey,
    DateTime? startedAt,
    bool? completed,
    bool? masteryRecorded,
    bool clearHint = false,
  }) {
    return HangmanSessionState(
      sessionId: sessionId ?? this.sessionId,
      userId: userId ?? this.userId,
      vocabularyId: vocabularyId ?? this.vocabularyId,
      secretWord: secretWord ?? this.secretWord,
      languageCode: languageCode ?? this.languageCode,
      hint: clearHint ? null : (hint ?? this.hint),
      guessedLetters: guessedLetters ?? this.guessedLetters,
      maxWrong: maxWrong ?? this.maxWrong,
      hintRevealed: hintRevealed ?? this.hintRevealed,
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
        'guessedLetters': guessedLetters,
        'maxWrong': maxWrong,
        'hintRevealed': hintRevealed,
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
      guessedLetters: (json['guessedLetters'] as List<dynamic>?)
              ?.map((e) => e.toString().toUpperCase())
              .toList() ??
          const [],
      maxWrong: (json['maxWrong'] as num?)?.toInt() ?? 6,
      hintRevealed: json['hintRevealed'] as bool? ?? false,
      difficulty: GameDifficultyX.fromStorage(json['difficulty'] as String?),
      collectionKey:
          json['collectionKey'] as String? ?? GameLaunchConfig.allCollectionsKey,
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
      completed: json['completed'] as bool? ?? false,
      masteryRecorded: json['masteryRecorded'] as bool? ?? false,
    );
  }

  /// Normalize vocabulary surface into hangman letters.
  ///
  /// Keeps Unicode letters (accents / non-Latin scripts). Drops digits,
  /// punctuation, and whitespace so phrases like "la casa!" → "LACASA"
  /// and "café" → "CAFÉ".
  static String normalizeSecret(String surface) {
    final upper = surface.toUpperCase();
    final letter = RegExp(r'\p{L}', unicode: true);
    final buf = StringBuffer();
    for (final rune in upper.runes) {
      final ch = String.fromCharCode(rune);
      if (letter.hasMatch(ch)) {
        buf.write(ch);
      }
    }
    return buf.toString();
  }

  /// Extra keyboard letters beyond A–Z present in [secretWord].
  List<String> get extraKeyboardLetters {
    final extras = <String>{};
    for (final ch in secretLetters) {
      if (!RegExp(r'^[A-Z]$').hasMatch(ch)) {
        extras.add(ch);
      }
    }
    final list = extras.toList()..sort();
    return list;
  }
}

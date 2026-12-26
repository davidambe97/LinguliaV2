import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared difficulty bands for Games Hub (architecture Beginner / Medium / Advanced).
enum GameDifficulty {
  beginner,
  medium,
  advanced,
}

extension GameDifficultyX on GameDifficulty {
  String get storageKey {
    switch (this) {
      case GameDifficulty.beginner:
        return 'beginner';
      case GameDifficulty.medium:
        return 'medium';
      case GameDifficulty.advanced:
        return 'advanced';
    }
  }

  String get label {
    switch (this) {
      case GameDifficulty.beginner:
        return 'Beginner';
      case GameDifficulty.medium:
        return 'Medium';
      case GameDifficulty.advanced:
        return 'Advanced';
    }
  }

  static GameDifficulty fromStorage(String? value) {
    switch (value) {
      case 'medium':
        return GameDifficulty.medium;
      case 'advanced':
        return GameDifficulty.advanced;
      default:
        return GameDifficulty.beginner;
    }
  }
}

/// Architecture defaults for Hangman difficulty bands.
class HangmanDifficultyDefaults {
  const HangmanDifficultyDefaults({
    required this.maxWrong,
    required this.minLetters,
    required this.maxLetters,
    required this.hintAvailable,
    required this.verifiedWeight,
    required this.hintAssistedWeight,
  });

  final int maxWrong;
  final int minLetters;
  final int maxLetters;

  /// Whether a gloss hint can be revealed during the round.
  final bool hintAvailable;

  /// Mastery quality (0–5) when the word is solved without a hint.
  final int verifiedWeight;

  /// Lower mastery quality when the word is solved after revealing a hint.
  final int hintAssistedWeight;

  static const HangmanDifficultyDefaults beginner = HangmanDifficultyDefaults(
    maxWrong: 8,
    minLetters: 3,
    maxLetters: 6,
    hintAvailable: true,
    verifiedWeight: 4,
    hintAssistedWeight: 2,
  );

  static const HangmanDifficultyDefaults medium = HangmanDifficultyDefaults(
    maxWrong: 6,
    minLetters: 4,
    maxLetters: 10,
    hintAvailable: true,
    verifiedWeight: 4,
    hintAssistedWeight: 2,
  );

  static const HangmanDifficultyDefaults advanced = HangmanDifficultyDefaults(
    maxWrong: 4,
    minLetters: 6,
    maxLetters: 32,
    hintAvailable: false,
    verifiedWeight: 5,
    hintAssistedWeight: 2,
  );

  static HangmanDifficultyDefaults forDifficulty(GameDifficulty difficulty) {
    switch (difficulty) {
      case GameDifficulty.beginner:
        return beginner;
      case GameDifficulty.medium:
        return medium;
      case GameDifficulty.advanced:
        return advanced;
    }
  }
}

/// Architecture defaults for Word Sudoku grids.
class WordSudokuDifficultyDefaults {
  const WordSudokuDifficultyDefaults({
    required this.size,
    required this.boxRows,
    required this.boxCols,
    required this.clueRatio,
  });

  final int size;
  final int boxRows;
  final int boxCols;

  /// Fraction of cells kept as given clues (higher = easier).
  final double clueRatio;

  static const WordSudokuDifficultyDefaults beginner =
      WordSudokuDifficultyDefaults(
    size: 4,
    boxRows: 2,
    boxCols: 2,
    clueRatio: 0.55,
  );

  static const WordSudokuDifficultyDefaults medium =
      WordSudokuDifficultyDefaults(
    size: 6,
    boxRows: 2,
    boxCols: 3,
    clueRatio: 0.45,
  );

  static const WordSudokuDifficultyDefaults advanced =
      WordSudokuDifficultyDefaults(
    size: 9,
    boxRows: 3,
    boxCols: 3,
    clueRatio: 0.38,
  );

  static WordSudokuDifficultyDefaults forDifficulty(GameDifficulty difficulty) {
    switch (difficulty) {
      case GameDifficulty.beginner:
        return beginner;
      case GameDifficulty.medium:
        return medium;
      case GameDifficulty.advanced:
        return advanced;
    }
  }
}

/// Shared Games Hub launch config (language / collection + difficulty).
class GameLaunchConfig {
  const GameLaunchConfig({
    this.collectionKey = allCollectionsKey,
    this.difficulty = GameDifficulty.beginner,
  });

  static const allCollectionsKey = 'all';

  final String collectionKey;
  final GameDifficulty difficulty;

  GameLaunchConfig copyWith({
    String? collectionKey,
    GameDifficulty? difficulty,
  }) {
    return GameLaunchConfig(
      collectionKey: collectionKey ?? this.collectionKey,
      difficulty: difficulty ?? this.difficulty,
    );
  }

  Map<String, dynamic> toJson() => {
        'collectionKey': collectionKey,
        'difficulty': difficulty.storageKey,
      };

  factory GameLaunchConfig.fromJson(Map<String, dynamic> json) {
    return GameLaunchConfig(
      collectionKey: json['collectionKey'] as String? ?? allCollectionsKey,
      difficulty: GameDifficultyX.fromStorage(json['difficulty'] as String?),
    );
  }
}

/// Persists last-used Games Hub selectors per game (scoped per auth user).
class GameLaunchConfigStore {
  GameLaunchConfigStore({
    SharedPreferences? prefs,
    FirebaseAuth? auth,
  })  : _prefs = prefs,
        _auth = auth;

  SharedPreferences? _prefs;
  final FirebaseAuth? _auth;

  static const _prefix = 'lingulia_game_launch_';

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  String? get _uid {
    try {
      return (_auth ?? FirebaseAuth.instance).currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  String _key(String gameId) {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return '$_prefix$gameId';
    return '$_prefix${uid}_$gameId';
  }

  Future<GameLaunchConfig> load(String gameId) async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_key(gameId));
    if (raw == null || raw.isEmpty) {
      return GameLaunchConfig(
        difficulty: gameId == GameIds.wordSudoku
            ? GameDifficulty.medium
            : GameDifficulty.beginner,
      );
    }
    try {
      return GameLaunchConfig.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return const GameLaunchConfig();
    }
  }

  Future<void> save(String gameId, GameLaunchConfig config) async {
    final prefs = await _ensurePrefs();
    final ok =
        await prefs.setString(_key(gameId), jsonEncode(config.toJson()));
    if (!ok) {
      throw StateError('Failed to save game launch config for $gameId');
    }
  }
}

/// Canonical game ids used by session store keys + learning events.
class GameIds {
  const GameIds._();

  static const hangman = 'hangman';
  static const wordSudoku = 'word_sudoku';
  static const weeklyPuzzle = 'weekly_puzzle';
}

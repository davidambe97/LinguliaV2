import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_generator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HangmanDifficultyDefaults', () {
    test('architecture beginner/medium/advanced bands', () {
      expect(HangmanDifficultyDefaults.beginner.maxWrong, 8);
      expect(HangmanDifficultyDefaults.beginner.minLetters, 3);
      expect(HangmanDifficultyDefaults.beginner.maxLetters, 6);
      expect(HangmanDifficultyDefaults.beginner.hintAvailable, isTrue);
      expect(
        HangmanDifficultyDefaults.beginner.hintAssistedWeight <
            HangmanDifficultyDefaults.beginner.verifiedWeight,
        isTrue,
      );

      expect(HangmanDifficultyDefaults.medium.maxWrong, 6);
      expect(HangmanDifficultyDefaults.advanced.maxWrong, 4);
      expect(HangmanDifficultyDefaults.advanced.hintAvailable, isFalse);
    });
  });

  group('HangmanSessionState', () {
    test('normalizes secret and tracks letter wins', () {
      final state = HangmanSessionState(
        sessionId: 't1',
        vocabularyId: 'v1',
        secretWord: HangmanSessionState.normalizeSecret('la casa!'),
        languageCode: 'ES',
        maxWrong: 6,
      );
      expect(state.secretWord, 'LACASA');
      expect(state.displaySlots, ['_', '_', '_', '_', '_', '_']);

      final mid = state.copyWith(guessedLetters: const ['A', 'L']);
      expect(mid.displaySlots, ['L', 'A', '_', 'A', '_', 'A']);
      expect(mid.wrongCount, 0);
      expect(mid.isWon, isFalse);

      final won = mid.copyWith(guessedLetters: const ['A', 'L', 'C', 'S']);
      expect(won.isWon, isTrue);
    });

    test('keeps accented letters in secrets', () {
      expect(HangmanSessionState.normalizeSecret('café'), 'CAFÉ');
      expect(HangmanSessionState.normalizeSecret('niño'), 'NIÑO');
      final state = HangmanSessionState(
        sessionId: 't-accent',
        vocabularyId: 'v',
        secretWord: HangmanSessionState.normalizeSecret('café'),
        languageCode: 'ES',
        maxWrong: 6,
      );
      expect(state.extraKeyboardLetters, contains('É'));
      expect(state.remainingLives, 6);
    });

    test('wrong guesses deplete lives', () {
      final state = HangmanSessionState(
        sessionId: 't2',
        vocabularyId: 'v2',
        secretWord: 'HI',
        languageCode: 'EN',
        maxWrong: 2,
        guessedLetters: const ['X', 'Y'],
      );
      expect(state.isLost, isTrue);
      expect(state.remainingLives, 0);
    });

    test('round-trips JSON for autosave', () {
      final original = HangmanSessionState(
        sessionId: 's',
        vocabularyId: 'v',
        secretWord: 'CAT',
        languageCode: 'EN',
        hint: 'animal',
        guessedLetters: const ['C'],
        hintRevealed: true,
        difficulty: GameDifficulty.medium,
        startedAt: DateTime(2026, 12, 9),
      );
      final restored = HangmanSessionState.fromJson(original.toJson());
      expect(restored.secretWord, 'CAT');
      expect(restored.guessedLetters, ['C']);
      expect(restored.hintRevealed, isTrue);
      expect(restored.difficulty, GameDifficulty.medium);
    });
  });

  group('WordSudokuGenerator', () {
    test('4x4 puzzle has unique solution', () {
      final generator = WordSudokuGenerator(random: Random(42));
      const symbols = ['casa', 'perro', 'gato', 'sol'];
      final puzzle = generator.generate(
        symbols: symbols,
        size: 4,
        boxRows: 2,
        boxCols: 2,
        clueRatio: 0.55,
      );
      expect(puzzle, isNotNull);
      final count = generator.countSolutions(
        board: puzzle!.board.map((r) => List<String>.from(r)).toList(),
        symbols: symbols,
        size: 4,
        boxRows: 2,
        boxCols: 2,
        limit: 2,
      );
      expect(count, 1);

      // Solution matches filled cells.
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 4; c++) {
          if (puzzle.board[r][c].isNotEmpty) {
            expect(puzzle.board[r][c], puzzle.solution[r][c]);
          }
        }
      }
    });

    test('6x6 puzzle generates uniquely', () {
      final generator = WordSudokuGenerator(random: Random(7));
      const symbols = ['a', 'b', 'c', 'd', 'e', 'f'];
      final puzzle = generator.generate(
        symbols: symbols,
        size: 6,
        boxRows: 2,
        boxCols: 3,
        clueRatio: 0.5,
      );
      expect(puzzle, isNotNull);
      expect(
        generator.countSolutions(
          board: puzzle!.board.map((r) => List<String>.from(r)).toList(),
          symbols: symbols,
          size: 6,
          boxRows: 2,
          boxCols: 3,
          limit: 2,
        ),
        1,
      );
    });
  });

  group('WordSudokuDifficultyDefaults', () {
    test('maps difficulty to grid sizes', () {
      expect(WordSudokuDifficultyDefaults.beginner.size, 4);
      expect(WordSudokuDifficultyDefaults.medium.size, 6);
      expect(WordSudokuDifficultyDefaults.advanced.size, 9);
    });
  });

  group('GameLaunchConfigStore', () {
    test('persists per-game selectors', () async {
      SharedPreferences.setMockInitialValues({});
      final store = GameLaunchConfigStore();
      await store.save(
        GameIds.hangman,
        const GameLaunchConfig(
          collectionKey: 'ES',
          difficulty: GameDifficulty.advanced,
        ),
      );
      final loaded = await store.load(GameIds.hangman);
      expect(loaded.collectionKey, 'ES');
      expect(loaded.difficulty, GameDifficulty.advanced);
    });
  });
}

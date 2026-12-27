import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_generator.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_state.dart';
import 'package:LingoMate/features/games_hub/hangman/hangman_screen.dart';
import 'package:LingoMate/features/games_hub/sudoku/word_sudoku_screen.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Sudoku translation toggle leaves the board and tiles intact',
      (tester) async {
    final puzzle = WordSudokuGenerator(random: Random(5)).generate(
      symbols: ['Perro', 'Gato', 'Agua', 'Vino'],
      size: 4,
      boxRows: 2,
      boxCols: 2,
      clueRatio: 0.6,
    )!;
    await tester.pumpWidget(MaterialApp(
      home: WordSudokuScreen(
        initialState: WordSudokuSessionState(
          sessionId: 'toggle',
          size: 4,
          symbols: ['Perro', 'Gato', 'Agua', 'Vino'],
          vocabularyIds: ['perro', 'gato', 'agua', 'vino'],
          meanings: const {
            'Perro': 'Dog',
            'Gato': 'Cat',
            'Agua': 'Water',
            'Vino': 'Wine',
          },
          board: puzzle.board,
          solution: puzzle.solution,
          givenMask: puzzle.givenMask,
          boxRows: 2,
          boxCols: 2,
          difficulty: GameDifficulty.beginner,
        ),
      ),
    ));
    await tester.ensureVisible(find.text('Show translations'));
    expect(find.text('Dog'), findsOneWidget);
    await tester.tap(find.text('Show translations'));
    await tester.pumpAndSettle();
    expect(find.text('Dog'), findsNothing);
    expect(find.byKey(const ValueKey('sudoku_word_Perro')), findsOneWidget);
    await tester.tap(find.text('Show translations'));
    await tester.pumpAndSettle();
    expect(find.text('Dog'), findsOneWidget);
  });

  group('HangmanDifficultyDefaults', () {
    test('architecture beginner/medium/advanced bands', () {
      expect(HangmanDifficultyDefaults.beginner.maxWrong, 8);
      expect(HangmanDifficultyDefaults.beginner.minLetters, 2);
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
      expect(state.secretWord, 'LA CASA!');
      expect(state.displaySlots, ['_', '_', ' ', '_', '_', '_', '_', '!']);

      final mid = state.copyWith(guessedLetters: const ['A', 'L']);
      expect(mid.displaySlots, ['L', 'A', ' ', '_', 'A', '_', 'A', '!']);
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

    test('prefers saved gloss for start-of-game meaning', () {
      const item = VocabularyItem(
        id: 'perro',
        surfaceForm: 'perro',
        gloss: 'dog',
        languageCode: 'General',
      );
      expect(
        HangmanSessionState.meaningHintFor(item, secret: 'PERRO'),
        'dog',
      );
    });

    test('falls back when gloss is missing', () {
      const item = VocabularyItem(
        id: 'x',
        surfaceForm: 'gato',
        languageCode: 'ES',
      );
      expect(
        HangmanSessionState.meaningHintFor(item, secret: 'GATO'),
        'Spanish word · 4 letters (no gloss saved)',
      );

      const withLemma = VocabularyItem(
        id: 'y',
        surfaceForm: 'casas',
        lemma: 'casa',
        languageCode: 'ES',
      );
      expect(
        HangmanSessionState.meaningHintFor(withLemma, secret: 'CASAS'),
        'Related form: casa',
      );
    });

    test('builds word-context blurb from vocabulary fields', () {
      const item = VocabularyItem(
        id: 'perro',
        surfaceForm: 'perro',
        gloss: 'dog',
        languageCode: 'General',
        legacyCollection: 'phrases',
      );
      final blurb = HangmanSessionState.contextBlurbFor(
        item,
        const GameLaunchConfig(collectionKey: 'General'),
      );
      expect(blurb, contains('Language: General'));
      expect(blurb, contains('List: phrases'));
      expect(blurb, isNot(contains('perro')));
    });

    test('reveal-letter candidates exclude already guessed letters', () {
      final state = HangmanSessionState(
        sessionId: 'reveal',
        vocabularyId: 'v',
        secretWord: 'PERRO',
        languageCode: 'General',
        hint: 'dog',
        guessedLetters: const ['P', 'E'],
      );
      expect(state.unrevealedLetters, ['O', 'R']);
      expect(state.powerAssisted, isFalse);

      final afterPower = state.copyWith(
        letterRevealUsed: true,
        guessedLetters: const ['P', 'E', 'R'],
      );
      expect(afterPower.powerAssisted, isTrue);
      expect(afterPower.displaySlots, ['P', 'E', 'R', 'R', '_']);
      expect(afterPower.unrevealedLetters, ['O']);
    });

    test('context power marks round as assisted', () {
      final state = HangmanSessionState(
        sessionId: 'ctx',
        vocabularyId: 'v',
        secretWord: 'PERRO',
        languageCode: 'General',
        hint: 'dog',
        contextBlurb: 'Language: General\nList: phrases',
        contextRevealed: true,
      );
      expect(state.powerAssisted, isTrue);
    });

    test('applyGuess / applyRevealLetter / applyRevealContext are pure', () {
      final start = HangmanSessionState(
        sessionId: 'pure',
        vocabularyId: 'v',
        secretWord: 'PERRO',
        languageCode: 'General',
        hint: 'dog',
        contextBlurb: 'Language: General\nList: phrases',
        maxWrong: 8,
      );
      final wrong = start.applyGuess('X');
      expect(wrong.wrongCount, 1);
      expect(wrong.remainingLives, 7);

      final hit = wrong.applyGuess('P');
      expect(hit.displaySlots.first, 'P');

      final powered = hit.applyRevealLetter(Random(1));
      expect(powered.letterRevealUsed, isTrue);
      expect(powered.guessedLetters.length,
          greaterThan(hit.guessedLetters.length));

      final ctx = powered.applyRevealContext();
      expect(ctx.contextRevealed, isTrue);
      expect(ctx.powerAssisted, isTrue);
    });

    test('round-trips JSON for autosave including powers', () {
      final original = HangmanSessionState(
        sessionId: 's',
        vocabularyId: 'v',
        secretWord: 'CAT',
        languageCode: 'EN',
        hint: 'animal',
        contextBlurb: 'Language: EN\nList: all',
        guessedLetters: const ['C'],
        hintRevealed: true,
        letterRevealUsed: true,
        contextRevealed: true,
        difficulty: GameDifficulty.medium,
        startedAt: DateTime(2026, 12, 9),
      );
      final restored = HangmanSessionState.fromJson(original.toJson());
      expect(restored.secretWord, 'CAT');
      expect(restored.guessedLetters, ['C']);
      expect(restored.hintRevealed, isTrue);
      expect(restored.letterRevealUsed, isTrue);
      expect(restored.contextRevealed, isTrue);
      expect(restored.contextBlurb, original.contextBlurb);
      expect(restored.difficulty, GameDifficulty.medium);
      expect(restored.powerAssisted, isTrue);
    });

    test('advanced phrases keep their spaces and allow only one power', () {
      const state = HangmanSessionState(
        sessionId: 'advanced',
        vocabularyId: 'v',
        secretWord: 'BUENOS DÍAS',
        languageCode: 'ES',
        hint: 'Good morning',
        difficulty: GameDifficulty.advanced,
      );
      final withContext = state.applyRevealContext();
      expect(withContext.canRevealLetter, isFalse);
      expect(withContext.applyRevealLetter(Random(1)), same(withContext));
      final withLetter = state.applyRevealLetter(Random(1));
      expect(withLetter.canRevealContext, isFalse);
      expect(withLetter.extraKeyboardLetters, contains('Í'));
      expect(withLetter.displaySlots, contains(' '));
    });
  });

  group('HangmanScreen meaning + powers UI', () {
    testWidgets('shows meaning before any guess and exposes powers',
        (tester) async {
      final state = HangmanSessionState(
        sessionId: 'ui',
        vocabularyId: 'perro',
        secretWord: 'PERRO',
        languageCode: 'General',
        hint: 'dog',
        contextBlurb:
            'Language: General\nList: phrases\nGloss direction: English ≈ “dog”',
        maxWrong: 8,
        difficulty: GameDifficulty.beginner,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LinguliaThemes.cosmicDark,
          home: HangmanScreen(initialState: state, onExit: () {}),
        ),
      );

      expect(find.byKey(const Key('hangman_meaning_hint')), findsOneWidget);
      expect(find.text('dog'), findsOneWidget);
      expect(find.text('Meaning'), findsOneWidget);
      expect(
          find.byKey(const Key('hangman_power_reveal_letter')), findsOneWidget);
      expect(
          find.byKey(const Key('hangman_power_word_context')), findsOneWidget);
      expect(find.text('Reveal 1 letter'), findsOneWidget);
      expect(find.text('Word context'), findsOneWidget);
      // Blanks visible; secret not leaked.
      expect(find.text('P'), findsWidgets); // keyboard
      expect(find.textContaining('PERRO'), findsNothing);
    });

    testWidgets('shows fallback meaning when gloss missing', (tester) async {
      final state = HangmanSessionState(
        sessionId: 'ui2',
        vocabularyId: 'x',
        secretWord: 'GATO',
        languageCode: 'ES',
        hint: HangmanSessionState.meaningHintFor(
          const VocabularyItem(
            id: 'x',
            surfaceForm: 'gato',
            languageCode: 'ES',
          ),
          secret: 'GATO',
        ),
        maxWrong: 6,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LinguliaThemes.auroraLight,
          home: HangmanScreen(initialState: state),
        ),
      );

      expect(
        find.text('Spanish word · 4 letters (no gloss saved)'),
        findsOneWidget,
      );
    });

    testWidgets('letter keys and powers update board without an engine',
        (tester) async {
      var exited = false;
      final state = HangmanSessionState(
        sessionId: 'play',
        vocabularyId: 'perro',
        secretWord: 'PERRO',
        languageCode: 'General',
        hint: 'dog',
        contextBlurb: 'Language: General\nList: phrases',
        maxWrong: 8,
        difficulty: GameDifficulty.beginner,
      );

      await tester.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: LinguliaThemes.cosmicDark,
          home: HangmanScreen(
            initialState: state,
            random: Random(42),
            onExit: () => exited = true,
          ),
        ),
      );

      expect(find.text('Lives: 8 / 8'), findsOneWidget);

      await tester.tap(find.byKey(const Key('hangman_key_P')));
      await tester.pumpAndSettle();
      expect(find.text('P'), findsWidgets);

      await tester.tap(find.byKey(const Key('hangman_key_X')));
      await tester.pumpAndSettle();
      expect(find.text('Lives: 7 / 8'), findsOneWidget);

      await tester.tap(find.byKey(const Key('hangman_power_word_context')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hangman_context_blurb')), findsOneWidget);
      expect(find.text('Context used'), findsOneWidget);

      await tester.tap(find.byKey(const Key('hangman_power_reveal_letter')));
      await tester.pumpAndSettle();
      expect(find.text('Letter used'), findsOneWidget);

      await tester.tap(find.byKey(const Key('hangman_back')));
      await tester.pumpAndSettle();
      expect(exited, isTrue);
    });

    testWidgets('wrong letters can lose the round locally', (tester) async {
      final state = HangmanSessionState(
        sessionId: 'lose',
        vocabularyId: 'hi',
        secretWord: 'HI',
        languageCode: 'EN',
        hint: 'greeting',
        maxWrong: 2,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LinguliaThemes.cosmicDark,
          home: HangmanScreen(initialState: state, onExit: () {}),
        ),
      );

      await tester.tap(find.byKey(const Key('hangman_key_X')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hangman_key_Y')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('hangman_lost')), findsOneWidget);
      expect(find.textContaining('Answer: HI'), findsOneWidget);
      expect(find.byKey(const Key('hangman_back_hub')), findsOneWidget);
    });
  });

  group('WordSudokuGenerator', () {
    test('rejects duplicate symbols and invalid fixed clues', () {
      final generator = WordSudokuGenerator();
      expect(
          generator.generate(
            symbols: ['Muchos', 'muchos', 'Casa', 'Agua'],
            size: 4,
            boxRows: 2,
            boxCols: 2,
            clueRatio: 0.5,
          ),
          isNull);
      expect(
          generator.countSolutions(
            board: List.generate(
                4,
                (r) =>
                    List.generate(4, (c) => r == 3 && c < 2 ? 'muchos' : '')),
            symbols: ['muchos', 'perro', 'casa', 'agua'],
            size: 4,
            boxRows: 2,
            boxCols: 2,
          ),
          0);
    });

    for (final difficulty in GameDifficulty.values) {
      test('${difficulty.label} produces valid unique grids across seeds', () {
        final spec = WordSudokuDifficultyDefaults.forDifficulty(difficulty);
        final size = spec.size;
        const words = [
          'casa',
          'perro',
          'gato',
          'sol',
          'agua',
          'vino',
          'mesa',
          'tren',
          'muchos'
        ];
        final symbols = words.take(size).toList();
        for (var seed = 0; seed < 30; seed++) {
          final generator = WordSudokuGenerator(random: Random(seed));
          final puzzle = generator.generate(
            symbols: symbols,
            size: size,
            boxRows: spec.boxRows,
            boxCols: spec.boxCols,
            clueRatio: spec.clueRatio,
          )!;
          expect(puzzle.board.expand((r) => r), contains(''));
          for (var i = 0; i < size; i++) {
            expect(puzzle.solution[i], unorderedEquals(symbols));
            expect(
                puzzle.solution.map((row) => row[i]), unorderedEquals(symbols));
          }
          for (var r = 0; r < size; r += spec.boxRows) {
            for (var c = 0; c < size; c += spec.boxCols) {
              expect([
                for (var rr = r; rr < r + spec.boxRows; rr++)
                  ...puzzle.solution[rr].skip(c).take(spec.boxCols),
              ], unorderedEquals(symbols));
            }
          }
          expect(
              generator.countSolutions(
                board: puzzle.board,
                symbols: symbols,
                size: size,
                boxRows: spec.boxRows,
                boxCols: spec.boxCols,
              ),
              1);
        }
      });
    }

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

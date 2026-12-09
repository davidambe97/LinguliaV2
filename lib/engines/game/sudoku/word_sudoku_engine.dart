import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/game/game_engine.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_generator.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_state.dart';
import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/session/session_store.dart';

/// Word Sudoku Game Engine — unique-solution grids + session restore.
class WordSudokuEngine implements GameEngine<WordSudokuSessionState> {
  WordSudokuEngine({
    ProgressEngine? progressEngine,
    VocabularyEngine? vocabularyEngine,
    SessionStore? sessionStore,
    GameLaunchConfigStore? configStore,
    WordSudokuGenerator? generator,
    FirebaseAuth? auth,
    Random? random,
  })  : _progress = progressEngine ?? DefaultProgressEngine(),
        _vocabulary = vocabularyEngine ?? DefaultVocabularyEngine(),
        _sessions = sessionStore ?? SharedPreferencesSessionStore(),
        _configStore = configStore ?? GameLaunchConfigStore(),
        _generator = generator ?? WordSudokuGenerator(random: random),
        _auth = auth ?? FirebaseAuth.instance,
        _random = random ?? Random();

  final ProgressEngine _progress;
  final VocabularyEngine _vocabulary;
  final SessionStore _sessions;
  final GameLaunchConfigStore _configStore;
  final WordSudokuGenerator _generator;
  final FirebaseAuth _auth;
  final Random _random;

  @override
  String get gameId => GameIds.wordSudoku;

  String get _sessionKind => SessionKinds.forGame(gameId);

  bool get _signedIn => _auth.currentUser != null;

  @override
  Future<WordSudokuSessionState> createSession({
    required String userId,
    GameLaunchConfig? config,
  }) async {
    final cfg = config ?? await _configStore.load(gameId);
    await _configStore.save(gameId, cfg);

    var defaults = WordSudokuDifficultyDefaults.forDifficulty(cfg.difficulty);
    final pool = await _loadVocabulary(cfg);
    final usable = _uniqueShortWords(pool);

    // Fall back from 9×9 → 6×6 → 4×4 when vocabulary is too thin.
    if (usable.length < defaults.size) {
      if (usable.length >= WordSudokuDifficultyDefaults.medium.size) {
        defaults = WordSudokuDifficultyDefaults.medium;
      } else if (usable.length >= WordSudokuDifficultyDefaults.beginner.size) {
        defaults = WordSudokuDifficultyDefaults.beginner;
      } else {
        throw StateError(
          'Need at least ${WordSudokuDifficultyDefaults.beginner.size} '
          'distinct short words for Word Sudoku. Add more phrases on Learn.',
        );
      }
    }

    final picked = List<VocabularyItem>.from(usable)..shuffle(_random);
    final selected = picked.take(defaults.size).toList();
    final symbols = selected.map(_symbolFor).toList();

    final puzzle = _generator.generate(
      symbols: symbols,
      size: defaults.size,
      boxRows: defaults.boxRows,
      boxCols: defaults.boxCols,
      clueRatio: defaults.clueRatio,
    );
    if (puzzle == null) {
      throw StateError('Could not generate a unique Word Sudoku puzzle.');
    }

    final state = WordSudokuSessionState(
      sessionId: 'sudoku_${DateTime.now().millisecondsSinceEpoch}',
      size: defaults.size,
      boxRows: defaults.boxRows,
      boxCols: defaults.boxCols,
      symbols: puzzle.symbols,
      vocabularyIds: selected.map((e) => e.id).toList(),
      board: puzzle.board,
      solution: puzzle.solution,
      givenMask: puzzle.givenMask,
      difficulty: cfg.difficulty,
      collectionKey: cfg.collectionKey,
      languageCode: selected.first.languageCode,
      startedAt: DateTime.now(),
    );

    await saveSession(state);
    return state;
  }

  String _symbolFor(VocabularyItem item) {
    final surface = item.surfaceForm.trim();
    if (surface.length <= 12) return surface;
    return surface.substring(0, 12);
  }

  List<VocabularyItem> _uniqueShortWords(List<VocabularyItem> pool) {
    final seenSymbols = <String>{};
    final out = <VocabularyItem>[];
    for (final item in pool) {
      final symbol = _symbolFor(item);
      if (symbol.isEmpty) continue;
      if (!seenSymbols.add(symbol.toLowerCase())) continue;
      out.add(item);
    }
    return out;
  }

  Future<List<VocabularyItem>> _loadVocabulary(GameLaunchConfig config) async {
    if (!_signedIn) return const [];
    final collections = await _vocabulary.listCollections();
    final codes = <String>[];
    if (config.collectionKey == GameLaunchConfig.allCollectionsKey) {
      for (final c in collections) {
        codes.add(c.languageCode ?? c.name);
      }
      if (codes.isEmpty) codes.add('General');
    } else {
      codes.add(config.collectionKey);
    }

    final seen = <String>{};
    final items = <VocabularyItem>[];
    for (final code in codes) {
      try {
        final list = await _vocabulary.repository.listForLanguage(code);
        for (final item in list) {
          if (item.surfaceForm.trim().isEmpty) continue;
          if (seen.add(item.id)) items.add(item);
        }
      } catch (_) {}
    }
    return items;
  }

  /// Place / clear a cell and autosave.
  Future<WordSudokuSessionState> setCell({
    required WordSudokuSessionState state,
    required int row,
    required int col,
    required String value,
  }) async {
    if (state.status == WordSudokuStatus.solved) return state;
    var next = state.withCell(row, col, value);
    if (next.isSolved) {
      next = next.copyWith(completed: true);
      next = await _recordSolve(next);
      await completeSession(next);
      return next;
    }
    await saveSession(next);
    return next;
  }

  /// Explicit check button — validates without revealing solution.
  Future<({WordSudokuSessionState state, bool allCorrect, int mistakes})>
      checkBoard(WordSudokuSessionState state) async {
    var mistakes = 0;
    for (var r = 0; r < state.size; r++) {
      for (var c = 0; c < state.size; c++) {
        final cell = state.board[r][c];
        if (cell.isEmpty) continue;
        if (cell != state.solution[r][c]) mistakes++;
      }
    }
    final complete = state.isSolved;
    var next = state;
    if (complete && !state.masteryRecorded) {
      next = next.copyWith(completed: true);
      next = await _recordSolve(next);
      await completeSession(next);
    } else {
      await saveSession(next);
    }
    return (state: next, allCorrect: complete, mistakes: mistakes);
  }

  Future<WordSudokuSessionState> _recordSolve(
    WordSudokuSessionState state,
  ) async {
    if (state.masteryRecorded) return state;
    final now = DateTime.now();
    try {
      for (var i = 0; i < state.vocabularyIds.length; i++) {
        final vocabId = state.vocabularyIds[i];
        if (vocabId.isEmpty) continue;
        // Verified solve — full weight; no hint path in Sudoku.
        final mastery = await _progress.updateMastery(
          vocabId,
          levelDelta: 1,
          repetitionDelta: 1,
          lastReviewedAt: now,
        );
        await _progress.recordEvent(
          LearningEvent(
            id: '',
            type: LearningEventType.gamePlayed,
            vocabularyId: vocabId,
            sessionId: state.sessionId,
            payload: {
              'gameId': gameId,
              'outcome': 'solved',
              'difficulty': state.difficulty.storageKey,
              'size': state.size,
              'hintAssisted': false,
              'quality': 4,
              'level': mastery.level,
              'symbol': i < state.symbols.length ? state.symbols[i] : null,
            },
            createdAt: now,
          ),
        );
      }
    } catch (_) {}
    return state.copyWith(masteryRecorded: true);
  }

  @override
  Future<void> saveSession(WordSudokuSessionState state) async {
    await _sessions.saveUnfinished(
      SessionSnapshot(
        kind: _sessionKind,
        sessionId: state.sessionId,
        payload: state.toJson(),
        savedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<WordSudokuSessionState?> resumeSession({String? userId}) async {
    final snap = await _sessions.loadUnfinished(_sessionKind);
    if (snap == null) return null;
    try {
      final state = WordSudokuSessionState.fromJson(snap.payload);
      if (state.completed || state.symbols.isEmpty || state.board.isEmpty) {
        await discardSession();
        return null;
      }
      return state;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> completeSession(WordSudokuSessionState state) async {
    await discardSession();
  }

  @override
  Future<void> discardSession() async {
    await _sessions.clearUnfinished(_sessionKind);
  }

  @override
  Future<bool> hasUnfinishedSession() async {
    final state = await resumeSession();
    return state != null && state.status == WordSudokuStatus.playing;
  }
}

import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/game/game_engine.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_generator.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_state.dart';
import 'package:LingoMate/engines/notification/continuation_hooks.dart';
import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_vocabulary.dart';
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

  String _requireUid(String userId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to play Word Sudoku.');
    }
    if (userId.isNotEmpty && userId != uid) {
      throw StateError(
        'Word Sudoku session user does not match signed-in account.',
      );
    }
    return uid;
  }

  void _assertOwner(WordSudokuSessionState state) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to continue Word Sudoku.');
    }
    if (state.userId != null &&
        state.userId!.isNotEmpty &&
        state.userId != uid) {
      throw StateError('Word Sudoku session belongs to another account.');
    }
  }

  GameDifficulty _difficultyForSize(int size) {
    if (size >= WordSudokuDifficultyDefaults.advanced.size) {
      return GameDifficulty.advanced;
    }
    if (size >= WordSudokuDifficultyDefaults.medium.size) {
      return GameDifficulty.medium;
    }
    return GameDifficulty.beginner;
  }

  @override
  Future<WordSudokuSessionState> createSession({
    required String userId,
    GameLaunchConfig? config,
  }) async {
    final uid = _requireUid(userId);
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

    final effectiveDifficulty = _difficultyForSize(defaults.size);
    final state = WordSudokuSessionState(
      sessionId: 'sudoku_${DateTime.now().millisecondsSinceEpoch}',
      userId: uid,
      size: defaults.size,
      boxRows: defaults.boxRows,
      boxCols: defaults.boxCols,
      symbols: puzzle.symbols,
      vocabularyIds: selected.map((e) => e.id).toList(),
      board: puzzle.board,
      solution: puzzle.solution,
      givenMask: puzzle.givenMask,
      difficulty: effectiveDifficulty,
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
    _requireUid(_auth.currentUser?.uid ?? '');
    final all = config.collectionKey == GameLaunchConfig.allCollectionsKey;
    final codes = <String>[];
    if (all) {
      for (final c in await _vocabulary.listCollections()) {
        codes.add(c.languageCode ?? c.name);
      }
      if (codes.isEmpty) codes.add('General');
    } else {
      codes.add(config.collectionKey);
    }

    final seen = <String>{};
    final items = <VocabularyItem>[];
    Object? firstError;
    var successCount = 0;
    for (final code in codes) {
      try {
        final list = all
            ? await _vocabulary.repository.listForLanguage(code)
            : await readCollectionVocabulary(_vocabulary.repository, code);
        successCount++;
        for (final item in list) {
          if (item.surfaceForm.trim().isEmpty) continue;
          if (seen.add(item.id)) items.add(item);
        }
      } catch (e) {
        firstError ??= e;
      }
    }

    if (config.collectionKey != GameLaunchConfig.allCollectionsKey &&
        successCount == 0 &&
        firstError != null) {
      throw StateError('Could not load vocabulary for this collection.');
    }
    if (config.collectionKey == GameLaunchConfig.allCollectionsKey &&
        successCount == 0 &&
        firstError != null) {
      throw StateError('Could not load vocabulary collections.');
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
    _assertOwner(state);
    if (state.status == WordSudokuStatus.solved) return state;
    var next = state.withCell(row, col, value);
    if (next.isSolved) {
      next = next.copyWith(completed: true);
      await saveSession(next);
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
    _assertOwner(state);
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
      await saveSession(next);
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
        final mastery = await _progress.updateMastery(
          vocabId,
          levelDelta: 1,
          repetitionDelta: 1,
          lastReviewedAt: now,
        );
        await _progress.recordEvent(
          LearningEvent(
            id: 'game_${state.sessionId}_$vocabId',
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
      final recorded = state.copyWith(masteryRecorded: true);
      await saveSession(recorded);
      return recorded;
    } catch (_) {
      return state;
    }
  }

  @override
  Future<void> saveSession(WordSudokuSessionState state) async {
    await _sessions.saveUnfinished(
      SessionSnapshot(
        kind: _sessionKind,
        sessionId: state.sessionId,
        ownerUid: state.userId ?? _auth.currentUser?.uid,
        payload: state.toJson(),
        savedAt: DateTime.now(),
      ),
    );
    if (!state.completed) {
      await notifyUnfinishedSessionSaved(
        kind: _sessionKind,
        sessionId: state.sessionId,
        body: 'Continue Word Sudoku',
      );
    }
  }

  @override
  Future<WordSudokuSessionState?> resumeSession({String? userId}) async {
    final uid = _auth.currentUser?.uid;
    if (userId != null && userId.isNotEmpty && uid != null && userId != uid) {
      return null;
    }
    final snap = await _sessions.loadUnfinished(_sessionKind);
    if (snap == null) return null;
    try {
      var state = WordSudokuSessionState.fromJson(snap.payload);
      if (state.userId != null &&
          uid != null &&
          state.userId!.isNotEmpty &&
          state.userId != uid) {
        await discardSession();
        return null;
      }
      if (state.symbols.isEmpty || state.board.isEmpty) {
        await discardSession();
        return null;
      }
      if (state.completed && state.masteryRecorded) {
        await _clearIfSession(state.sessionId);
        return null;
      }
      if (state.completed && !state.masteryRecorded) {
        state = await _recordSolve(state);
        if (state.masteryRecorded) {
          await _clearIfSession(state.sessionId);
          return null;
        }
        return state;
      }
      return state;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> completeSession(WordSudokuSessionState state) async {
    _assertOwner(state);
    var next = state;
    if (!next.completed) {
      next = next.copyWith(completed: true);
      await saveSession(next);
    }
    if (!next.masteryRecorded && next.isSolved) {
      next = await _recordSolve(next);
    }
    if (!next.masteryRecorded) {
      return;
    }
    await _clearIfSession(next.sessionId);
  }

  Future<void> _clearIfSession(String sessionId) async {
    final snap = await _sessions.loadUnfinished(_sessionKind);
    if (snap == null) return;
    if (snap.sessionId == null || snap.sessionId == sessionId) {
      await discardSession();
    }
  }

  @override
  Future<void> discardSession() async {
    await _sessions.clearUnfinished(_sessionKind);
    await notifyUnfinishedSessionCleared(_sessionKind);
  }

  @override
  Future<bool> hasUnfinishedSession() async {
    final state = await resumeSession();
    return state != null && state.status == WordSudokuStatus.playing;
  }
}

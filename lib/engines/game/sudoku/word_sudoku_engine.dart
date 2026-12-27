import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/game/game_engine.dart';
import 'package:LingoMate/engines/game/game_vocabulary.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_generator.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_state.dart';
import 'package:LingoMate/engines/notification/continuation_hooks.dart';
import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';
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

  static final _singleWord = RegExp(
      r"^\p{L}[\p{L}\p{M}]*(?:[’'-]\p{L}[\p{L}\p{M}]*)*$",
      unicode: true);

  @override
  Future<WordSudokuSessionState> createSession({
    required String userId,
    GameLaunchConfig? config,
  }) async {
    final uid = _requireUid(userId);
    final cfg = config ?? await _configStore.load(gameId);
    await _configStore.save(gameId, cfg);

    final defaults = WordSudokuDifficultyDefaults.forDifficulty(cfg.difficulty);
    final target = await FirestoreUserSettingsRepository().getMainLanguage(uid);
    final pool = await loadGameVocabulary(_vocabulary.repository, cfg);
    final usable = <String,
        ({String symbol, String meaning, String id, String language})>{};
    for (final item in pool) {
      final word = item.surfaceForm.trim();
      final meaning = savedGameMeaning(item, target);
      if (!_singleWord.hasMatch(word) || meaning == null) continue;
      usable.putIfAbsent(
          word.toLowerCase(),
          () => (
                symbol: word,
                meaning: meaning,
                id: item.id,
                language: item.languageCode,
              ));
    }

    if (usable.length < defaults.size) {
      throw StateError(
        '${cfg.difficulty.label} Word Sudoku needs ${defaults.size} different '
        'single words with saved meanings. Add words or choose another collection.',
      );
    }

    final picked = usable.values.toList()..shuffle(_random);
    final selected = picked.take(defaults.size).toList();
    final symbols = selected.map((entry) => entry.symbol).toList();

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
      userId: uid,
      size: defaults.size,
      boxRows: defaults.boxRows,
      boxCols: defaults.boxCols,
      symbols: puzzle.symbols,
      meanings: {for (final entry in selected) entry.symbol: entry.meaning},
      vocabularyIds: selected.map((entry) => entry.id).toList(),
      board: puzzle.board,
      solution: puzzle.solution,
      givenMask: puzzle.givenMask,
      difficulty: cfg.difficulty,
      collectionKey: cfg.collectionKey,
      languageCode: selected.first.language,
      startedAt: DateTime.now(),
    );

    await saveSession(state);
    return state;
  }

  /// Place / clear a cell and autosave.
  Future<WordSudokuSessionState> setCell({
    required WordSudokuSessionState state,
    required int row,
    required int col,
    required String value,
  }) async {
    _assertOwner(state);
    if (state.completed) return state;
    final next = state.withCell(row, col, value);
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
    } else if (!state.completed) {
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
      if (!_validSavedBoard(state)) {
        await discardSession();
        return null;
      }
      if (state.meanings.isEmpty && uid != null && !state.completed) {
        // Pre-upgrade snapshots have no meanings. Preserve valid boards and
        // look up saved meanings by original id, without translating anything.
        final target =
            await FirestoreUserSettingsRepository().getMainLanguage(uid);
        final pool = await loadGameVocabulary(
            _vocabulary.repository,
            GameLaunchConfig(
              difficulty: state.difficulty,
              collectionKey: state.collectionKey,
            ));
        final byId = {for (final entry in pool) entry.id: entry};
        final meanings = <String, String>{};
        for (var i = 0;
            i < state.symbols.length && i < state.vocabularyIds.length;
            i++) {
          final item = byId[state.vocabularyIds[i]];
          if (item == null) continue;
          final meaning = savedGameMeaning(item, target);
          if (meaning != null) meanings[state.symbols[i]] = meaning;
        }
        state = state.copyWith(meanings: meanings);
        if (meanings.isNotEmpty) await saveSession(state);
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

  bool _validSavedBoard(WordSudokuSessionState state) {
    final size = state.size;
    final spec = WordSudokuDifficultyDefaults.forDifficulty(state.difficulty);
    if (size != spec.size ||
        state.boxRows != spec.boxRows ||
        state.boxCols != spec.boxCols ||
        state.symbols.any((word) => !_singleWord.hasMatch(word)) ||
        state.board.length != size ||
        state.solution.length != size ||
        state.givenMask.length != size ||
        state.board.any((r) => r.length != size) ||
        state.solution.any((r) => r.length != size || r.contains('')) ||
        state.givenMask.any((r) => r.length != size)) return false;
    int count(List<List<String>> board) => _generator.countSolutions(
          board: board,
          symbols: state.symbols,
          size: size,
          boxRows: state.boxRows,
          boxCols: state.boxCols,
        );
    final givens = List.generate(
        size,
        (r) => List.generate(size, (c) {
              if (!state.givenMask[r][c]) return '';
              return state.board[r][c];
            }));
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final value = state.board[r][c];
        if (state.givenMask[r][c] && value != state.solution[r][c])
          return false;
        if (value.isNotEmpty && !state.symbols.contains(value)) return false;
      }
    }
    return count(state.solution) == 1 && count(givens) == 1;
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
    return state != null && !state.completed;
  }
}

import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/game/game_engine.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/session/session_store.dart';

/// Hangman Game Engine — personal vocabulary, letter autosave, mastery on win.
class HangmanEngine implements GameEngine<HangmanSessionState> {
  HangmanEngine({
    ProgressEngine? progressEngine,
    VocabularyEngine? vocabularyEngine,
    SessionStore? sessionStore,
    GameLaunchConfigStore? configStore,
    FirebaseAuth? auth,
    Random? random,
  })  : _progress = progressEngine ?? DefaultProgressEngine(),
        _vocabulary = vocabularyEngine ?? DefaultVocabularyEngine(),
        _sessions = sessionStore ?? SharedPreferencesSessionStore(),
        _configStore = configStore ?? GameLaunchConfigStore(),
        _auth = auth ?? FirebaseAuth.instance,
        _random = random ?? Random();

  final ProgressEngine _progress;
  final VocabularyEngine _vocabulary;
  final SessionStore _sessions;
  final GameLaunchConfigStore _configStore;
  final FirebaseAuth _auth;
  final Random _random;

  @override
  String get gameId => GameIds.hangman;

  String get _sessionKind => SessionKinds.forGame(gameId);

  bool get _signedIn => _auth.currentUser != null;

  @override
  Future<HangmanSessionState> createSession({
    required String userId,
    GameLaunchConfig? config,
  }) async {
    final cfg = config ?? await _configStore.load(gameId);
    await _configStore.save(gameId, cfg);

    final defaults = HangmanDifficultyDefaults.forDifficulty(cfg.difficulty);
    final pool = await _loadVocabulary(cfg);
    final candidates = pool.where((item) {
      final secret = HangmanSessionState.normalizeSecret(item.surfaceForm);
      return secret.length >= defaults.minLetters &&
          secret.length <= defaults.maxLetters;
    }).toList();

    if (candidates.isEmpty) {
      throw StateError(
        'No vocabulary words fit ${cfg.difficulty.label} Hangman '
        '(${defaults.minLetters}–${defaults.maxLetters} letters). '
        'Add more phrases on Learn.',
      );
    }

    final item = candidates[_random.nextInt(candidates.length)];
    final secret = HangmanSessionState.normalizeSecret(item.surfaceForm);
    final state = HangmanSessionState(
      sessionId: 'hangman_${DateTime.now().millisecondsSinceEpoch}',
      vocabularyId: item.id,
      secretWord: secret,
      languageCode: item.languageCode,
      hint: (item.gloss?.trim().isNotEmpty ?? false) ? item.gloss!.trim() : null,
      maxWrong: defaults.maxWrong,
      difficulty: cfg.difficulty,
      collectionKey: cfg.collectionKey,
      startedAt: DateTime.now(),
    );

    await saveSession(state);
    return state;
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

  /// Guess one letter; autosaves after each press.
  Future<HangmanSessionState> guessLetter({
    required HangmanSessionState state,
    required String letter,
  }) async {
    if (state.status != HangmanStatus.playing) return state;
    final normalized = letter.trim().toUpperCase();
    if (normalized.length != 1 || !RegExp(r'^[A-Z]$').hasMatch(normalized)) {
      return state;
    }
    if (state.guessedLetters.contains(normalized)) return state;

    var next = state.copyWith(
      guessedLetters: [...state.guessedLetters, normalized],
    );

    if (next.status != HangmanStatus.playing) {
      next = next.copyWith(completed: true);
      next = await _maybeRecordMastery(next);
      await completeSession(next);
      return next;
    }

    await saveSession(next);
    return next;
  }

  /// Reveal gloss hint (when difficulty allows); lowers mastery weight on win.
  Future<HangmanSessionState> revealHint(HangmanSessionState state) async {
    if (!state.defaults.hintAvailable) return state;
    if (state.hint == null || state.hint!.isEmpty) return state;
    if (state.hintRevealed) return state;
    final next = state.copyWith(hintRevealed: true);
    await saveSession(next);
    return next;
  }

  Future<HangmanSessionState> _maybeRecordMastery(
    HangmanSessionState state,
  ) async {
    if (state.masteryRecorded) return state;
    if (state.status != HangmanStatus.won) {
      // Loss still emits a game_played event without mastery bump.
      try {
        await _progress.recordEvent(
          LearningEvent(
            id: '',
            type: LearningEventType.gamePlayed,
            vocabularyId: state.vocabularyId,
            sessionId: state.sessionId,
            payload: {
              'gameId': gameId,
              'outcome': 'lost',
              'difficulty': state.difficulty.storageKey,
              'wrongCount': state.wrongCount,
              'hintAssisted': state.hintRevealed,
            },
            createdAt: DateTime.now(),
          ),
        );
      } catch (_) {}
      return state.copyWith(masteryRecorded: true);
    }

    final defaults = state.defaults;
    final hintAssisted = state.hintRevealed;
    final quality =
        hintAssisted ? defaults.hintAssistedWeight : defaults.verifiedWeight;
    // Hint-assisted verified answers get a smaller mastery bump.
    final levelDelta = hintAssisted ? 0 : 1;

    try {
      final mastery = await _progress.updateMastery(
        state.vocabularyId,
        levelDelta: levelDelta,
        repetitionDelta: 1,
        lastReviewedAt: DateTime.now(),
      );
      await _progress.recordEvent(
        LearningEvent(
          id: '',
          type: LearningEventType.gamePlayed,
          vocabularyId: state.vocabularyId,
          sessionId: state.sessionId,
          payload: {
            'gameId': gameId,
            'outcome': 'won',
            'difficulty': state.difficulty.storageKey,
            'hintAssisted': hintAssisted,
            'quality': quality,
            'level': mastery.level,
            'wrongCount': state.wrongCount,
          },
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      // Best-effort — game UX must not fail on progress write.
    }

    return state.copyWith(masteryRecorded: true);
  }

  @override
  Future<void> saveSession(HangmanSessionState state) async {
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
  Future<HangmanSessionState?> resumeSession({String? userId}) async {
    final snap = await _sessions.loadUnfinished(_sessionKind);
    if (snap == null) return null;
    try {
      final state = HangmanSessionState.fromJson(snap.payload);
      if (state.completed || state.secretWord.isEmpty) {
        await discardSession();
        return null;
      }
      return state;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> completeSession(HangmanSessionState state) async {
    // Keep a completed snapshot briefly cleared so hub shows "new game".
    await discardSession();
  }

  @override
  Future<void> discardSession() async {
    await _sessions.clearUnfinished(_sessionKind);
  }

  @override
  Future<bool> hasUnfinishedSession() async {
    final state = await resumeSession();
    return state != null && state.status == HangmanStatus.playing;
  }
}

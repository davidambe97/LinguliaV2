import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/game/game_engine.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/engines/notification/continuation_hooks.dart';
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

  String _requireUid(String userId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to play Hangman.');
    }
    if (userId.isNotEmpty && userId != uid) {
      throw StateError('Hangman session user does not match signed-in account.');
    }
    return uid;
  }

  void _assertOwner(HangmanSessionState state) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Sign in to continue Hangman.');
    }
    if (state.userId != null &&
        state.userId!.isNotEmpty &&
        state.userId != uid) {
      throw StateError('Hangman session belongs to another account.');
    }
  }

  @override
  Future<HangmanSessionState> createSession({
    required String userId,
    GameLaunchConfig? config,
  }) async {
    final uid = _requireUid(userId);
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
      userId: uid,
      vocabularyId: item.id,
      secretWord: secret,
      languageCode: item.languageCode,
      // Always-on meaning: gloss preferred, clear fallback otherwise.
      hint: HangmanSessionState.meaningHintFor(item, secret: secret),
      contextBlurb: HangmanSessionState.contextBlurbFor(item, cfg),
      maxWrong: defaults.maxWrong,
      difficulty: cfg.difficulty,
      collectionKey: cfg.collectionKey,
      startedAt: DateTime.now(),
    );

    // One unfinished Hangman round per user — new game replaces prior snapshot.
    await saveSession(state);
    return state;
  }

  Future<List<VocabularyItem>> _loadVocabulary(GameLaunchConfig config) async {
    _requireUid(_auth.currentUser?.uid ?? '');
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
    Object? firstError;
    var successCount = 0;
    for (final code in codes) {
      try {
        final list = await _vocabulary.repository.listForLanguage(code);
        successCount++;
        for (final item in list) {
          if (item.surfaceForm.trim().isEmpty) continue;
          if (seen.add(item.id)) items.add(item);
        }
      } catch (e) {
        firstError ??= e;
      }
    }

    // Specific collection: surface load failures instead of "add phrases".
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

  /// Guess one letter; autosaves after each press.
  Future<HangmanSessionState> guessLetter({
    required HangmanSessionState state,
    required String letter,
  }) async {
    _assertOwner(state);
    if (state.status != HangmanStatus.playing) return state;
    final normalized = letter.trim().toUpperCase();
    if (normalized.length != 1 ||
        !RegExp(r'\p{L}', unicode: true).hasMatch(normalized)) {
      return state;
    }
    if (state.guessedLetters.contains(normalized)) return state;

    var next = state.copyWith(
      guessedLetters: [...state.guessedLetters, normalized],
    );

    if (next.status != HangmanStatus.playing) {
      next = next.copyWith(completed: true);
      // Persist terminal board before rewards so a crash can resume safely.
      await saveSession(next);
      next = await _maybeRecordMastery(next);
      await completeSession(next);
      return next;
    }

    await saveSession(next);
    return next;
  }

  /// Legacy: gloss is always visible now. Kept for old UI / snapshots.
  Future<HangmanSessionState> revealHint(HangmanSessionState state) async {
    _assertOwner(state);
    if (state.status != HangmanStatus.playing) return state;
    if (state.hint == null || state.hint!.isEmpty) return state;
    if (state.hintRevealed) return state;
    final next = state.copyWith(hintRevealed: true);
    await saveSession(next);
    return next;
  }

  /// Power: reveal one still-hidden letter (once per game). Lowers mastery.
  Future<HangmanSessionState> revealLetter(HangmanSessionState state) async {
    _assertOwner(state);
    if (state.status != HangmanStatus.playing) return state;
    if (state.letterRevealUsed) return state;
    final pending = state.unrevealedLetters;
    if (pending.isEmpty) return state;

    final pick = pending[_random.nextInt(pending.length)];
    var next = state.copyWith(
      letterRevealUsed: true,
      guessedLetters: [...state.guessedLetters, pick],
    );

    if (next.status != HangmanStatus.playing) {
      next = next.copyWith(completed: true);
      await saveSession(next);
      next = await _maybeRecordMastery(next);
      await completeSession(next);
      return next;
    }

    await saveSession(next);
    return next;
  }

  /// Power: show language / list / gloss-direction context (once per game).
  Future<HangmanSessionState> revealContext(HangmanSessionState state) async {
    _assertOwner(state);
    if (state.status != HangmanStatus.playing) return state;
    if (state.contextRevealed) return state;
    if (state.contextBlurb == null || state.contextBlurb!.trim().isEmpty) {
      // Still consume the power so the button disables; UI shows a fallback.
      final next = state.copyWith(
        contextRevealed: true,
        contextBlurb:
            'Language: ${state.languageCode}\nList: ${state.collectionKey}',
      );
      await saveSession(next);
      return next;
    }
    final next = state.copyWith(contextRevealed: true);
    await saveSession(next);
    return next;
  }

  Future<HangmanSessionState> _maybeRecordMastery(
    HangmanSessionState state,
  ) async {
    if (state.masteryRecorded) return state;

    final eventId = 'game_${state.sessionId}';

    if (state.status != HangmanStatus.won) {
      try {
        await _progress.recordEvent(
          LearningEvent(
            id: eventId,
            type: LearningEventType.gamePlayed,
            vocabularyId: state.vocabularyId,
            sessionId: state.sessionId,
            payload: {
              'gameId': gameId,
              'outcome': 'lost',
              'difficulty': state.difficulty.storageKey,
              'wrongCount': state.wrongCount,
              'hintAssisted': state.powerAssisted,
              'letterRevealUsed': state.letterRevealUsed,
              'contextRevealed': state.contextRevealed,
            },
            createdAt: DateTime.now(),
          ),
        );
        final recorded = state.copyWith(masteryRecorded: true);
        await saveSession(recorded);
        return recorded;
      } catch (_) {
        return state;
      }
    }

    final defaults = state.defaults;
    final hintAssisted = state.powerAssisted;
    final quality =
        hintAssisted ? defaults.hintAssistedWeight : defaults.verifiedWeight;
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
          id: eventId,
          type: LearningEventType.gamePlayed,
          vocabularyId: state.vocabularyId,
          sessionId: state.sessionId,
          payload: {
            'gameId': gameId,
            'outcome': 'won',
            'difficulty': state.difficulty.storageKey,
            'hintAssisted': hintAssisted,
            'letterRevealUsed': state.letterRevealUsed,
            'contextRevealed': state.contextRevealed,
            'quality': quality,
            'level': mastery.level,
            'wrongCount': state.wrongCount,
          },
          createdAt: DateTime.now(),
        ),
      );
      final recorded = state.copyWith(masteryRecorded: true);
      await saveSession(recorded);
      return recorded;
    } catch (_) {
      // Leave masteryRecorded false so complete/resume can retry.
      return state;
    }
  }

  @override
  Future<void> saveSession(HangmanSessionState state) async {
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
        body: 'Continue Hangman',
      );
    }
  }

  @override
  Future<HangmanSessionState?> resumeSession({String? userId}) async {
    final uid = _auth.currentUser?.uid;
    if (userId != null &&
        userId.isNotEmpty &&
        uid != null &&
        userId != uid) {
      return null;
    }
    final snap = await _sessions.loadUnfinished(_sessionKind);
    if (snap == null) return null;
    try {
      var state = HangmanSessionState.fromJson(snap.payload);
      if (state.userId != null &&
          uid != null &&
          state.userId!.isNotEmpty &&
          state.userId != uid) {
        await discardSession();
        return null;
      }
      if (state.secretWord.isEmpty) {
        await discardSession();
        return null;
      }
      if (state.completed && state.masteryRecorded) {
        await _clearIfSession(state.sessionId);
        return null;
      }
      if (state.completed && !state.masteryRecorded) {
        state = await _maybeRecordMastery(state);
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
  Future<void> completeSession(HangmanSessionState state) async {
    _assertOwner(state);
    var next = state;
    if (!next.completed) {
      next = next.copyWith(completed: true);
      await saveSession(next);
    }
    if (!next.masteryRecorded) {
      next = await _maybeRecordMastery(next);
    }
    if (!next.masteryRecorded) {
      // Keep snapshot so resume can retry progress writes.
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
    return state != null && state.status == HangmanStatus.playing;
  }
}

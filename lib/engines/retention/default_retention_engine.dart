import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/notification/continuation_hooks.dart';
import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_mastery_repository.dart';
import 'package:LingoMate/shared/repositories/mastery_repository.dart';
import 'package:LingoMate/shared/session/session_store.dart';

/// Default Retention Engine — due queue + ladder scheduling + session restore.
///
/// Uses existing Firestore mastery + vocabulary/phrase adapters. No Cloud
/// Functions, Hangman, Sudoku, or AI.
class DefaultRetentionEngine implements RetentionEngine {
  DefaultRetentionEngine({
    ProgressEngine? progressEngine,
    VocabularyEngine? vocabularyEngine,
    MasteryRepository? mastery,
    SessionStore? sessionStore,
    RetentionConfigStore? configStore,
    FirebaseAuth? auth,
  })  : _progress = progressEngine ?? DefaultProgressEngine(),
        _vocabulary = vocabularyEngine ?? DefaultVocabularyEngine(),
        _mastery = mastery ?? FirestoreMasteryRepository(),
        _sessions = sessionStore ?? SharedPreferencesSessionStore(),
        _configStore = configStore ?? RetentionConfigStore(),
        _auth = auth ?? FirebaseAuth.instance;

  final ProgressEngine _progress;
  final VocabularyEngine _vocabulary;
  final MasteryRepository _mastery;
  final SessionStore _sessions;
  final RetentionConfigStore _configStore;
  final FirebaseAuth _auth;

  bool get _signedIn => _auth.currentUser != null;

  @override
  Future<List<VocabularyItem>> dueForReview({
    DateTime? asOf,
    RetentionConfig? config,
    int? limit,
    bool applySessionLimit = true,
  }) {
    return getDueVocabulary(
      asOf: asOf,
      config: config,
      limit: limit,
      applySessionLimit: applySessionLimit,
    );
  }

  @override
  Future<List<VocabularyItem>> getDueVocabulary({
    DateTime? asOf,
    RetentionConfig? config,
    int? limit,
    bool applySessionLimit = true,
  }) async {
    if (!_signedIn) return const [];

    final cfg = config ?? await _configStore.load();
    final now = asOf ?? DateTime.now();

    final items = await _loadVocabulary(cfg);
    if (items.isEmpty) return const [];

    final all = await _mastery.listAll();
    final masteryById = {for (final m in all) m.vocabularyId: m};

    final due = <_DueCandidate>[];
    for (final item in items) {
      if (item.id.isEmpty || item.surfaceForm.trim().isEmpty) continue;
      // Reviewable items need a gloss (translation recall).
      final gloss = item.gloss?.trim();
      if (gloss == null || gloss.isEmpty) continue;
      final mastery = masteryById[item.id] ?? Mastery.initial(item.id);
      if (_isDue(mastery, now)) {
        due.add(_DueCandidate(item: item, mastery: mastery));
      }
    }

    // New / overdue first, then lower levels, then oldest nextReviewAt.
    due.sort((a, b) {
      final aNext = a.mastery.nextReviewAt;
      final bNext = b.mastery.nextReviewAt;
      if (aNext == null && bNext != null) return -1;
      if (aNext != null && bNext == null) return 1;
      if (aNext != null && bNext != null) {
        final byDate = aNext.compareTo(bNext);
        if (byDate != 0) return byDate;
      }
      return a.mastery.level.compareTo(b.mastery.level);
    });

    if (!applySessionLimit) {
      return due.map((c) => c.item).toList();
    }

    final cap = (limit ?? cfg.wordsPerSession).clamp(1, 100).toInt();
    return due.take(cap).map((c) => c.item).toList();
  }

  bool _isDue(Mastery mastery, DateTime asOf) {
    final next = mastery.nextReviewAt;
    if (next == null) return true; // New / never scheduled
    return !next.isAfter(asOf);
  }

  Future<List<VocabularyItem>> _loadVocabulary(RetentionConfig config) async {
    final codes = <String>[];
    final singleCollection =
        config.collectionKey != RetentionConfig.allCollectionsKey;

    if (!singleCollection) {
      for (final c in await _vocabulary.listCollections()) {
        codes.add(c.languageCode ?? c.name);
      }
      if (codes.isEmpty) codes.add('General');
    } else {
      codes.add(config.collectionKey);
      if (config.collectionKey != 'General') codes.add('General');
    }

    final seen = <String>{};
    final items = <VocabularyItem>[];
    Object? lastError;
    var failures = 0;

    for (final code in codes) {
      try {
        final list = await _vocabulary.repository.listForLanguage(code);
        for (final item in list) {
          // A selected list includes its saved phrases plus matching General
          // phrases, just like the same filter in Home and Dictionary.
          if (singleCollection &&
              code != config.collectionKey &&
              !languageCodesMatch(item.languageCode, config.collectionKey)) {
            continue;
          }
          if (seen.add(item.id)) items.add(item);
        }
      } catch (e) {
        failures++;
        lastError = e;
        if (singleCollection && code == config.collectionKey) {
          throw StateError(
            'Could not load vocabulary for collection "$code": $e',
          );
        }
      }
    }

    if (items.isEmpty && failures > 0 && lastError != null) {
      throw StateError('Could not load vocabulary collections: $lastError');
    }
    return items;
  }

  @override
  Future<Mastery> scheduleNextReview({
    required String vocabularyId,
    required int quality,
    String? sessionId,
    DateTime? asOf,
    RetentionConfig? config,
  }) async {
    return recordReview(
      vocabularyId: vocabularyId,
      quality: quality,
      sessionId: sessionId,
      asOf: asOf,
      config: config,
    );
  }

  @override
  Future<Mastery> recordReview({
    required String vocabularyId,
    required int quality,
    String? sessionId,
    String? response,
    bool? correct,
    DateTime? asOf,
    RetentionConfig? config,
  }) async {
    if (!_signedIn || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }

    final cfg = config ?? await _configStore.load();
    final now = asOf ?? DateTime.now();
    final q = quality.clamp(0, 5).toInt();
    final current = await _progress.getMastery(vocabularyId);
    final nextLevel = MasteryLadder.nextLevel(
      currentLevel: current.level,
      quality: q,
    );
    final ladderInterval = MasteryLadder.intervalDaysForLevel(nextLevel);
    // User cadence floors successful intervals; failures stay immediate.
    final interval = q <= 1
        ? 0
        : (ladderInterval < cfg.frequencyDays
            ? cfg.frequencyDays
            : ladderInterval);
    final nextAt = MasteryLadder.nextReviewAt(
      level: nextLevel,
      quality: q,
      asOf: now,
      minIntervalDays: cfg.frequencyDays,
    );

    final updated = await _progress.updateMastery(
      vocabularyId,
      levelDelta: nextLevel - current.level,
      repetitionDelta: 1,
      intervalDays: interval,
      lastReviewedAt: now,
      nextReviewAt: nextAt,
    );

    try {
      await _progress.recordEvent(
        LearningEvent(
          id: '',
          type: LearningEventType.vocabularyReviewed,
          vocabularyId: vocabularyId,
          sessionId: sessionId,
          payload: {
            'quality': q,
            'level': updated.level,
            'stage': MasteryLadder.labelForLevel(updated.level),
            'intervalDays': updated.intervalDays,
            'frequencyDays': cfg.frequencyDays,
            if (correct != null) 'correct': correct,
            if (response != null) 'response': response,
          },
          createdAt: now,
        ),
      );
    } catch (_) {
      // Best-effort event write (Phase 5 pattern) — mastery is the SoT for
      // scheduling; event history can lag without blocking the review UX.
    }

    return updated;
  }

  @override
  ReviewAnswerResult evaluateAnswer({
    required ReviewQuestion question,
    required String response,
  }) {
    final correct = question.matches(response);
    final quality = correct ? 4 : 1;
    return ReviewAnswerResult(
      vocabularyId: question.vocabularyId,
      response: response,
      correct: correct,
      quality: quality,
    );
  }

  @override
  Future<Mastery> submitAnswer({
    required ReviewQuestion question,
    required String response,
    required String sessionId,
    DateTime? asOf,
    RetentionConfig? config,
  }) async {
    final evaluated = evaluateAnswer(question: question, response: response);
    return recordReview(
      vocabularyId: question.vocabularyId,
      quality: evaluated.quality,
      sessionId: sessionId,
      response: response,
      correct: evaluated.correct,
      asOf: asOf,
      config: config,
    );
  }

  @override
  Future<ReviewSessionState> startSession({
    RetentionConfig? config,
    DateTime? asOf,
  }) async {
    final cfg = config ?? await _configStore.load();
    await _configStore.save(cfg);

    final due = await getDueVocabulary(asOf: asOf, config: cfg);
    final pool = await _loadVocabulary(cfg);
    final sessionId = 'review_${DateTime.now().millisecondsSinceEpoch}';

    final state = ReviewSessionState.fromVocabulary(
      sessionId: sessionId,
      items: due,
      config: cfg,
      distractorPool: pool,
      startedAt: asOf ?? DateTime.now(),
    );

    await saveSession(state);
    return state;
  }

  @override
  Future<ReviewSessionState?> loadUnfinishedSession() async {
    final snap = await _sessions.loadUnfinished(SessionKinds.review);
    if (snap == null) return null;
    try {
      final state = ReviewSessionState.fromJson(snap.payload);
      if (state.completed || state.questions.isEmpty) {
        await clearSession();
        return null;
      }
      return state;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSession(ReviewSessionState state) async {
    await _sessions.saveUnfinished(
      SessionSnapshot(
        kind: SessionKinds.review,
        sessionId: state.sessionId,
        ownerUid: _auth.currentUser?.uid,
        payload: state.toJson(),
        savedAt: DateTime.now(),
      ),
    );
    if (!state.completed) {
      await notifyUnfinishedSessionSaved(
        kind: SessionKinds.review,
        sessionId: state.sessionId,
        body: 'Continue your review session',
      );
    }
  }

  @override
  Future<void> clearSession() async {
    await _sessions.clearUnfinished(SessionKinds.review);
    await notifyUnfinishedSessionCleared(SessionKinds.review);
  }
}

class _DueCandidate {
  const _DueCandidate({required this.item, required this.mastery});

  final VocabularyItem item;
  final Mastery mastery;
}

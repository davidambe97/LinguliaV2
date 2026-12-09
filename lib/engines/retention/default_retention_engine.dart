import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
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
  }) {
    return getDueVocabulary(asOf: asOf, config: config, limit: limit);
  }

  @override
  Future<List<VocabularyItem>> getDueVocabulary({
    DateTime? asOf,
    RetentionConfig? config,
    int? limit,
  }) async {
    if (!_signedIn) return const [];

    final cfg = config ?? await _configStore.load();
    final now = asOf ?? DateTime.now();
    final cap = limit ?? cfg.wordsPerSession;

    final items = await _loadVocabulary(cfg);
    if (items.isEmpty) return const [];

    Map<String, Mastery> masteryById = {};
    try {
      final all = await _mastery.listAll();
      masteryById = {for (final m in all) m.vocabularyId: m};
    } catch (_) {
      masteryById = {};
    }

    final due = <_DueCandidate>[];
    for (final item in items) {
      if (item.id.isEmpty || item.surfaceForm.trim().isEmpty) continue;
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

    return due.take(cap.clamp(1, 100)).map((c) => c.item).toList();
  }

  bool _isDue(Mastery mastery, DateTime asOf) {
    final next = mastery.nextReviewAt;
    if (next == null) return true; // New / never scheduled
    return !next.isAfter(asOf);
  }

  Future<List<VocabularyItem>> _loadVocabulary(RetentionConfig config) async {
    final collections = await _vocabulary.listCollections();
    final codes = <String>[];
    if (config.collectionKey == RetentionConfig.allCollectionsKey) {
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
          if (seen.add(item.id)) items.add(item);
        }
      } catch (_) {
        // Skip missing language lists.
      }
    }
    return items;
  }

  @override
  Future<Mastery> scheduleNextReview({
    required String vocabularyId,
    required int quality,
    String? sessionId,
    DateTime? asOf,
  }) async {
    return recordReview(
      vocabularyId: vocabularyId,
      quality: quality,
      sessionId: sessionId,
      asOf: asOf,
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
  }) async {
    if (!_signedIn || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }

    final now = asOf ?? DateTime.now();
    final q = quality.clamp(0, 5);
    final current = await _progress.getMastery(vocabularyId);
    final nextLevel = MasteryLadder.nextLevel(
      currentLevel: current.level,
      quality: q,
    );
    final interval = MasteryLadder.intervalDaysForLevel(nextLevel);
    final nextAt = MasteryLadder.nextReviewAt(
      level: nextLevel,
      quality: q,
      asOf: now,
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
            if (correct != null) 'correct': correct,
            if (response != null) 'response': response,
          },
          createdAt: now,
        ),
      );
    } catch (_) {
      // Best-effort — review UX must not fail on event write.
    }

    return updated;
  }

  @override
  ReviewAnswerResult evaluateAnswer({
    required ReviewQuestion question,
    required String response,
  }) {
    final correct = question.matches(response);
    // MC / typed binary map onto SM-2-ish quality bands.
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
  }) async {
    final evaluated = evaluateAnswer(question: question, response: response);
    return recordReview(
      vocabularyId: question.vocabularyId,
      quality: evaluated.quality,
      sessionId: sessionId,
      response: response,
      correct: evaluated.correct,
      asOf: asOf,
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
    final sessionId =
        'review_${DateTime.now().millisecondsSinceEpoch}';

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
        payload: state.toJson(),
        savedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> clearSession() async {
    await _sessions.clearUnfinished(SessionKinds.review);
  }
}

class _DueCandidate {
  const _DueCandidate({required this.item, required this.mastery});

  final VocabularyItem item;
  final Mastery mastery;
}

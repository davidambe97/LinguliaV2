import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_learning_event_repository.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_mastery_repository.dart';
import 'package:LingoMate/shared/repositories/adapters/legacy_phrase_vocabulary_repository.dart';
import 'package:LingoMate/shared/repositories/learning_event_repository.dart';
import 'package:LingoMate/shared/repositories/mastery_repository.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

/// Default Progress Engine — mastery + learning events (Phase 5 foundations).
///
/// No SRS scheduling yet; [updateMastery] only applies simple level/repetition
/// bumps so later Retention / Games phases have a stable API.
class DefaultProgressEngine implements ProgressEngine {
  DefaultProgressEngine({
    LearningEventRepository? learningEvents,
    MasteryRepository? mastery,
    VocabularyRepository? vocabulary,
    FirebaseAuth? auth,
  })  : _learningEvents =
            learningEvents ?? FirestoreLearningEventRepository(),
        _mastery = mastery ?? FirestoreMasteryRepository(),
        _vocabulary = vocabulary ?? LegacyPhraseVocabularyRepository(),
        _auth = auth ?? FirebaseAuth.instance;

  final LearningEventRepository _learningEvents;
  final MasteryRepository _mastery;
  final VocabularyRepository _vocabulary;
  final FirebaseAuth _auth;

  bool get _signedIn => _auth.currentUser != null;

  @override
  Future<Mastery> getMastery(String vocabularyId) async {
    if (!_signedIn || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }
    final existing = await _mastery.get(vocabularyId);
    return existing ?? Mastery.initial(vocabularyId);
  }

  @override
  Future<Mastery> initialiseMastery(String vocabularyId) async {
    if (!_signedIn || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }
    final existing = await _mastery.get(vocabularyId);
    if (existing != null) return existing;
    final created = Mastery.initial(vocabularyId);
    await _mastery.upsert(created);
    return created;
  }

  @override
  Future<Mastery> updateMastery(
    String vocabularyId, {
    int levelDelta = 0,
    int repetitionDelta = 0,
    double? easeFactor,
    int? intervalDays,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  }) async {
    if (!_signedIn || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }
    final current = await getMastery(vocabularyId);
    final updated = current.copyWith(
      level: (current.level + levelDelta).clamp(0, 10).toInt(),
      repetitions:
          (current.repetitions + repetitionDelta).clamp(0, 9999).toInt(),
      easeFactor: easeFactor ?? current.easeFactor,
      intervalDays: intervalDays ?? current.intervalDays,
      lastReviewedAt: lastReviewedAt ?? current.lastReviewedAt,
      nextReviewAt: nextReviewAt ?? current.nextReviewAt,
    );
    await _mastery.upsert(updated);
    return updated;
  }

  @override
  Future<void> recordEvent(LearningEvent event) async {
    if (!_signedIn) return;
    await _learningEvents.append(event);
  }

  @override
  Stream<List<LearningEvent>> watchRecentEvents({int limit = 50}) {
    if (!_signedIn) {
      return Stream.value(const <LearningEvent>[]);
    }
    return _learningEvents.watchRecent(limit: limit);
  }

  @override
  Future<void> onVocabularyAdded({
    required String vocabularyId,
    String? languageCode,
    String? surfaceForm,
  }) async {
    if (!_signedIn || vocabularyId.isEmpty) return;
    try {
      await initialiseMastery(vocabularyId);
      await recordEvent(
        LearningEvent(
          id: '',
          type: LearningEventType.vocabularyAdded,
          vocabularyId: vocabularyId,
          payload: {
            if (languageCode != null) 'languageCode': languageCode,
            if (surfaceForm != null) 'surfaceForm': surfaceForm,
          },
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      // Best-effort — Learn must never fail because progress write failed.
    }
  }

  @override
  Future<void> onVocabularyDeleted({
    required String vocabularyId,
    String? languageCode,
  }) async {
    if (!_signedIn || vocabularyId.isEmpty) return;
    try {
      await recordEvent(
        LearningEvent(
          id: '',
          type: LearningEventType.vocabularyDeleted,
          vocabularyId: vocabularyId,
          payload: {
            if (languageCode != null) 'languageCode': languageCode,
          },
          createdAt: DateTime.now(),
        ),
      );
      // Keep mastery history for now; Retention may reconcile later.
    } catch (_) {}
  }

  @override
  Future<ProgressSummary> getSummary() async {
    if (!_signedIn) return ProgressSummary.empty;

    try {
      var vocabCount = 0;
      final collections = await _vocabulary.listCollections();
      for (final collection in collections) {
        final code = collection.languageCode ?? collection.name;
        final items = await _vocabulary.listForLanguage(code);
        vocabCount += items.length;
      }

      final masteryList = await _mastery.listAll();
      var atZero = 0;
      var aboveZero = 0;
      for (final m in masteryList) {
        if (m.level <= 0) {
          atZero++;
        } else {
          aboveZero++;
        }
      }

      final events = await _learningEvents.listRecent(limit: 50);

      return ProgressSummary(
        vocabularyCount: vocabCount,
        masteryCount: masteryList.length,
        learningAtZero: atZero,
        learningAboveZero: aboveZero,
        recentEventCount: events.length,
        signedIn: true,
      );
    } catch (_) {
      return const ProgressSummary(signedIn: true);
    }
  }
}

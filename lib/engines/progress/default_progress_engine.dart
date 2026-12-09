import 'package:cloud_firestore/cloud_firestore.dart';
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
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _learningEvents = learningEvents,
        _mastery = mastery,
        _vocabulary = vocabulary;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final LearningEventRepository? _learningEvents;
  final MasteryRepository? _mastery;
  final VocabularyRepository? _vocabulary;

  LearningEventRepository get learningEvents =>
      _learningEvents ??
      FirestoreLearningEventRepository(auth: _auth, firestore: _firestore);

  MasteryRepository get mastery =>
      _mastery ?? FirestoreMasteryRepository(auth: _auth, firestore: _firestore);

  VocabularyRepository get vocabulary =>
      _vocabulary ??
      LegacyPhraseVocabularyRepository(auth: _auth, firestore: _firestore);

  String? get _currentUid => _auth.currentUser?.uid;

  bool _isSignedIn([String? uid]) => (uid ?? _currentUid) != null;

  static String eventIdFor({
    required LearningEventType type,
    required String vocabularyId,
  }) =>
      '${type.storageKey}_$vocabularyId';

  @override
  Future<Mastery> getMastery(String vocabularyId, {String? uid}) async {
    if (!_isSignedIn(uid) || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }
    final existing = await mastery.get(vocabularyId, uid: uid);
    return existing ?? Mastery.initial(vocabularyId);
  }

  @override
  Future<Mastery> initialiseMastery(String vocabularyId, {String? uid}) async {
    if (!_isSignedIn(uid) || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }
    final existing = await mastery.get(vocabularyId, uid: uid);
    if (existing != null) return existing;
    final created = Mastery.initial(vocabularyId);
    await mastery.upsert(created, uid: uid);
    return created;
  }

  @override
  Future<Mastery> updateMastery(
    String vocabularyId, {
    String? uid,
    int levelDelta = 0,
    int repetitionDelta = 0,
    double? easeFactor,
    int? intervalDays,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  }) async {
    if (!_isSignedIn(uid) || vocabularyId.isEmpty) {
      return Mastery.initial(vocabularyId);
    }
    return mastery.applyDelta(
      vocabularyId,
      uid: uid,
      levelDelta: levelDelta,
      repetitionDelta: repetitionDelta,
      easeFactor: easeFactor,
      intervalDays: intervalDays,
      lastReviewedAt: lastReviewedAt,
      nextReviewAt: nextReviewAt,
    );
  }

  @override
  Future<void> recordEvent(LearningEvent event, {String? uid}) async {
    if (!_isSignedIn(uid)) return;
    await learningEvents.append(event, uid: uid);
  }

  @override
  Stream<List<LearningEvent>> watchRecentEvents({
    int limit = 50,
    String? uid,
  }) {
    if (!_isSignedIn(uid)) {
      return Stream.value(const <LearningEvent>[]);
    }
    return learningEvents.watchRecent(limit: limit, uid: uid);
  }

  @override
  Stream<List<Mastery>> watchMastery({String? uid}) {
    if (!_isSignedIn(uid)) {
      return Stream.value(const <Mastery>[]);
    }
    return mastery.watchAll(uid: uid);
  }

  @override
  Future<void> onVocabularyAdded({
    required String vocabularyId,
    String? languageCode,
    String? surfaceForm,
    String? boundUid,
  }) async {
    final uid = boundUid ?? _currentUid;
    if (uid == null || vocabularyId.isEmpty) return;

    try {
      await initialiseMastery(vocabularyId, uid: uid);
    } catch (_) {
      // Independent of event write.
    }

    try {
      await recordEvent(
        LearningEvent(
          id: eventIdFor(
            type: LearningEventType.vocabularyAdded,
            vocabularyId: vocabularyId,
          ),
          type: LearningEventType.vocabularyAdded,
          vocabularyId: vocabularyId,
          payload: {
            if (languageCode != null) 'languageCode': languageCode,
            if (surfaceForm != null) 'surfaceForm': surfaceForm,
          },
        ),
        uid: uid,
      );
    } catch (_) {
      // Best-effort — Learn must never fail because progress write failed.
    }
  }

  @override
  Future<void> onVocabularyDeleted({
    required String vocabularyId,
    String? languageCode,
    String? boundUid,
  }) async {
    final uid = boundUid ?? _currentUid;
    if (uid == null || vocabularyId.isEmpty) return;
    try {
      await recordEvent(
        LearningEvent(
          id: eventIdFor(
            type: LearningEventType.vocabularyDeleted,
            vocabularyId: vocabularyId,
          ),
          type: LearningEventType.vocabularyDeleted,
          vocabularyId: vocabularyId,
          payload: {
            if (languageCode != null) 'languageCode': languageCode,
          },
        ),
        uid: uid,
      );
    } catch (_) {}
  }

  Future<int> _countVocabulary({String? uid}) async {
    final resolved = uid ?? _currentUid;
    if (resolved == null) return 0;

    // Prefer proposed dual-write vocabulary collection (account-scoped).
    try {
      final snap = await _firestore
          .collection('users')
          .doc(resolved)
          .collection('vocabulary')
          .get();
      final active = snap.docs
          .where((doc) => doc.data()['archived'] != true)
          .length;
      if (active > 0) return active;
    } catch (_) {}

    // Fallback: device language list + General (legacy live SoT).
    var vocabCount = 0;
    final collections = await vocabulary.listCollections();
    for (final collection in collections) {
      final code = collection.languageCode ?? collection.name;
      final items = await vocabulary.listForLanguage(code);
      vocabCount += items.length;
    }
    return vocabCount;
  }

  /// Lazy-initialise mastery for vocabulary still missing records.
  Future<void> _backfillMasteryIfNeeded({String? uid}) async {
    final resolved = uid ?? _currentUid;
    if (resolved == null) return;
    try {
      final existing = {
        for (final m in await mastery.listAll(uid: resolved)) m.vocabularyId,
      };
      final collections = await vocabulary.listCollections();
      for (final collection in collections) {
        final code = collection.languageCode ?? collection.name;
        final items = await vocabulary.listForLanguage(code);
        for (final item in items) {
          if (item.id.isEmpty || existing.contains(item.id)) continue;
          await initialiseMastery(item.id, uid: resolved);
          existing.add(item.id);
        }
      }
    } catch (_) {
      // Best-effort backfill only.
    }
  }

  @override
  Future<ProgressSummary> getSummary({String? uid}) async {
    if (!_isSignedIn(uid)) return ProgressSummary.empty;

    try {
      await _backfillMasteryIfNeeded(uid: uid);

      final vocabCount = await _countVocabulary(uid: uid);
      final masteryList = await mastery.listAll(uid: uid);
      var atZero = 0;
      var aboveZero = 0;
      for (final m in masteryList) {
        if (m.level <= 0) {
          atZero++;
        } else {
          aboveZero++;
        }
      }

      final events = await learningEvents.listRecent(limit: 50, uid: uid);

      return ProgressSummary(
        vocabularyCount: vocabCount,
        masteryCount: masteryList.length,
        learningAtZero: atZero,
        learningAboveZero: aboveZero,
        recentEventCount: events.length,
        signedIn: true,
      );
    } catch (_) {
      return ProgressSummary.signedInUnavailable;
    }
  }
}

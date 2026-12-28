import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/language/phrase_language_detect.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/legacy_phrase_vocabulary_repository.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/practice_language_preferences.dart';

/// Default Vocabulary Engine backed by the legacy phrase repository.
///
/// Reads/writes `users/{uid}/phrases` and `users/{uid}/{CODE}phrases`.
/// Optional dual-write to `users/{uid}/vocabulary/{id}` is handled inside
/// [LegacyPhraseVocabularyRepository] when enabled.
///
/// Phase 5: best-effort Progress Engine hooks on add / delete (learning events
/// + mastery init). Failures never break Learn; hooks are fire-and-forget.
class DefaultVocabularyEngine implements VocabularyEngine {
  factory DefaultVocabularyEngine({
    VocabularyRepository? repository,
    ProgressEngine? progressEngine,
    FirebaseAuth? auth,
    bool dualWriteProposedVocabulary = true,
  }) {
    final authInstance = auth ?? FirebaseAuth.instance;
    final repo = repository ??
        LegacyPhraseVocabularyRepository(
          dualWriteProposedVocabulary: dualWriteProposedVocabulary,
          auth: authInstance,
        );
    final progress = progressEngine ??
        DefaultProgressEngine(
          auth: authInstance,
          vocabulary: repo,
        );
    return DefaultVocabularyEngine._(
      auth: authInstance,
      repository: repo,
      progressEngine: progress,
    );
  }

  DefaultVocabularyEngine._({
    required FirebaseAuth auth,
    required this.repository,
    required this.progressEngine,
  }) : _auth = auth;

  final FirebaseAuth _auth;

  @override
  final VocabularyRepository repository;

  /// Progress hooks (mastery + learning events). Injectable for tests.
  final ProgressEngine progressEngine;

  void _scheduleProgress(Future<void> Function() work) {
    unawaited(
      Future(() async {
        try {
          await work();
        } catch (_) {
          // Progress must never change vocabulary operation outcome.
        }
      }),
    );
  }

  @override
  Stream<List<VocabularyItem>> watchLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) {
    return repository.watchForLanguage(
      languageCode,
      includeArchived: includeArchived,
    );
  }

  @override
  Future<VocabularyItem> addManual({
    required String surfaceForm,
    required String languageCode,
    String? phraseLanguageCode,
    String? gloss,
    String? glossLanguage,
    VocabularySource source = VocabularySource.manual,
  }) async {
    final trimmed = surfaceForm.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
          surfaceForm, 'surfaceForm', 'must not be empty');
    }

    final boundUid = _auth.currentUser?.uid;
    final collectionCode = languageCode.isEmpty ? 'General' : languageCode;
    final recorded = practiceLanguageCode(phraseLanguageCode) ??
        practiceLanguageCode(detectPhraseLanguage(trimmed)) ??
        practiceLanguageCode(collectionCode) ??
        'General';

    final draft = VocabularyItem(
      id: '',
      surfaceForm: trimmed,
      gloss: gloss?.trim().isEmpty == true ? null : gloss?.trim(),
      glossLanguage: glossLanguage,
      languageCode: recorded,
      recordedLanguageCode: recorded,
      assignedLanguageCode: practiceLanguageCode(recorded),
      source: source,
      createdAt: DateTime.now(),
      legacyCollection:
          collectionCode == 'General' ? 'phrases' : '${collectionCode}phrases',
    );

    final id = await repository.add(draft);
    final created = draft.copyWith(id: id);

    if (boundUid != null) {
      _scheduleProgress(
        () => progressEngine.onVocabularyAdded(
          vocabularyId: id,
          languageCode: created.languageCode,
          surfaceForm: created.surfaceForm,
          boundUid: boundUid,
        ),
      );
    }
    return created;
  }

  @override
  Future<VocabularyItem> updateItem(VocabularyItem item,
      {bool preserveCollection = false}) async {
    if (item.id.isEmpty) {
      throw ArgumentError.value(item.id, 'item.id', 'required for update');
    }
    final updated = item.copyWith(updatedAt: DateTime.now());
    await repository.update(updated, preserveCollection: preserveCollection);
    return updated;
  }

  @override
  Future<void> archive(String id, {String languageCode = 'General'}) {
    return repository.archive(id, languageCode: languageCode);
  }

  @override
  Future<void> delete(String id, {String languageCode = 'General'}) async {
    final boundUid = _auth.currentUser?.uid;
    await repository.delete(id, languageCode: languageCode);
    if (boundUid != null) {
      _scheduleProgress(
        () => progressEngine.onVocabularyDeleted(
          vocabularyId: id,
          languageCode: languageCode,
          boundUid: boundUid,
        ),
      );
    }
  }

  @override
  Future<VocabularyItem?> get(String id, {String languageCode = 'General'}) {
    return repository.getById(id, languageCode: languageCode);
  }

  @override
  Future<List<VocabularyItem>> search(
    String query, {
    String? languageCode,
  }) {
    return repository.search(query, languageCode: languageCode);
  }

  @override
  Future<VocabCollection> getCollection(String languageCode) {
    return repository.getCollection(languageCode);
  }

  @override
  Future<List<VocabCollection>> listCollections() {
    return repository.listCollections();
  }
}

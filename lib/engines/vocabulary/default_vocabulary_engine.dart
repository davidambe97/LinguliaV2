import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/legacy_phrase_vocabulary_repository.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

/// Default Vocabulary Engine backed by the legacy phrase repository.
///
/// Reads/writes `users/{uid}/phrases` and `users/{uid}/{CODE}phrases`.
/// Optional dual-write to `users/{uid}/vocabulary/{id}` is handled inside
/// [LegacyPhraseVocabularyRepository] when enabled.
///
/// Phase 5: best-effort Progress Engine hooks on add / delete (learning events
/// + mastery init). Failures never break Learn.
class DefaultVocabularyEngine implements VocabularyEngine {
  DefaultVocabularyEngine({
    VocabularyRepository? repository,
    ProgressEngine? progressEngine,
    bool dualWriteProposedVocabulary = true,
  })  : repository = repository ??
            LegacyPhraseVocabularyRepository(
              dualWriteProposedVocabulary: dualWriteProposedVocabulary,
            ),
        progressEngine = progressEngine ?? DefaultProgressEngine();

  @override
  final VocabularyRepository repository;

  /// Progress hooks (mastery + learning events). Injectable for tests.
  final ProgressEngine progressEngine;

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
    String? gloss,
    VocabularySource source = VocabularySource.manual,
  }) async {
    final trimmed = surfaceForm.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(surfaceForm, 'surfaceForm', 'must not be empty');
    }

    final draft = VocabularyItem(
      id: '',
      surfaceForm: trimmed,
      gloss: gloss?.trim().isEmpty == true ? null : gloss?.trim(),
      languageCode: languageCode.isEmpty ? 'General' : languageCode,
      source: source,
      createdAt: DateTime.now(),
      legacyCollection: languageCode == 'General' || languageCode.isEmpty
          ? 'phrases'
          : '${languageCode}phrases',
    );

    final id = await repository.add(draft);
    final created = draft.copyWith(id: id);
    await progressEngine.onVocabularyAdded(
      vocabularyId: id,
      languageCode: created.languageCode,
      surfaceForm: created.surfaceForm,
    );
    return created;
  }

  @override
  Future<VocabularyItem> updateItem(VocabularyItem item) async {
    if (item.id.isEmpty) {
      throw ArgumentError.value(item.id, 'item.id', 'required for update');
    }
    final updated = item.copyWith(updatedAt: DateTime.now());
    await repository.update(updated);
    return updated;
  }

  @override
  Future<void> archive(String id, {String languageCode = 'General'}) {
    return repository.archive(id, languageCode: languageCode);
  }

  @override
  Future<void> delete(String id, {String languageCode = 'General'}) async {
    await repository.delete(id, languageCode: languageCode);
    await progressEngine.onVocabularyDeleted(
      vocabularyId: id,
      languageCode: languageCode,
    );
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

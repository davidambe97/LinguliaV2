import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

/// Vocabulary Engine — dictionary source of truth (Phase 4).
///
/// Operations: Add / Update / Archive / Get / Search / GetCollection.
/// Persistence goes through [VocabularyRepository] (legacy phrase paths today).
abstract class VocabularyEngine {
  VocabularyRepository get repository;

  Stream<List<VocabularyItem>> watchLanguage(
    String languageCode, {
    bool includeArchived = false,
  });

  Future<VocabularyItem> addManual({
    required String surfaceForm,
    required String languageCode,
    String? phraseLanguageCode,
    String? gloss,
    String? glossLanguage,
    VocabularySource source = VocabularySource.manual,
  });

  Future<VocabularyItem> updateItem(VocabularyItem item,
      {bool preserveCollection = false});

  Future<void> archive(String id, {String languageCode = 'General'});

  /// Hard delete for product paths that already hard-delete (Home).
  Future<void> delete(String id, {String languageCode = 'General'});

  Future<VocabularyItem?> get(String id, {String languageCode = 'General'});

  Future<List<VocabularyItem>> search(
    String query, {
    String? languageCode,
  });

  Future<VocabCollection> getCollection(String languageCode);

  Future<List<VocabCollection>> listCollections();
}

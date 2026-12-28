import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// Vocabulary persistence contract (Vocabulary Engine consumes this).
///
/// Phase 4: implementations must keep legacy `phrases` / `{CODE}phrases`
/// readable and writable so existing user data continues to work.
abstract class VocabularyRepository {
  /// Streams items for a language list (`General` or language code).
  /// Archived items are excluded by default.
  Stream<List<VocabularyItem>> watchForLanguage(
    String languageCode, {
    bool includeArchived = false,
  });

  Future<List<VocabularyItem>> listForLanguage(
    String languageCode, {
    bool includeArchived = false,
  });

  Future<VocabularyItem?> getById(
    String id, {
    String languageCode = 'General',
  });

  /// Creates a new item; returns the generated document id.
  Future<String> add(VocabularyItem item);

  Future<void> update(VocabularyItem item, {bool preserveCollection = false});

  /// Soft-archive (sets `archived: true`). Prefer over hard delete when possible.
  Future<void> archive(String id, {String languageCode = 'General'});

  /// Hard delete — preserves today's Home swipe/delete semantics.
  Future<void> delete(String id, {String languageCode = 'General'});

  /// Case-insensitive substring search over surfaceForm / gloss / lemma.
  Future<List<VocabularyItem>> search(
    String query, {
    String? languageCode,
    bool includeArchived = false,
  });

  /// Resolves a language chip / list to a [VocabCollection] descriptor.
  Future<VocabCollection> getCollection(String languageCode);

  /// Known language lists for the signed-in user (prefs + General).
  Future<List<VocabCollection>> listCollections();
}

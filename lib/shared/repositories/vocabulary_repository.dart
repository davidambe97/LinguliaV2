import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// Vocabulary persistence contract (Vocabulary Engine consumes this).
abstract class VocabularyRepository {
  /// Streams items for a language list (`General` or language code).
  Stream<List<VocabularyItem>> watchForLanguage(String languageCode);

  Future<List<VocabularyItem>> listForLanguage(String languageCode);

  Future<VocabularyItem?> getById(String id, {String languageCode = 'General'});

  Future<String> add(VocabularyItem item);

  Future<void> update(VocabularyItem item);

  Future<void> delete(String id, {String languageCode = 'General'});
}

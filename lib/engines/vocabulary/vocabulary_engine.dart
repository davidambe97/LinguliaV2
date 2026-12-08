import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

/// Vocabulary Engine interface (Phase 4 implements behavior).
abstract class VocabularyEngine {
  VocabularyRepository get repository;

  Stream<List<VocabularyItem>> watchLanguage(String languageCode);

  Future<VocabularyItem> addManual({
    required String surfaceForm,
    required String languageCode,
    String? gloss,
  });
}

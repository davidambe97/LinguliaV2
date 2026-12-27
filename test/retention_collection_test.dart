import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/mastery_repository.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/session/session_store.dart';

class _User extends Fake implements User {}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User get currentUser => _User();
}

class _Progress extends Fake implements ProgressEngine {}

class _Mastery extends Fake implements MasteryRepository {
  @override
  Future<List<Mastery>> listAll({String? uid}) async => [];
}

class _Vocabulary extends Fake implements VocabularyEngine {
  @override
  final repository = _VocabularyRepository();

  @override
  Future<List<VocabCollection>> listCollections() async => [
        VocabCollection.general(),
        VocabCollection.fromLanguageCode('ES'),
        VocabCollection.fromLanguageCode('ZH'),
      ];
}

class _VocabularyRepository extends Fake implements VocabularyRepository {
  @override
  Future<List<VocabularyItem>> listForLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) async =>
      switch (languageCode) {
        'General' => const [
            VocabularyItem(
              id: 'legacy-en',
              surfaceForm: 'Welcome!',
              gloss: 'Greeting',
              languageCode: 'en',
            ),
            VocabularyItem(
              id: 'legacy-es',
              surfaceForm: 'Perro',
              gloss: 'Dog',
              languageCode: 'ES',
            ),
          ],
        'ES' => const [
            VocabularyItem(
              id: 'saved-es',
              surfaceForm: 'Hello',
              gloss: 'Greeting saved in Spanish',
              languageCode: 'EN',
            ),
          ],
        _ => const [],
      };
}

void main() {
  late DefaultRetentionEngine engine;
  setUp(() {
    final auth = _Auth();
    engine = DefaultRetentionEngine(
      auth: auth,
      progressEngine: _Progress(),
      vocabularyEngine: _Vocabulary(),
      mastery: _Mastery(),
      sessionStore: SharedPreferencesSessionStore(auth: auth),
      configStore: RetentionConfigStore(auth: auth),
    );
  });

  Future<Iterable<String>> due(String code) async => (await engine
          .getDueVocabulary(config: RetentionConfig(collectionKey: code)))
      .map((item) => item.id);

  test('inferred English can be reviewed and excludes Spanish storage',
      () async {
    expect(await due('EN'), ['legacy-en']);
    expect(await due('ES'), unorderedEquals(['legacy-es', 'saved-es']));
    expect(await due('ZH'), isEmpty);
  });

  test('General and All preserve existing eligibility without duplication',
      () async {
    expect(await due('General'), unorderedEquals(['legacy-en', 'legacy-es']));
    expect(await due(RetentionConfig.allCollectionsKey),
        unorderedEquals(['legacy-en', 'legacy-es', 'saved-es']));
  });
}

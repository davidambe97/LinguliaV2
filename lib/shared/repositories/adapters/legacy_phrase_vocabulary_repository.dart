import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/core/config/firestore_paths.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

/// Adapts legacy `phrases` / `{CODE}phrases` collections to [VocabularyRepository].
///
/// Home continues to work against these paths; no data migration in Phase 2.
class LegacyPhraseVocabularyRepository implements VocabularyRepository {
  LegacyPhraseVocabularyRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('LegacyPhraseVocabularyRepository requires a signed-in user');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> _collection(String languageCode) {
    final name = FirestorePaths.legacyCollectionName(languageCode);
    return _firestore.collection('users').doc(_uid).collection(name);
  }

  @override
  Stream<List<VocabularyItem>> watchForLanguage(String languageCode) {
    return _collection(languageCode).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return VocabularyItem.fromLegacyPhrase(
          doc.id,
          doc.data(),
          languageCode: languageCode,
          legacyCollection: FirestorePaths.legacyCollectionName(languageCode),
        );
      }).toList();
    });
  }

  @override
  Future<List<VocabularyItem>> listForLanguage(String languageCode) async {
    final snapshot = await _collection(languageCode).get();
    return snapshot.docs.map((doc) {
      return VocabularyItem.fromLegacyPhrase(
        doc.id,
        doc.data(),
        languageCode: languageCode,
        legacyCollection: FirestorePaths.legacyCollectionName(languageCode),
      );
    }).toList();
  }

  @override
  Future<VocabularyItem?> getById(
    String id, {
    String languageCode = 'General',
  }) async {
    final doc = await _collection(languageCode).doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return VocabularyItem.fromLegacyPhrase(
      doc.id,
      doc.data()!,
      languageCode: languageCode,
      legacyCollection: FirestorePaths.legacyCollectionName(languageCode),
    );
  }

  @override
  Future<String> add(VocabularyItem item) async {
    final ref = _collection(item.languageCode).doc();
    await ref.set(item.toLegacyPhraseFirestore());
    return ref.id;
  }

  @override
  Future<void> update(VocabularyItem item) {
    return _collection(item.languageCode)
        .doc(item.id)
        .set(item.toLegacyPhraseFirestore(), SetOptions(merge: true));
  }

  @override
  Future<void> delete(String id, {String languageCode = 'General'}) {
    return _collection(languageCode).doc(id).delete();
  }

  /// Exposes the raw Firestore collection Home already used (General list).
  CollectionReference phrasesCollectionForCurrentUser() {
    return _firestore
        .collection('users')
        .doc(_uid)
        .collection(FirestorePaths.legacyCollectionName('General'));
  }

  CollectionReference languagePhrasesCollection(String languageCode) {
    return _collection(languageCode);
  }
}

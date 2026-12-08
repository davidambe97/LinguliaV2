import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/core/config/firestore_paths.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';

/// Adapts legacy `phrases` / `{CODE}phrases` collections to [VocabularyRepository].
///
/// Home / Learn continue to work against these paths. When
/// [dualWriteProposedVocabulary] is true, writes are also mirrored (best-effort)
/// to `users/{uid}/vocabulary/{id}` using the same document id — additive only.
class LegacyPhraseVocabularyRepository implements VocabularyRepository {
  LegacyPhraseVocabularyRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    this.dualWriteProposedVocabulary = true,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Additive dual-write to proposed vocabulary path. Failures are swallowed
  /// so legacy SoT never breaks.
  final bool dualWriteProposedVocabulary;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'LegacyPhraseVocabularyRepository requires a signed-in user',
      );
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> _collection(String languageCode) {
    final name = FirestorePaths.legacyCollectionName(languageCode);
    return _firestore.collection('users').doc(_uid).collection(name);
  }

  CollectionReference<Map<String, dynamic>> get _proposedVocabulary {
    return _firestore
        .collection('users')
        .doc(_uid)
        .collection('vocabulary');
  }

  VocabularyItem _fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    String languageCode,
  ) {
    return VocabularyItem.fromLegacyPhrase(
      doc.id,
      doc.data(),
      languageCode: languageCode,
      legacyCollection: FirestorePaths.legacyCollectionName(languageCode),
    );
  }

  VocabularyItem _fromDocSnap(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String languageCode,
  ) {
    return VocabularyItem.fromLegacyPhrase(
      doc.id,
      doc.data()!,
      languageCode: languageCode,
      legacyCollection: FirestorePaths.legacyCollectionName(languageCode),
    );
  }

  bool _isArchived(Map<String, dynamic> data) => data['archived'] == true;

  List<VocabularyItem> _mapDocs(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String languageCode, {
    required bool includeArchived,
  }) {
    return snapshot.docs
        .where((doc) => includeArchived || !_isArchived(doc.data()))
        .map((doc) => _fromDoc(doc, languageCode))
        .toList();
  }

  Future<void> _dualWriteSet(VocabularyItem item, String id) async {
    if (!dualWriteProposedVocabulary) return;
    try {
      final payload = item.copyWith(id: id).toProposedFirestore();
      payload['legacyCollection'] =
          FirestorePaths.legacyCollectionName(item.languageCode);
      payload['legacyId'] = id;
      await _proposedVocabulary.doc(id).set(payload, SetOptions(merge: true));
    } catch (_) {
      // Best-effort only — legacy path remains source of truth for UI.
    }
  }

  Future<void> _dualWriteArchive(String id) async {
    if (!dualWriteProposedVocabulary) return;
    try {
      await _proposedVocabulary.doc(id).set(
        {
          'archived': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  Future<void> _dualWriteDelete(String id) async {
    if (!dualWriteProposedVocabulary) return;
    try {
      await _proposedVocabulary.doc(id).delete();
    } catch (_) {}
  }

  @override
  Stream<List<VocabularyItem>> watchForLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) {
    return _collection(languageCode).snapshots().map((snapshot) {
      return _mapDocs(
        snapshot,
        languageCode,
        includeArchived: includeArchived,
      );
    });
  }

  @override
  Future<List<VocabularyItem>> listForLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) async {
    final snapshot = await _collection(languageCode).get();
    return _mapDocs(
      snapshot,
      languageCode,
      includeArchived: includeArchived,
    );
  }

  @override
  Future<VocabularyItem?> getById(
    String id, {
    String languageCode = 'General',
  }) async {
    final doc = await _collection(languageCode).doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return _fromDocSnap(doc, languageCode);
  }

  @override
  Future<String> add(VocabularyItem item) async {
    final ref = _collection(item.languageCode).doc();
    await ref.set(item.toLegacyPhraseFirestore(includeArchivedFlag: true));
    await _dualWriteSet(item, ref.id);
    return ref.id;
  }

  @override
  Future<void> update(VocabularyItem item) async {
    await _collection(item.languageCode).doc(item.id).set(
          item.toLegacyPhraseFirestore(),
          SetOptions(merge: true),
        );
    await _dualWriteSet(item, item.id);
  }

  @override
  Future<void> archive(String id, {String languageCode = 'General'}) async {
    await _collection(languageCode).doc(id).set(
      {
        'archived': true,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await _dualWriteArchive(id);
  }

  @override
  Future<void> delete(String id, {String languageCode = 'General'}) async {
    await _collection(languageCode).doc(id).delete();
    await _dualWriteDelete(id);
  }

  @override
  Future<List<VocabularyItem>> search(
    String query, {
    String? languageCode,
    bool includeArchived = false,
  }) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) {
      if (languageCode != null) {
        return listForLanguage(
          languageCode,
          includeArchived: includeArchived,
        );
      }
      return const [];
    }

    final codes = languageCode != null
        ? <String>[languageCode]
        : (await listCollections())
            .map((c) => c.languageCode ?? c.name)
            .toList();

    final results = <VocabularyItem>[];
    for (final code in codes) {
      final items = await listForLanguage(
        code,
        includeArchived: includeArchived,
      );
      for (final item in items) {
        final hay = [
          item.surfaceForm,
          item.gloss ?? '',
          item.lemma ?? '',
        ].join(' ').toLowerCase();
        if (hay.contains(needle)) {
          results.add(item);
        }
      }
    }
    return results;
  }

  @override
  Future<VocabCollection> getCollection(String languageCode) async {
    if (languageCode == 'General' || languageCode.isEmpty) {
      return VocabCollection.general();
    }
    return VocabCollection.fromLanguageCode(languageCode);
  }

  @override
  Future<List<VocabCollection>> listCollections() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('languageList');
    final codes = (saved == null || saved.isEmpty)
        ? <String>['General']
        : List<String>.from(saved);
    if (!codes.contains('General')) {
      codes.insert(0, 'General');
    }
    return Future.wait(codes.map(getCollection));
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

  /// Raw snapshot stream for UIs that still bind to [QuerySnapshot].
  Stream<QuerySnapshot> snapshotsForLanguage(String languageCode) {
    return _collection(languageCode).snapshots();
  }
}

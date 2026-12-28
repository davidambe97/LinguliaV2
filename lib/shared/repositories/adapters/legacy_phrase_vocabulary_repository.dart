import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:LingoMate/core/config/firestore_paths.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/vocabulary_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Adapts legacy `phrases` / `{CODE}phrases` collections to [VocabularyRepository].
///
/// Home / Learn continue to work against these paths. When
/// [dualWriteProposedVocabulary] is true, writes are also mirrored (best-effort,
/// non-blocking) to `users/{uid}/vocabulary/{id}` using the same document id.
class LegacyPhraseVocabularyRepository implements VocabularyRepository {
  LegacyPhraseVocabularyRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    this.dualWriteProposedVocabulary = true,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Additive dual-write to proposed vocabulary path. Failures are logged and
  /// swallowed so legacy SoT never breaks.
  final bool dualWriteProposedVocabulary;

  /// Soft cap for cross-language search scans (Phase 4; no UI yet).
  static const int searchScanLimit = 200;

  String _requireUid() {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'LegacyPhraseVocabularyRepository requires a signed-in user',
      );
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> _collectionFor(
    String uid,
    String languageCode,
  ) {
    final name = FirestorePaths.legacyCollectionName(languageCode);
    return _firestore.collection('users').doc(uid).collection(name);
  }

  CollectionReference<Map<String, dynamic>> _proposedVocabularyFor(String uid) {
    return _firestore.collection('users').doc(uid).collection('vocabulary');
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

  void _logMirrorFailure(String op, Object error) {
    debugPrint('Vocabulary dual-write $op failed (non-fatal): $error');
  }

  Future<void> _dualWriteSet(
    String uid,
    VocabularyItem item,
    String id, {
    bool clearGloss = false,
    bool clearLemma = false,
  }) async {
    if (!dualWriteProposedVocabulary) return;
    try {
      final payload = item.copyWith(id: id).toProposedFirestore(
            clearGloss: clearGloss,
            clearLemma: clearLemma,
          );
      payload['legacyCollection'] ??=
          FirestorePaths.legacyCollectionName(item.languageCode);
      payload['legacyId'] = id;
      await _proposedVocabularyFor(uid)
          .doc(id)
          .set(payload, SetOptions(merge: true));
    } catch (e) {
      _logMirrorFailure('set', e);
    }
  }

  Future<void> _dualWriteArchive(
    String uid,
    String id, {
    VocabularyItem? item,
  }) async {
    if (!dualWriteProposedVocabulary) return;
    try {
      final ref = _proposedVocabularyFor(uid).doc(id);
      final existing = await ref.get();
      if (!existing.exists) {
        // Avoid creating a malformed mirror; only archive if we can seed first.
        if (item == null) return;
        await _dualWriteSet(uid, item, id);
      }
      await ref.set(
        {
          'archived': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      _logMirrorFailure('archive', e);
    }
  }

  Future<void> _dualWriteDelete(String uid, String id) async {
    if (!dualWriteProposedVocabulary) return;
    try {
      await _proposedVocabularyFor(uid).doc(id).delete();
    } catch (e) {
      _logMirrorFailure('delete', e);
    }
  }

  @override
  Stream<List<VocabularyItem>> watchForLanguage(
    String languageCode, {
    bool includeArchived = false,
  }) {
    final uid = _requireUid();
    return _collectionFor(uid, languageCode).snapshots().map((snapshot) {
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
    final uid = _requireUid();
    final snapshot = await _collectionFor(uid, languageCode).get();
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
    final uid = _requireUid();
    final doc = await _collectionFor(uid, languageCode).doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return _fromDocSnap(doc, languageCode);
  }

  @override
  Future<String> add(VocabularyItem item) async {
    final uid = _requireUid();
    final ref = item.legacyCollection == null
        ? _collectionFor(uid, item.languageCode).doc()
        : _firestore
            .collection('users')
            .doc(uid)
            .collection(item.legacyCollection!)
            .doc();
    await ref.set(item.toLegacyPhraseFirestore(includeArchivedFlag: true));
    // Non-blocking mirror — legacy write already succeeded.
    unawaited(_dualWriteSet(uid, item, ref.id));
    return ref.id;
  }

  @override
  Future<void> update(VocabularyItem item,
      {bool preserveCollection = false}) async {
    final uid = _requireUid();
    final clearGloss = item.gloss == null;
    final clearLemma = item.lemma == null;
    final payload = item.toLegacyPhraseFirestore(
      forUpdate: true,
      clearGloss: clearGloss,
      clearLemma: clearLemma,
    );

    final oldCollection = item.legacyCollection;
    final newCollection = preserveCollection && oldCollection != null
        ? oldCollection
        : FirestorePaths.legacyCollectionName(item.languageCode);
    final ref = _firestore
        .collection('users')
        .doc(uid)
        .collection(newCollection)
        .doc(item.id);
    final moving = oldCollection != null &&
        oldCollection.isNotEmpty &&
        oldCollection != newCollection;

    if (moving) {
      // Document lives in the old language collection — write to the new
      // path then delete the old one so it does not appear in both lists.
      await ref.set(payload, SetOptions(merge: true));
      try {
        await _firestore
            .collection('users')
            .doc(uid)
            .collection(oldCollection)
            .doc(item.id)
            .delete();
      } catch (e) {
        debugPrint('Failed to remove old-language doc during move: $e');
      }
    } else {
      // Fail if the document was deleted — do not recreate via set(merge).
      await ref.update(payload);
    }

    unawaited(
      _dualWriteSet(
        uid,
        item.copyWith(legacyCollection: newCollection),
        item.id,
        clearGloss: clearGloss,
        clearLemma: clearLemma,
      ),
    );
  }

  @override
  Future<void> archive(String id, {String languageCode = 'General'}) async {
    final uid = _requireUid();
    final ref = _collectionFor(uid, languageCode).doc(id);
    final snap = await ref.get();
    final item = (snap.exists && snap.data() != null)
        ? _fromDocSnap(snap, languageCode)
        : null;

    await ref.set(
      {
        'archived': true,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    unawaited(_dualWriteArchive(uid, id, item: item));
  }

  @override
  Future<void> delete(String id, {String languageCode = 'General'}) async {
    final uid = _requireUid();
    await _collectionFor(uid, languageCode).doc(id).delete();
    unawaited(_dualWriteDelete(uid, id));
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
        : await LanguageCollectionStore.readCodes(includeRemoved: true);

    final results = <VocabularyItem>[];
    for (final code in codes) {
      if (results.length >= searchScanLimit) break;
      final items = await listForLanguage(
        code,
        includeArchived: includeArchived,
      );
      for (final item in items) {
        if (results.length >= searchScanLimit) break;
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
    _requireUid();
    final codes = await LanguageCollectionStore.readCodes();
    return Future.wait(codes.map(getCollection));
  }

  /// Exposes the raw Firestore collection Home already used (General list).
  CollectionReference phrasesCollectionForCurrentUser() {
    return _collectionFor(_requireUid(), 'General');
  }

  CollectionReference languagePhrasesCollection(String languageCode) {
    return _collectionFor(_requireUid(), languageCode);
  }

  /// Raw snapshot stream for UIs that still bind to [QuerySnapshot].
  Stream<QuerySnapshot> snapshotsForLanguage(String languageCode) {
    return _collectionFor(_requireUid(), languageCode).snapshots();
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/repositories/mastery_repository.dart';

/// Firestore adapter for `users/{uid}/mastery/{wordId}`.
///
/// Document ids match vocabulary / legacy phrase ids so dual-write stays
/// aligned with Phase 4 vocabulary dual-write.
class FirestoreMasteryRepository implements MasteryRepository {
  FirestoreMasteryRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'FirestoreMasteryRepository requires a signed-in user',
      );
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _collection {
    return _firestore.collection('users').doc(_uid).collection('mastery');
  }

  @override
  Future<Mastery?> get(String wordId) async {
    final snap = await _collection.doc(wordId).get();
    if (!snap.exists) return null;
    return Mastery.fromFirestore(snap.id, snap.data());
  }

  @override
  Future<void> upsert(Mastery mastery) async {
    await _collection.doc(mastery.vocabularyId).set(
          mastery.toFirestore(),
          SetOptions(merge: true),
        );
  }

  @override
  Future<void> delete(String wordId) async {
    await _collection.doc(wordId).delete();
  }

  @override
  Stream<List<Mastery>> watchAll() {
    return _collection.snapshots().map(
          (snap) => snap.docs
              .map((doc) => Mastery.fromFirestore(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<List<Mastery>> listAll() async {
    final snap = await _collection.get();
    return snap.docs
        .map((doc) => Mastery.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<int> count() async {
    final snap = await _collection.get();
    return snap.docs.length;
  }
}

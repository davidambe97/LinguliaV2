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

  String _resolveUid(String? uid) {
    final resolved = uid ?? _auth.currentUser?.uid;
    if (resolved == null || resolved.isEmpty) {
      throw StateError(
        'FirestoreMasteryRepository requires a signed-in user',
      );
    }
    return resolved;
  }

  CollectionReference<Map<String, dynamic>> _collection(String? uid) {
    return _firestore
        .collection('users')
        .doc(_resolveUid(uid))
        .collection('mastery');
  }

  @override
  Future<Mastery?> get(String wordId, {String? uid}) async {
    final snap = await _collection(uid).doc(wordId).get();
    if (!snap.exists) return null;
    return Mastery.fromFirestore(snap.id, snap.data());
  }

  @override
  Future<void> upsert(Mastery mastery, {String? uid}) async {
    await _collection(uid).doc(mastery.vocabularyId).set(
          mastery.toFirestore(),
          SetOptions(merge: true),
        );
  }

  @override
  Future<Mastery> applyDelta(
    String wordId, {
    String? uid,
    int levelDelta = 0,
    int repetitionDelta = 0,
    double? easeFactor,
    int? intervalDays,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  }) async {
    final ref = _collection(uid).doc(wordId);
    return _firestore.runTransaction((txn) async {
      final snap = await txn.get(ref);
      final current = Mastery.fromFirestore(wordId, snap.data());
      final updated = current.copyWith(
        level: (current.level + levelDelta).clamp(0, 10).toInt(),
        repetitions:
            (current.repetitions + repetitionDelta).clamp(0, 9999).toInt(),
        easeFactor: easeFactor ?? current.easeFactor,
        intervalDays: intervalDays ?? current.intervalDays,
        lastReviewedAt: lastReviewedAt ?? current.lastReviewedAt,
        nextReviewAt: nextReviewAt ?? current.nextReviewAt,
      );
      txn.set(ref, updated.toFirestore(), SetOptions(merge: true));
      return updated;
    });
  }

  @override
  Future<void> delete(String wordId, {String? uid}) async {
    await _collection(uid).doc(wordId).delete();
  }

  @override
  Stream<List<Mastery>> watchAll({String? uid}) {
    return _collection(uid).snapshots().map(
          (snap) => snap.docs
              .map((doc) => Mastery.fromFirestore(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<List<Mastery>> listAll({String? uid}) async {
    final snap = await _collection(uid).get();
    return snap.docs
        .map((doc) => Mastery.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<int> count({String? uid}) async {
    final snap = await _collection(uid).get();
    return snap.docs.length;
  }
}

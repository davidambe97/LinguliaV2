import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/repositories/learning_event_repository.dart';

/// Firestore adapter for `users/{uid}/learning_events/{eventId}`.
class FirestoreLearningEventRepository implements LearningEventRepository {
  FirestoreLearningEventRepository({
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
        'FirestoreLearningEventRepository requires a signed-in user',
      );
    }
    return resolved;
  }

  CollectionReference<Map<String, dynamic>> _collection(String? uid) {
    return _firestore
        .collection('users')
        .doc(_resolveUid(uid))
        .collection('learning_events');
  }

  @override
  Future<String> append(LearningEvent event, {String? uid}) async {
    final col = _collection(uid);
    final ref = event.id.isEmpty ? col.doc() : col.doc(event.id);
    // Omit client createdAt so Firestore serverTimestamp orders reliably.
    final payload = LearningEvent(
      id: ref.id,
      type: event.type,
      vocabularyId: event.vocabularyId,
      sessionId: event.sessionId,
      payload: event.payload,
      createdAt: null,
    ).toFirestore();
    await ref.set(payload, SetOptions(merge: true));
    return ref.id;
  }

  @override
  Future<LearningEvent?> getById(String eventId, {String? uid}) async {
    final snap = await _collection(uid).doc(eventId).get();
    if (!snap.exists || snap.data() == null) return null;
    return LearningEvent.fromFirestore(snap.id, snap.data()!);
  }

  @override
  Stream<List<LearningEvent>> watchRecent({int limit = 50, String? uid}) {
    return _collection(uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => LearningEvent.fromFirestore(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<List<LearningEvent>> listRecent({int limit = 50, String? uid}) async {
    final snap = await _collection(uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snap.docs
        .map((doc) => LearningEvent.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<int> countApprox({int limit = 500, String? uid}) async {
    final snap = await _collection(uid).limit(limit).get();
    return snap.docs.length;
  }
}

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

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'FirestoreLearningEventRepository requires a signed-in user',
      );
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _collection {
    return _firestore
        .collection('users')
        .doc(_uid)
        .collection('learning_events');
  }

  @override
  Future<String> append(LearningEvent event) async {
    final ref = event.id.isEmpty ? _collection.doc() : _collection.doc(event.id);
    final toWrite = LearningEvent(
      id: ref.id,
      type: event.type,
      vocabularyId: event.vocabularyId,
      sessionId: event.sessionId,
      payload: event.payload,
      createdAt: event.createdAt ?? DateTime.now(),
    );
    await ref.set(toWrite.toFirestore(), SetOptions(merge: true));
    return ref.id;
  }

  @override
  Future<LearningEvent?> getById(String eventId) async {
    final snap = await _collection.doc(eventId).get();
    if (!snap.exists || snap.data() == null) return null;
    return LearningEvent.fromFirestore(snap.id, snap.data()!);
  }

  @override
  Stream<List<LearningEvent>> watchRecent({int limit = 50}) {
    return _collection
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
  Future<List<LearningEvent>> listRecent({int limit = 50}) async {
    final snap = await _collection
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snap.docs
        .map((doc) => LearningEvent.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<int> countApprox({int limit = 500}) async {
    final snap = await _collection.limit(limit).get();
    return snap.docs.length;
  }
}

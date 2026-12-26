/*
import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<String>> getPhrases(String userID) async {
    try {
      final snapshot = await _firestore.collection('users/$userID/phrases').get();
      return snapshot.docs.map((doc) => doc['phrase'] as String).toList();
    } catch (e) {
      print("Error fetching phrases: $e");
      return [];
    }
  }
}
*/

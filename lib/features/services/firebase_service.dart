import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseService {
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<String>> getPhrases(String userID) async {
    try {
      final snapshot = await _firestore.collection('users/$userID/phrases').get();
      return snapshot.docs
          .where((doc) => doc.data()['archived'] != true)
          .map((doc) => doc['phrase'] as String)
          .where((phrase) => phrase.trim().isNotEmpty)
          .toList();
    } catch (e) {
      print("Error fetching phrases: $e");
      return [];
    }
  }
  // Initialize FCM
  Future<void> initializeFCM(String userId) async {
    // Request permissions (necessary for iOS and Android 13+)
    await _firebaseMessaging.requestPermission();

    // Get the initial FCM token
    String? token = await _firebaseMessaging.getToken();
    if (token != null) {
      print("FCM Token: $token");
      await _saveTokenToDatabase(userId, token);
    }

    // Listen for token refresh
    _firebaseMessaging.onTokenRefresh.listen((newToken) async {
      print("New FCM Token: $newToken");
      await _saveTokenToDatabase(userId, newToken);
    });
  }

  // Save the token to Firestore or another backend
  Future<void> _saveTokenToDatabase(String userId, String token) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .update({'fcmToken': token});
      print("FCM token saved to Firestore for user $userId");
    } catch (e) {
      print("Error saving FCM token: $e");
    }
  }
}

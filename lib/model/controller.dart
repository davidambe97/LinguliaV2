// import 'package:LingoMate/features/services/firebase_service.dart';
// import 'package:LingoMate/features/services/notification_service.dart';
//
// class PhraseNotifier {
//   final FirebaseService _firestoreService;
//   final NotificationService _notificationService;
//
//   PhraseNotifier(this._firestoreService, this._notificationService);
//
//   Future<void> sendRandomPhrase(String userID) async {
//     final phrases = await _firestoreService.getPhrases(userID);
//     if (phrases.isNotEmpty) {
//       final randomPhrase = (phrases..shuffle()).first;
//       await _notificationService.showNotification(randomPhrase);
//     }
//   }
// }

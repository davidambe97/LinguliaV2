/*
import 'package:workmanager/workmanager.dart';

import 'fireStoreService.dart';
import 'firebaseService.dart';
import 'notificationService.dart';

class SchedulerService {
  void initialize() {
    Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: true,
    );
  }

  void scheduleDailyTask(String userID) {
    Workmanager().registerPeriodicTask(
      "dailyPhraseTask",
      "fetchAndNotifyPhrase",
      inputData: {'userID': userID},
      frequency: const Duration(hours: 24),
    );
  }
}

void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    switch (task) {
      case "fetchAndNotifyPhrase":
      // Fetch phrase and notify
        final firebaseService = FirebaseService();
        final notificationService = NotificationService();

        // Replace with the actual userID dynamically if possible
        const userID = "your-user-id";
        final phrases = await firebaseService.getPhrases(userID);

        if (phrases.isNotEmpty) {
          final randomPhrase = (phrases..shuffle()).first;
          await notificationService.showNotification(randomPhrase);
        }
        break;
    }
    return Future.value(true);
  });
}
*/

/*
import 'package:workmanager/workmanager.dart';

import 'package:LingoMate/features/services/notification_service.dart';

void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    // This is the background task.
    await NotificationService().enableNotifications();
    return Future.value(true);
  });
}

void setupBackgroundTask() {
  Workmanager().registerPeriodicTask(
    'id_unique',  // Task ID
    'simpleTask', // Task name
    frequency: Duration(hours: 1), // Periodic execution time
    initialDelay: Duration(seconds: 10), // Delay before first execution
  );
}

*/


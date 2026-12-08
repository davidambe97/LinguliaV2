/*
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:LingoMate/features/services/local_notifications.dart';

class ScheduleNotifications extends StatefulWidget {
  static const id = "ScheduleNotifications";

  @override
  _ScheduleNotificationsState createState() => _ScheduleNotificationsState();
}

class _ScheduleNotificationsState extends State<ScheduleNotifications> {
  bool isEnabled = false; // State for the switch

  @override
  void initState() {
    super.initState();
    _loadNotificationsState(); // Load the saved state on initial load
  }

  // Load the saved notifications state from SharedPreferences
  Future<void> _loadNotificationsState() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isEnabled = prefs.getBool('notifications_enabled') ?? false;
    });
  }

  // Enable notifications
  Future<void> enableNotifications() async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User is not logged in')),
      );
      return;
    }

    String userId = user.uid; // Get the userId (UID)
    String phrase = (await fetchUserPhrases(userId)).first ?? 'No phrase available';

    // Show immediate notification
    await LocalNotifications.showSimpleNotification(
      title: "Your Daily Phrase",
      body: "Remember: $phrase",
      payload: phrase,
    );

    // Show confirmation
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notifications Enabled!')),
    );

    // Save state to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('notifications_enabled', true);

    await Future.delayed(const Duration(seconds: 2));
    if (context.mounted) {
      Navigator.pop(context);
    }
    // Trigger sendUserNotifications to send notifications at random times
    sendUserNotifications(userId);
  }

  // Method to send notifications at random intervals
*/
/*
  Future<void> sendUserNotifications(String userId) async {
    // Fetch user phrases
    final phrases = await fetchUserPhrases(userId);

    if (phrases.isEmpty) return;

    // Loop through the phrases and send notifications at random intervals
    for (final phrase in phrases) {
      // Generate a random delay between notifications (e.g., between 1 minute and 5 minutes)
      int randomDelay = (1 + (5 - 1) * (DateTime.now().millisecondsSinceEpoch % 100) / 100).toInt() * 60;

      // Schedule the notification
      await Future.delayed(Duration(seconds: randomDelay), () async {
        await LocalNotifications.showPeriodicNotifications(
          title: "Your Daily Phrase",
          body: "Remember: $phrase",
          payload: phrase,
        );
      });

      // Optional: If you want to add a slight delay between sending notifications
      await Future.delayed(const Duration(seconds: 1));
    }
  }
*//*


*/
/*
  Future<void> sendUserNotifications(String userId) async {
    // Fetch user phrases
    final phrases = await fetchUserPhrases(userId);

    if (phrases.isEmpty) return;

    // Loop through the phrases and send notifications at fixed intervals
    for (final phrase in phrases) {
      // Use a fixed delay of 1 minute (60 seconds)
      int fixedDelay = 60; // 60 seconds = 1 minute

      // Schedule the notification
      await Future.delayed(Duration(seconds: fixedDelay), () async {
        await LocalNotifications.showPeriodicNotifications(
          title: "Your Daily Phrase",
          body: "Remember: $phrase",
          payload: phrase,
        );
      });

      // Optional: If you want to add a slight delay between sending notifications
      await Future.delayed(const Duration(seconds: 5));
    }
  }
*//*
 //Uncomment for notifications every minute
*/
/*
  Future<void> sendUserNotifications(String userId) async {
    // Fetch user phrases
    final phrases = await fetchUserPhrases(userId);

    if (phrases.isEmpty) return;

    // Limit the number of notifications to 5 per batch
    const batchSize = 5;

    // Loop through the phrases in batches and send notifications at fixed intervals
    for (int i = 0; i < phrases.length; i += batchSize) {
      final batch = phrases.sublist(i, (i + batchSize) > phrases.length ? phrases.length : (i + batchSize));

      // Send notifications for the batch with a fixed delay (e.g., 1 minute apart)
      for (final phrase in batch) {
        await LocalNotifications.showPeriodicNotifications(
          title: "Your Daily Phrase",
          body: "Remember: $phrase",
          payload: phrase,
        );

        // Optional: Add a delay between notifications in the batch
        await Future.delayed(const Duration(seconds: 60)); // 1-minute interval
      }

      // Wait a bit before sending the next batch to avoid overloading the system
      await Future.delayed(const Duration(seconds: 300)); // 5-minute delay between batches
    }
  }
*//*



  Future<void> sendUserNotifications(String userId) async {
    // Fetch user phrases
    final phrases = await fetchUserPhrases(userId);

    if (phrases.isEmpty) return;

    // Randomly select a phrase for each notification
    final random = Random();

    for (int i = 0; i < phrases.length; i++) {
      final phrase = phrases[random.nextInt(phrases.length)];

      // Schedule the notification
      await LocalNotifications.showPeriodicNotifications(
        title: "Your Daily Phrase",
        body: "Remember: $phrase",
        payload: phrase,
      );
      // Optional: Add a delay between notifications in the batch
      await Future.delayed(const Duration(seconds: 60)); // 1-minute interval
    }

    // Wait a bit before sending the next batch to avoid overloading the system
    await Future.delayed(const Duration(minutes: 5)); // 5-minute delay between batches
  }


//Notifications every 5minutes


  // Disable notifications
  Future<void> disableNotifications() async {
    await LocalNotifications.cancelAll(); // Cancel all notifications
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All Notifications Canceled!')),
    );

    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('notifications_enabled', false);

    // Navigate back after a short delay
    await Future.delayed(const Duration(seconds: 2));
    if (context.mounted) {
      Navigator.pop(context);
    }
  }

  // Fetch the user phrases from Firestore
  Future<List<String>> fetchUserPhrases(String userId) async {
    final phrasesCollection = FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('phrases');

    final snapshot = await phrasesCollection.get();
    if (snapshot.docs.isNotEmpty) {
      return snapshot.docs
          .where((doc) {
            final data = doc.data();
            return data['archived'] != true;
          })
          .map((doc) => doc['phrase'] as String)
          .where((phrase) => phrase.trim().isNotEmpty)
          .toList();
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('Notification Settings'),
        backgroundColor: Colors.indigoAccent,
      ),
      body: ListView(
        children: [
          ListTile(
            title: const Text("Enable Notifications"),
            trailing: Switch(
              value: isEnabled,
              onChanged: (bool value) {
                setState(() {
                  isEnabled = value;
                });

                if (isEnabled) {
                  // If switch is turned on, enable notifications
                  enableNotifications();
                } else {
                  // If switch is turned off, disable notifications
                  disableNotifications();
                }
              },
            ),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.delete_forever_outlined),
            onPressed: () async {
              await disableNotifications(); // Disable notifications when this button is pressed
            },
            label: const Text("Cancel All Notifications"),
          ),
        ],
      ),
    );
  }
}
*/

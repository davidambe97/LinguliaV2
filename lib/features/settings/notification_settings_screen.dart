import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:LingoMate/features/services/notification_service.dart';

class NotificationSettingsScreen extends StatefulWidget {
  static const String id = 'NotificationSettingsScreen';

  const NotificationSettingsScreen({Key? key}) : super(key: key);

  @override
  _NotificationSettingsScreenState createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _pushNotificationsEnabled = false;
  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0); // Default 8:00 AM
  TimeOfDay _endTime = const TimeOfDay(hour: 21, minute: 0); // Default 9:00 PM
  int _notificationsPerHour = 2; // Default value
  final TextEditingController _notificationsPerHourController =
  TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadNotificationPreferences();
  }

  @override
  void dispose() {
    _notificationsPerHourController.dispose();
    super.dispose();
  }

  Future<void> _saveNotificationsPerHour() async {
    // Parse the input from the text field
    final int? enteredValue = int.tryParse(_notificationsPerHourController.text);

    // Validate the input: must be a positive number
    if (enteredValue == null || enteredValue <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid number greater than 0.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Update the state and save the value
    setState(() {
      _notificationsPerHour = enteredValue;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('notificationsPerHour', _notificationsPerHour);

    // If notifications are enabled, re-schedule them
    if (_pushNotificationsEnabled) {
      final userID = FirebaseAuth.instance.currentUser?.uid;
      if (userID != null) {
        await NotificationService.enableNotifications(
          userID,
          startHour: _startTime.hour,
          endHour: _endTime.hour,
          notificationsPerHour: _notificationsPerHour,
        );
      }
    }

    // Notify the user that the value was saved
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notification frequency saved successfully.'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _loadNotificationPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _pushNotificationsEnabled = prefs.getBool('pushNotifications') ?? false;
      final startHour = prefs.getInt('startHour') ?? 8;
      final startMinute = prefs.getInt('startMinute') ?? 0;
      final endHour = prefs.getInt('endHour') ?? 21;
      final endMinute = prefs.getInt('endMinute') ?? 0;
      _startTime = TimeOfDay(hour: startHour, minute: startMinute);
      _endTime = TimeOfDay(hour: endHour, minute: endMinute);
      _notificationsPerHour =
          prefs.getInt('notificationsPerHour') ?? _notificationsPerHour;
      _notificationsPerHourController.text = _notificationsPerHour.toString();
    });
  }

  Future<void> _saveNotificationPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pushNotifications', _pushNotificationsEnabled);
    await prefs.setInt('startHour', _startTime.hour);
    await prefs.setInt('startMinute', _startTime.minute);
    await prefs.setInt('endHour', _endTime.hour);
    await prefs.setInt('endMinute', _endTime.minute);
  }

  void _togglePushNotifications() async {
    setState(() {
      _pushNotificationsEnabled = !_pushNotificationsEnabled;
    });

    if (_pushNotificationsEnabled) {
      final userID = FirebaseAuth.instance.currentUser?.uid;
      if (userID != null) {
        await NotificationService.enableNotifications(
          userID,
          startHour: _startTime.hour,
          endHour: _endTime.hour,
          notificationsPerHour: _notificationsPerHour,
        );
      }
    } else {
      await NotificationService.disableNotifications();
    }

    _saveNotificationPreferences();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Push notifications ${_pushNotificationsEnabled ? 'enabled' : 'disabled'}',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: _pushNotificationsEnabled ? Colors.green : Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _pickTime(bool isStart) async {
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (pickedTime != null) {
      setState(() {
        if (isStart) {
          _startTime = pickedTime;
        } else {
          _endTime = pickedTime;
        }
      });
      _saveNotificationPreferences();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notification Settings'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Enable Push Notifications',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Switch.adaptive(
                      value: _pushNotificationsEnabled,
                      onChanged: (_) => _togglePushNotifications(),
                      activeColor: Colors.blue,
                      activeTrackColor: Colors.blue.shade200,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Start Time'),
                      trailing: TextButton(
                        onPressed: () => _pickTime(true),
                        child: Text(
                          _startTime.format(context),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      title: const Text('End Time'),
                      trailing: TextButton(
                        onPressed: () => _pickTime(false),
                        child: Text(
                          _endTime.format(context),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      title: const Text('Notifications Per Hour'),
                      subtitle: TextField(
                        controller: _notificationsPerHourController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Enter number of notifications per hour',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      trailing: ElevatedButton(
                        onPressed: _saveNotificationsPerHour,
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

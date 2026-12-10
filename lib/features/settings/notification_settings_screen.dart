import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/notification/default_notification_engine.dart';
import 'package:LingoMate/engines/notification/notification_prefs.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';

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
  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 21, minute: 0);
  int _notificationsPerHour = 2;
  final TextEditingController _notificationsPerHourController =
      TextEditingController();
  bool _busy = false;

  final _engine = DefaultNotificationEngine.instance;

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

  NotificationPrefs get _currentPrefs => NotificationPrefs(
        enabled: _pushNotificationsEnabled,
        startHour: _startTime.hour,
        startMinute: _startTime.minute,
        endHour: _endTime.hour,
        endMinute: _endTime.minute,
        notificationsPerHour: _notificationsPerHour,
      );

  Future<void> _persistAndReschedule() async {
    final userID = FirebaseAuth.instance.currentUser?.uid;
    // Persist first so any in-flight scheduleForUser re-reads the new value.
    await _engine.syncPreferences(_currentPrefs, userId: userID);
    if (userID == null) {
      if (!_pushNotificationsEnabled) {
        await _engine.cancelAll('');
      }
      return;
    }
    if (_pushNotificationsEnabled) {
      await _engine.scheduleForUser(userID);
    } else {
      // cancelAll also bumps the schedule generation to stop in-flight work.
      await _engine.cancelAll(userID);
    }
  }

  Future<void> _saveNotificationsPerHour() async {
    final int? enteredValue =
        int.tryParse(_notificationsPerHourController.text);

    if (enteredValue == null || enteredValue <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid number greater than 0.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _notificationsPerHour = enteredValue.clamp(1, 12);
      _notificationsPerHourController.text = '$_notificationsPerHour';
      _busy = true;
    });

    try {
      await _persistAndReschedule();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification frequency saved successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadNotificationPreferences() async {
    final prefs = await _engine.loadPreferences();
    if (!mounted) return;
    setState(() {
      _pushNotificationsEnabled = prefs.enabled;
      _startTime =
          TimeOfDay(hour: prefs.startHour, minute: prefs.startMinute);
      _endTime = TimeOfDay(hour: prefs.endHour, minute: prefs.endMinute);
      _notificationsPerHour = prefs.clampedPerHour;
      _notificationsPerHourController.text = '$_notificationsPerHour';
    });
  }

  void _togglePushNotifications() async {
    setState(() {
      _pushNotificationsEnabled = !_pushNotificationsEnabled;
      _busy = true;
    });

    try {
      await _persistAndReschedule();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Push notifications ${_pushNotificationsEnabled ? 'enabled' : 'disabled'}',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor:
              _pushNotificationsEnabled ? Colors.green : Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
        _busy = true;
      });
      try {
        await _persistAndReschedule();
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const BackOrLearnHomeLeading(backTooltip: 'Back'),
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
                      onChanged: _busy ? null : (_) => _togglePushNotifications(),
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
                      subtitle: const Text('Active window start (quiet outside)'),
                      trailing: TextButton(
                        onPressed: _busy ? null : () => _pickTime(true),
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
                      subtitle: const Text('Active window end'),
                      trailing: TextButton(
                        onPressed: _busy ? null : () => _pickTime(false),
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
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Enter number of notifications per hour',
                          border: OutlineInputBorder(),
                          helperText: 'Phrase reminders · 1–12',
                        ),
                      ),
                      trailing: ElevatedButton(
                        onPressed: _busy ? null : _saveNotificationsPerHour,
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Also schedules: retention due, 15-min continue for unfinished '
                'Hangman / Sudoku / Review / AI, weekly puzzle stub, and streak.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

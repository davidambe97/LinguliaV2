import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsManager {
  static Future<void> saveSettings({
    required int frequency,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('notificationFrequency', frequency);
    await prefs.setString('startTime', '${startTime.hour}:${startTime.minute}');
    await prefs.setString('endTime', '${endTime.hour}:${endTime.minute}');
  }

  static Future<Map<String, dynamic>> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // Ensure frequency is cast correctly
    int frequency = (prefs.getInt('notificationFrequency') ?? 5).toInt();

    List<String> start = (prefs.getString('startTime') ?? '9:00').split(':');
    TimeOfDay startTime = TimeOfDay(hour: int.parse(start[0]), minute: int.parse(start[1]));

    List<String> end = (prefs.getString('endTime') ?? '21:00').split(':');
    TimeOfDay endTime = TimeOfDay(hour: int.parse(end[0]), minute: int.parse(end[1]));

    return {
      'frequency': frequency,
      'startTime': startTime,
      'endTime': endTime,
    };
  }
}

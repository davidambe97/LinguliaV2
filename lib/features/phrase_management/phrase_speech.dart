import 'package:flutter/material.dart';

import 'phrase_speech_stub.dart' if (dart.library.html) 'phrase_speech_web.dart'
    as platform;

Future<void> playPhrase(
  BuildContext context,
  String text,
  String locale,
) async {
  try {
    if (locale.trim().isEmpty) {
      throw StateError('No language voice.');
    }
    await platform.speakPhrase(text, locale);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Could not play speech. Check your device voices.')),
    );
  }
}

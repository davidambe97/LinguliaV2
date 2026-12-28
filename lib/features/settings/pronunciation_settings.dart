import 'package:flutter/material.dart';

import 'package:LingoMate/features/phrase_management/phrase_speech_settings.dart';
import 'package:LingoMate/features/settings/settings_chrome.dart';

String pronunciationSpeedLabel(PronunciationSpeed speed) => switch (speed) {
      PronunciationSpeed.slow => 'Slow',
      PronunciationSpeed.normal => 'Normal',
      PronunciationSpeed.fast => 'Fast',
    };

Future<PronunciationSpeed?> showPronunciationSettings(
    BuildContext context) async {
  try {
    final current = await loadPronunciationSpeed();
    if (!context.mounted) return null;
    final selected = await showDialog<PronunciationSpeed>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Pronunciation speed'),
        children: [
          for (final speed in PronunciationSpeed.values)
            RadioListTile<PronunciationSpeed>(
              value: speed,
              groupValue: current,
              onChanged: (value) => Navigator.of(context).pop(value),
              title: Text(pronunciationSpeedLabel(speed)),
            ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return null;
    await savePronunciationSpeed(selected);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Pronunciation speed set to ${pronunciationSpeedLabel(selected)}.')),
      );
    }
    return selected;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update pronunciation speed.')),
      );
    }
    return null;
  }
}

class PronunciationSettingsTile extends StatefulWidget {
  const PronunciationSettingsTile({super.key});

  @override
  State<PronunciationSettingsTile> createState() =>
      _PronunciationSettingsTileState();
}

class _PronunciationSettingsTileState extends State<PronunciationSettingsTile> {
  late Future<PronunciationSpeed> _speed = loadPronunciationSpeed();

  @override
  Widget build(BuildContext context) => FutureBuilder<PronunciationSpeed>(
        future: _speed,
        builder: (context, snapshot) => SettingsNavRow(
          key: const Key('settings_pronunciation_row'),
          icon: Icons.volume_up_outlined,
          label: 'Pronunciation speed',
          value: pronunciationSpeedLabel(
              snapshot.data ?? PronunciationSpeed.normal),
          onTap: () async {
            final speed = await showPronunciationSettings(context);
            if (speed != null && mounted) {
              setState(() {
                _speed = Future.value(speed);
              });
            }
          },
        ),
      );
}

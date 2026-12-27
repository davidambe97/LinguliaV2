import 'package:flutter/material.dart';

import 'package:LingoMate/features/phrase_management/phrase_speech_settings.dart';

String _label(PronunciationSpeed speed) => switch (speed) {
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
              title: Text(_label(speed)),
            ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return null;
    await savePronunciationSpeed(selected);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Pronunciation speed set to ${_label(selected)}.')),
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
        builder: (context, snapshot) => ListTile(
          title: const Text('Pronunciation speed', textAlign: TextAlign.center),
          subtitle: Text(
            '${_label(snapshot.data ?? PronunciationSpeed.normal)}'
            ' · Uses your device’s voices',
            textAlign: TextAlign.center,
          ),
          leading: const Icon(Icons.volume_up_outlined),
          trailing: const Icon(Icons.chevron_right),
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

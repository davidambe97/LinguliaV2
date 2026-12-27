import 'package:flutter/material.dart';

import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech.dart';

/// Free device speech for a saved word or phrase.
class PhraseSpeakButton extends StatelessWidget {
  const PhraseSpeakButton({
    super.key,
    required this.text,
    required this.languageCode,
    this.tooltip = 'Play phrase',
    this.compact = false,
  });

  final String text;
  final String languageCode;
  final String tooltip;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      visualDensity: compact ? VisualDensity.compact : null,
      padding: compact ? EdgeInsets.zero : null,
      constraints:
          compact ? const BoxConstraints.tightFor(width: 32, height: 32) : null,
      onPressed: text.trim().isEmpty
          ? null
          : () => playPhrase(
                context,
                text,
                speechLocaleFor(languageCode, text: text),
              ),
      style: IconButton.styleFrom(
        backgroundColor: scheme.primary.withValues(alpha: 0.12),
        tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
        minimumSize: compact ? const Size(32, 32) : null,
      ),
      icon: Icon(
        Icons.volume_up_rounded,
        color: scheme.primary,
        size: compact ? 18 : 24,
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Remember-tab config: collections, words/session, frequency, direction.
class RetentionConfigSection extends StatelessWidget {
  const RetentionConfigSection({
    super.key,
    required this.config,
    required this.collections,
    required this.dueCount,
    required this.loading,
    required this.onChanged,
    required this.onStart,
    this.onResume,
    this.hasUnfinished = false,
  });

  final RetentionConfig config;
  final List<String> collections;
  final int dueCount;
  final bool loading;
  final ValueChanged<RetentionConfig> onChanged;
  final VoidCallback onStart;
  final VoidCallback? onResume;
  final bool hasUnfinished;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    final collectionItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem(
        value: RetentionConfig.allCollectionsKey,
        child: Text('All collections'),
      ),
      for (final code in collections)
        DropdownMenuItem(
          value: code,
          child: Text(languageDisplayName(code)),
        ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cardFill,
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.psychology, color: scheme.primary),
                const SizedBox(width: LinguliaTokens.spaceSm),
                Expanded(
                  child: Text(
                    'Set Up Your Retention',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            Text(
              'Keep your vocabulary fresh with spaced recall. '
              'New → Mastered intervals schedule the next review after each answer.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            _LabeledField(
              label: 'Word selection',
              child: DropdownButtonFormField<String>(
                value:
                    _safeCollectionValue(config.collectionKey, collectionItems),
                items: collectionItems,
                onChanged: loading
                    ? null
                    : (value) {
                        if (value == null) return;
                        onChanged(config.copyWith(collectionKey: value));
                      },
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            _LabeledField(
              label: 'Words per session',
              child: DropdownButtonFormField<int>(
                value: RetentionConfig.wordsPerSessionOptions
                        .contains(config.wordsPerSession)
                    ? config.wordsPerSession
                    : 12,
                items: RetentionConfig.wordsPerSessionOptions
                    .map(
                      (n) => DropdownMenuItem(
                        value: n,
                        child: Text('$n words'),
                      ),
                    )
                    .toList(),
                onChanged: loading
                    ? null
                    : (value) {
                        if (value == null) return;
                        onChanged(config.copyWith(wordsPerSession: value));
                      },
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            _LabeledField(
              label: 'Review schedule',
              child: DropdownButtonFormField<int>(
                value: RetentionConfig.frequencyDayOptions
                        .contains(config.frequencyDays)
                    ? config.frequencyDays
                    : 2,
                items: RetentionConfig.frequencyDayOptions
                    .map(
                      (d) => DropdownMenuItem(
                        value: d,
                        child: Text(d == 1 ? 'Every day' : 'Every $d days'),
                      ),
                    )
                    .toList(),
                onChanged: loading
                    ? null
                    : (value) {
                        if (value == null) return;
                        onChanged(config.copyWith(frequencyDays: value));
                      },
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            _LabeledField(
              label: 'Direction',
              child: DropdownButtonFormField<ReviewDirection>(
                value: config.direction,
                items: ReviewDirection.values
                    .map(
                      (d) => DropdownMenuItem(
                        value: d,
                        child: Text(d.label),
                      ),
                    )
                    .toList(),
                onChanged: loading
                    ? null
                    : (value) {
                        if (value == null) return;
                        onChanged(config.copyWith(direction: value));
                      },
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            _LabeledField(
              label: 'Question format',
              child: DropdownButtonFormField<ReviewQuestionFormat>(
                value: config.format,
                items: ReviewQuestionFormat.values
                    .map(
                      (f) => DropdownMenuItem(
                        value: f,
                        child: Text(f.label),
                      ),
                    )
                    .toList(),
                onChanged: loading
                    ? null
                    : (value) {
                        if (value == null) return;
                        onChanged(config.copyWith(format: value));
                      },
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            Container(
              padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: scheme.secondary, size: 20),
                  const SizedBox(width: LinguliaTokens.spaceSm),
                  Expanded(
                    child: Text(
                      dueCount <= 0
                          ? 'No words due right now. Add phrases in Learn or check back after intervals elapse.'
                          : '$dueCount word${dueCount == 1 ? '' : 's'} due for review.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.mutedText,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            if (hasUnfinished && onResume != null) ...[
              OutlinedButton.icon(
                onPressed: loading ? null : onResume,
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Resume unfinished review'),
              ),
              const SizedBox(height: LinguliaTokens.spaceSm),
            ],
            FilledButton.icon(
              onPressed: loading || dueCount <= 0 ? null : onStart,
              icon: loading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.play_arrow),
              label: Text(hasUnfinished ? 'Start new review' : 'Save & Start'),
            ),
          ],
        ),
      ),
    );
  }

  String _safeCollectionValue(
    String key,
    List<DropdownMenuItem<String>> items,
  ) {
    final values = items.map((e) => e.value).whereType<String>().toSet();
    return values.contains(key) ? key : RetentionConfig.allCollectionsKey;
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: LinguliaTokens.spaceSm),
        child,
      ],
    );
  }
}

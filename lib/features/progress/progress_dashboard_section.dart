import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Progress counts from vocabulary + mastery (Phase 5 placeholder).
///
/// Lives under Remember (or Settings). Does **not** replace the Home phrase list.
class ProgressDashboardSection extends StatefulWidget {
  const ProgressDashboardSection({
    super.key,
    this.progressEngine,
  });

  final ProgressEngine? progressEngine;

  @override
  State<ProgressDashboardSection> createState() =>
      _ProgressDashboardSectionState();
}

class _ProgressDashboardSectionState extends State<ProgressDashboardSection> {
  late final ProgressEngine _engine;
  ProgressSummary _summary = ProgressSummary.empty;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _engine = widget.progressEngine ?? DefaultProgressEngine();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    ProgressSummary summary = ProgressSummary.empty;
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        summary = await _engine.getSummary();
      }
    } catch (_) {
      summary = const ProgressSummary(signedIn: true);
    }
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final signedIn = FirebaseAuth.instance.currentUser != null;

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
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.insights_outlined, color: scheme.primary),
                const SizedBox(width: LinguliaTokens.spaceSm),
                Expanded(
                  child: Text(
                    'Progress',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _loading ? null : _refresh,
                  icon: _loading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.primary,
                          ),
                        )
                      : const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            Text(
              signedIn
                  ? 'Counts from your vocabulary lists and mastery records. Retention scheduling arrives later.'
                  : 'Sign in to see live vocabulary and mastery counts.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            Wrap(
              spacing: LinguliaTokens.spaceSm,
              runSpacing: LinguliaTokens.spaceSm,
              children: [
                _CountChip(
                  label: 'Vocabulary',
                  value: signedIn ? '${_summary.vocabularyCount}' : '—',
                  scheme: scheme,
                  colors: colors,
                ),
                _CountChip(
                  label: 'Mastery',
                  value: signedIn ? '${_summary.masteryCount}' : '—',
                  scheme: scheme,
                  colors: colors,
                ),
                _CountChip(
                  label: 'Learning',
                  value: signedIn ? '${_summary.learningAtZero}' : '—',
                  scheme: scheme,
                  colors: colors,
                ),
                _CountChip(
                  label: 'Events',
                  value: signedIn ? '${_summary.recentEventCount}' : '—',
                  scheme: scheme,
                  colors: colors,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.value,
    required this.scheme,
    required this.colors,
  });

  final String label;
  final String value;
  final ColorScheme scheme;
  final LinguliaColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      padding: const EdgeInsets.symmetric(
        horizontal: LinguliaTokens.spaceMd,
        vertical: LinguliaTokens.spaceSm,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.35)),
        color: scheme.surface.withValues(alpha: 0.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.mutedText,
                ),
          ),
        ],
      ),
    );
  }
}

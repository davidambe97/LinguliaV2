import 'dart:async';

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
      ProgressDashboardSectionState();
}

class ProgressDashboardSectionState extends State<ProgressDashboardSection>
    with WidgetsBindingObserver {
  late final ProgressEngine _engine;
  ProgressSummary _summary = ProgressSummary.empty;
  bool _loading = true;
  StreamSubscription<User?>? _authSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _engine = widget.progressEngine ?? DefaultProgressEngine();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((_) {
      refresh();
    });
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (!mounted) return;
    setState(() => _loading = true);
    ProgressSummary summary = ProgressSummary.empty;
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        summary = await _engine.getSummary();
      }
    } catch (_) {
      summary = ProgressSummary.signedInUnavailable;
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

    String chipValue(int count) {
      if (!signedIn) return '—';
      if (_summary.unavailable) return '!';
      return '$count';
    }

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
                  onPressed: _loading ? null : refresh,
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
              !signedIn
                  ? 'Sign in to see live vocabulary and mastery counts.'
                  : _summary.unavailable
                      ? 'Progress data is temporarily unavailable. Pull to refresh.'
                      : 'Counts from your vocabulary lists and mastery records. Use Retention below to review due words.',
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
                  value: chipValue(_summary.vocabularyCount),
                  scheme: scheme,
                  colors: colors,
                ),
                _CountChip(
                  label: 'Mastery',
                  value: chipValue(_summary.masteryCount),
                  scheme: scheme,
                  colors: colors,
                ),
                _CountChip(
                  label: 'Learning',
                  value: chipValue(_summary.learningAtZero),
                  scheme: scheme,
                  colors: colors,
                ),
                _CountChip(
                  label: 'Events',
                  value: chipValue(_summary.recentEventCount),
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

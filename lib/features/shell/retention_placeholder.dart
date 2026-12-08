import 'package:flutter/material.dart';

import 'package:LingoMate/features/progress/progress_dashboard_section.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/shell/games_hub_placeholder.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Remember tab — Progress dashboard (Phase 5) + Retention placeholder.
///
/// Does not replace Home / Learn phrase list.
class RetentionPlaceholder extends StatefulWidget {
  const RetentionPlaceholder({super.key});

  @override
  State<RetentionPlaceholder> createState() => RetentionPlaceholderState();
}

class RetentionPlaceholderState extends State<RetentionPlaceholder> {
  final GlobalKey<ProgressDashboardSectionState> _progressKey =
      GlobalKey<ProgressDashboardSectionState>();

  void refreshProgress() {
    _progressKey.currentState?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Remember'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).pushNamed(AppSettings.id),
          ),
        ],
      ),
      body: GradientShell(
        child: ListView(
          padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
          children: [
            ProgressDashboardSection(key: _progressKey),
            const SizedBox(height: LinguliaTokens.spaceLg),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.cardFill,
                  borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.psychology, size: 56, color: scheme.primary),
                      const SizedBox(height: LinguliaTokens.spaceMd),
                      Text(
                        'Retention',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceSm),
                      Text(
                        'Spaced review sessions and SRS scheduling land in a later phase. Keep adding phrases in Learn — mastery and learning events already track them.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.mutedText,
                            ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceMd),
                      Text(
                        'Coming in later phases',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

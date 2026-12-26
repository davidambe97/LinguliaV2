import 'package:flutter/material.dart';

import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/shell/games_hub_placeholder.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Remember tab — Retention / spaced review arrives in a later phase.
class RetentionPlaceholder extends StatelessWidget {
  const RetentionPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Retention'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).pushNamed(AppSettings.id),
          ),
        ],
      ),
      body: GradientShell(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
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
                        'Remember',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceSm),
                      Text(
                        'Spaced review sessions and retention scheduling land in later phases. Keep adding phrases in Learn — they will feed this engine.',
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
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Play tab — Games Hub arrives in a later phase.
class GamesHubPlaceholder extends StatelessWidget {
  const GamesHubPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Games Hub'),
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
                      Icon(Icons.sports_esports,
                          size: 56, color: scheme.primary),
                      const SizedBox(height: LinguliaTokens.spaceMd),
                      Text(
                        'Play',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceSm),
                      Text(
                        'Hangman, Word Sudoku, and more practice games land in later phases. Your vocabulary stays shared across Learn · Play · Remember.',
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

/// Soft gradient fill for placeholder / shell surfaces.
class GradientShell extends StatelessWidget {
  const GradientShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.gradientTop, colors.gradientBottom],
        ),
      ),
      child: child,
    );
  }
}

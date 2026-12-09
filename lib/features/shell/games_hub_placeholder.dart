import 'package:flutter/material.dart';

import 'package:LingoMate/features/games_hub/games_hub_home.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Play tab entry — Games Hub (Phase 7).
///
/// Kept as [GamesHubPlaceholder] so Phase 3–6 call sites keep compiling.
class GamesHubPlaceholder extends StatelessWidget {
  const GamesHubPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const GamesHubHome();
}

/// Soft gradient fill for placeholder / shell surfaces.
class GradientShell extends StatelessWidget {
  const GradientShell({required this.child, super.key});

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

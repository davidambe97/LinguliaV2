import 'package:flutter/material.dart';

import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/theme/theme_controller.dart';

/// Home tab index inside [MainShell] (Add · Home · Menu).
const int kLearnHomeTabIndex = 1;

/// Returns to the Home shell tab and clears any in-shell feature page.
///
/// Prefer switching the existing shell tab when already under [MainShellScope].
/// Unsigned web/preview roots flip `?screen=` / PREVIEW_SCREEN to the shell
/// instead of pushing [HomeScreen] through [AuthGate] (which would force Login).
/// Otherwise replace the stack with authenticated [HomeScreen] → [MainShell].
void goToLearnHome(BuildContext context) {
  final shell = MainShellScope.maybeOf(context);
  if (shell != null) {
    shell.clearFeature();
    shell.selectTab(kLearnHomeTabIndex);
    return;
  }

  final preview = themeController.previewScreen;
  if (preview != null && preview.isNotEmpty) {
    themeController.setPreviewScreen('shell');
    return;
  }

  Navigator.of(context).pushNamedAndRemoveUntil(
    HomeScreen.id,
    (route) => false,
  );
}

/// AppBar home control used on Games Hub / Remember and other Phase surfaces.
class LearnHomeButton extends StatelessWidget {
  const LearnHomeButton({super.key, this.tooltip = 'Home'});

  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('learn_home_button'),
      tooltip: tooltip,
      icon: const Icon(Icons.chevron_left_rounded),
      onPressed: () => goToLearnHome(context),
    );
  }
}

/// Leading that prefers back when the route can pop, otherwise Home.
class BackOrLearnHomeLeading extends StatelessWidget {
  const BackOrLearnHomeLeading({
    super.key,
    this.onBack,
    this.backTooltip = 'Back',
  });

  final VoidCallback? onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    if (canPop || onBack != null) {
      return IconButton(
        tooltip: backTooltip,
        icon: const Icon(Icons.chevron_left_rounded),
        onPressed: onBack ?? () => Navigator.of(context).pop(),
      );
    }
    return const LearnHomeButton();
  }
}

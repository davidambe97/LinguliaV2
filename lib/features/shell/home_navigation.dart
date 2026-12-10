import 'package:flutter/material.dart';

import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/theme/theme_controller.dart';

/// Learn tab index inside [MainShell].
const int kLearnHomeTabIndex = 0;

/// Returns to the Learn / home shell.
///
/// Prefer switching the existing shell tab when already under [MainShellScope].
/// Unsigned web/preview roots flip `?screen=` / PREVIEW_SCREEN to the shell
/// instead of pushing [HomeScreen] through [AuthGate] (which would force Login).
/// Otherwise replace the stack with authenticated [HomeScreen] → [MainShell].
void goToLearnHome(BuildContext context) {
  final shell = MainShellScope.maybeOf(context);
  if (shell != null) {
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

/// AppBar home control used on Play / Remember and other Phase surfaces.
class LearnHomeButton extends StatelessWidget {
  const LearnHomeButton({super.key, this.tooltip = 'Learn home'});

  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('learn_home_button'),
      tooltip: tooltip,
      icon: const Icon(Icons.home_outlined),
      onPressed: () => goToLearnHome(context),
    );
  }
}

/// Leading that prefers back when the route can pop, otherwise Learn home.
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
        icon: const Icon(Icons.arrow_back),
        onPressed: onBack ?? () => Navigator.of(context).pop(),
      );
    }
    return const LearnHomeButton();
  }
}

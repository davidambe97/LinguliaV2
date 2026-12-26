import 'package:flutter/material.dart';

import 'package:LingoMate/features/games_hub/games_hub_home.dart';

export 'package:LingoMate/shared/widgets/gradient_shell.dart';

/// Play tab entry — Games Hub (Phase 7).
///
/// Kept as [GamesHubPlaceholder] so Phase 3–6 call sites keep compiling.
class GamesHubPlaceholder extends StatelessWidget {
  const GamesHubPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const GamesHubHome();
}

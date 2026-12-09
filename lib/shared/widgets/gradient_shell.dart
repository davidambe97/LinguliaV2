import 'package:flutter/material.dart';

import 'package:LingoMate/theme/app_theme.dart';

/// Soft gradient fill for shell / feature surfaces.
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

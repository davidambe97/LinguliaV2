import 'package:flutter/material.dart';

import 'package:LingoMate/theme/app_theme.dart';

/// Soft gradient fill for shell / feature surfaces. Nested pages share the
/// outermost fill so their rounded chrome reveals the same page background.
class GradientShell extends StatelessWidget {
  const GradientShell({required this.child, this.backgroundColor, super.key});

  final Widget child;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<_GradientBackdrop>() !=
        null) {
      return SizedBox.expand(child: child);
    }

    final colors = linguliaColorsOf(context);
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: backgroundColor,
        gradient: backgroundColor == null
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [colors.gradientTop, colors.gradientBottom],
              )
            : null,
      ),
      child: _GradientBackdrop(child: child),
    );
  }
}

class _GradientBackdrop extends InheritedWidget {
  const _GradientBackdrop({required super.child});

  @override
  bool updateShouldNotify(_GradientBackdrop oldWidget) => false;
}

/// Paints the page background behind its rounded AppBar without laying out
/// the body or a footer underneath the bar.
class GradientScaffold extends StatelessWidget {
  const GradientScaffold({
    super.key,
    required this.appBar,
    required this.body,
    this.bottomNavigationBar,
  });

  final PreferredSizeWidget appBar;
  final Widget body;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) => GradientShell(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar,
          body: body,
          bottomNavigationBar: bottomNavigationBar,
        ),
      );
}

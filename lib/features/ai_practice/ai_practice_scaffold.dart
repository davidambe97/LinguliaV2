import 'package:flutter/material.dart';

import 'package:LingoMate/shared/widgets/gradient_shell.dart';

/// Paints one continuous page gradient behind the body and rounded AppBar.
class AiPracticeScaffold extends StatelessWidget {
  const AiPracticeScaffold({
    super.key,
    required this.appBar,
    required this.body,
    this.footer,
  });

  final PreferredSizeWidget appBar;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => GradientShell(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar,
          body: body,
          bottomNavigationBar: footer,
        ),
      );
}

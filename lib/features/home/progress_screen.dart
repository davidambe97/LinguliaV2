import 'package:flutter/material.dart';

import 'package:LingoMate/features/progress/progress_dashboard_section.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Progress destination — real mastery summary only (no fake stats).
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const LearnHomeButton(),
        title: const Text('Progress'),
      ),
      body: GradientShell(
        child: ListView(
          padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
          children: const [
            ProgressDashboardSection(),
          ],
        ),
      ),
    );
  }
}

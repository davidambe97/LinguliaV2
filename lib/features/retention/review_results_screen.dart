import 'package:flutter/material.dart';

import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// End-of-session summary after a retention review.
class ReviewResultsScreen extends StatelessWidget {
  static const String id = 'ReviewResultsScreen';

  const ReviewResultsScreen({super.key, required this.state});

  final ReviewSessionState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final total = state.results.length;
    final correct = state.correctCount;
    final pct = total == 0 ? 0 : ((correct / total) * 100).round();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Review results'),
        automaticallyImplyLeading: false,
        leading: const LearnHomeButton(),
      ),
      body: GradientShell(
        child: ListView(
          padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
          children: [
            DecoratedBox(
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
                  children: [
                    Icon(Icons.emoji_events_outlined,
                        size: 56, color: scheme.primary),
                    const SizedBox(height: LinguliaTokens.spaceMd),
                    Text(
                      '$correct / $total correct',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                    ),
                    const SizedBox(height: LinguliaTokens.spaceSm),
                    Text(
                      '$pct% · mastery intervals updated for each word',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.mutedText,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            ...state.results.map((r) {
              ReviewQuestion? q;
              for (final question in state.questions) {
                if (question.vocabularyId == r.vocabularyId) {
                  q = question;
                  break;
                }
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: LinguliaTokens.spaceSm),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(LinguliaTokens.radiusMd),
                    side: BorderSide(
                      color: scheme.outline.withValues(alpha: 0.3),
                    ),
                  ),
                  tileColor: colors.cardFill,
                  leading: Icon(
                    r.correct ? Icons.check_circle : Icons.cancel,
                    color: r.correct ? Colors.greenAccent : scheme.error,
                  ),
                  title: Text(q?.prompt ?? r.vocabularyId),
                  subtitle: Text(
                    r.correct
                        ? 'Correct'
                        : 'Answered “${r.response}” · ${q?.correctAnswer ?? ''}',
                  ),
                ),
              );
            }),
            const SizedBox(height: LinguliaTokens.spaceLg),
            FilledButton(
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  goToLearnHome(context);
                }
              },
              child: const Text('Back to Remember'),
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            OutlinedButton.icon(
              onPressed: () => goToLearnHome(context),
              icon: const Icon(Icons.home_outlined),
              label: const Text('Learn home'),
            ),
          ],
        ),
      ),
    );
  }
}

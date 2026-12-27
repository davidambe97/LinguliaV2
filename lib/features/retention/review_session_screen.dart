import 'package:flutter/material.dart';

import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speak_button.dart';
import 'package:LingoMate/features/retention/review_results_screen.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Active retention review — MC or typed questions with autosave.
class ReviewSessionScreen extends StatefulWidget {
  static const String id = 'ReviewSessionScreen';

  const ReviewSessionScreen({
    super.key,
    required this.initialState,
    this.retentionEngine,
  });

  final ReviewSessionState initialState;
  final RetentionEngine? retentionEngine;

  @override
  State<ReviewSessionScreen> createState() => _ReviewSessionScreenState();
}

class _ReviewSessionScreenState extends State<ReviewSessionScreen> {
  late RetentionEngine _engine;
  late ReviewSessionState _state;
  String? _selectedOption;
  final TextEditingController _typedController = TextEditingController();
  ReviewAnswerResult? _lastResult;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _engine = widget.retentionEngine ?? DefaultRetentionEngine();
    _state = widget.initialState;
    _restorePendingFeedback();
  }

  /// If we saved after Check but before Next, results.length > currentIndex.
  void _restorePendingFeedback() {
    if (_state.results.length > _state.currentIndex &&
        _state.currentIndex >= 0 &&
        _state.currentIndex < _state.questions.length) {
      _lastResult = _state.results[_state.currentIndex];
      if (_lastResult != null &&
          _state.questions[_state.currentIndex].format ==
              ReviewQuestionFormat.multipleChoice) {
        _selectedOption = _lastResult!.response;
      }
    }
  }

  @override
  void dispose() {
    _typedController.dispose();
    super.dispose();
  }

  ReviewQuestion? get _current {
    if (_state.currentIndex < 0 ||
        _state.currentIndex >= _state.questions.length) {
      return null;
    }
    return _state.questions[_state.currentIndex];
  }

  Future<bool> _autosave(ReviewSessionState state) async {
    try {
      await _engine.saveSession(state);
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not autosave this review. Try again.'),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _checkAnswer() async {
    final question = _current;
    if (question == null || _submitting || _lastResult != null) return;

    final response = question.format == ReviewQuestionFormat.typed
        ? _typedController.text
        : (_selectedOption ?? '');
    if (response.trim().isEmpty) return;

    setState(() => _submitting = true);
    final evaluated =
        _engine.evaluateAnswer(question: question, response: response);

    try {
      await _engine.submitAnswer(
        question: question,
        response: response,
        sessionId: _state.sessionId,
        config: _state.config,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save mastery. Check connection and retry.'),
        ),
      );
      return;
    }

    final nextResults = [..._state.results, evaluated];
    final updated = _state.copyWith(results: nextResults);
    final saved = await _autosave(updated);
    if (!saved) {
      if (!mounted) return;
      setState(() => _submitting = false);
      return;
    }

    if (!mounted) return;
    setState(() {
      _state = updated;
      _lastResult = evaluated;
      _submitting = false;
    });
  }

  Future<void> _next() async {
    final nextIndex = _state.currentIndex + 1;
    if (nextIndex >= _state.questions.length) {
      final done = _state.copyWith(completed: true, currentIndex: nextIndex);
      final saved = await _autosave(done);
      if (!saved) return;
      await _engine.clearSession();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ReviewResultsScreen(state: done),
        ),
      );
      return;
    }

    final updated = _state.copyWith(currentIndex: nextIndex);
    final saved = await _autosave(updated);
    if (!saved) return;
    if (!mounted) return;
    setState(() {
      _state = updated;
      _selectedOption = null;
      _typedController.clear();
      _lastResult = null;
    });
  }

  Future<void> _exit() async {
    final shouldLeave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Leave review?'),
            content: const Text(
              'Your progress is autosaved. You can resume from Remember.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Stay'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Leave'),
              ),
            ],
          ),
        ) ??
        false;
    if (!shouldLeave || !mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      goToLearnHome(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final question = _current;
    final total = _state.total;
    final index = _state.currentIndex;
    final progress =
        total == 0 ? 0.0 : (index + (_lastResult != null ? 1 : 0)) / total;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Retention — Review'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close review',
          onPressed: _exit,
        ),
      ),
      body: GradientShell(
        child: question == null
            ? const Center(child: Text('No questions in this session.'))
            : ListView(
                padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
                children: [
                  LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  const SizedBox(height: LinguliaTokens.spaceSm),
                  Text(
                    '${index + 1} of $total',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colors.mutedText,
                        ),
                  ),
                  const SizedBox(height: LinguliaTokens.spaceLg),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.cardFill,
                      borderRadius:
                          BorderRadius.circular(LinguliaTokens.radiusLg),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            languageDisplayName(question.languageCode),
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(color: scheme.primary),
                          ),
                          const SizedBox(height: LinguliaTokens.spaceSm),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  question.prompt,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (question.direction ==
                                      ReviewDirection.foreignToNative ||
                                  _lastResult != null)
                                PhraseSpeakButton(
                                  key: const Key('review_phrase_speaker'),
                                  text: question.surfaceForm.isEmpty
                                      ? question.prompt
                                      : question.surfaceForm,
                                  languageCode: question.languageCode,
                                ),
                            ],
                          ),
                          const SizedBox(height: LinguliaTokens.spaceXs),
                          Text(
                            question.direction.label,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: colors.mutedText,
                                    ),
                          ),
                          const SizedBox(height: LinguliaTokens.spaceLg),
                          if (question.format ==
                              ReviewQuestionFormat.multipleChoice)
                            ...question.options.map((option) {
                              final selected = _selectedOption == option;
                              final revealed = _lastResult != null;
                              final isCorrect = ReviewQuestion.normalizeAnswer(
                                    option,
                                  ) ==
                                  ReviewQuestion.normalizeAnswer(
                                    question.correctAnswer,
                                  );
                              Color? border;
                              if (revealed && isCorrect) {
                                border = Colors.greenAccent;
                              } else if (revealed && selected && !isCorrect) {
                                border = scheme.error;
                              } else if (selected) {
                                border = scheme.primary;
                              }
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: LinguliaTokens.spaceSm,
                                ),
                                child: OutlinedButton(
                                  onPressed: revealed || _submitting
                                      ? null
                                      : () => setState(
                                            () => _selectedOption = option,
                                          ),
                                  style: OutlinedButton.styleFrom(
                                    alignment: Alignment.centerLeft,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                    side: BorderSide(
                                      color: border ??
                                          scheme.outline.withValues(alpha: 0.4),
                                      width: border != null ? 2 : 1,
                                    ),
                                  ),
                                  child: Text(option),
                                ),
                              );
                            }),
                          if (question.format == ReviewQuestionFormat.typed)
                            TextField(
                              controller: _typedController,
                              enabled: _lastResult == null && !_submitting,
                              textInputAction: TextInputAction.done,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) => _checkAnswer(),
                              decoration: const InputDecoration(
                                hintText: 'Type your answer',
                              ),
                            ),
                          if (_lastResult != null) ...[
                            const SizedBox(height: LinguliaTokens.spaceMd),
                            Container(
                              padding: const EdgeInsets.all(
                                LinguliaTokens.spaceMd,
                              ),
                              decoration: BoxDecoration(
                                color: _lastResult!.correct
                                    ? Colors.green.withValues(alpha: 0.18)
                                    : scheme.error.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(
                                  LinguliaTokens.radiusMd,
                                ),
                              ),
                              child: Text(
                                _lastResult!.correct
                                    ? 'Correct! ${question.prompt} = ${question.correctAnswer}'
                                    : 'Not quite. ${question.prompt} = ${question.correctAnswer}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: LinguliaTokens.spaceLg),
                  if (_lastResult == null)
                    FilledButton(
                      onPressed: _submitting ||
                              (question.format ==
                                      ReviewQuestionFormat.multipleChoice
                                  ? _selectedOption == null
                                  : _typedController.text.trim().isEmpty)
                          ? null
                          : _checkAnswer,
                      child: const Text('Check'),
                    )
                  else
                    FilledButton(
                      onPressed: _next,
                      child: Text(
                        index + 1 >= total ? 'See results' : 'Next',
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

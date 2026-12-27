import 'package:flutter/material.dart';

import 'package:LingoMate/engines/ai_practice/ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/default_ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Active AI Practice session — linked sentences + answer flow.
class AiPracticeSessionScreen extends StatefulWidget {
  static const String id = 'AiPracticeSessionScreen';

  const AiPracticeSessionScreen({
    super.key,
    required this.initialState,
    this.practiceEngine,
  });

  final PracticeSessionState initialState;
  final AiPracticeEngine? practiceEngine;

  @override
  State<AiPracticeSessionScreen> createState() =>
      _AiPracticeSessionScreenState();
}

class _AiPracticeSessionScreenState extends State<AiPracticeSessionScreen> {
  late AiPracticeEngine _engine;
  late PracticeSessionState _state;
  String? _selectedOption;
  final TextEditingController _typedController = TextEditingController();
  PracticeAnswerResult? _lastResult;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _engine = widget.practiceEngine ?? DefaultAiPracticeEngine();
    _state = widget.initialState;
    _restorePendingFeedback();
  }

  void _restorePendingFeedback() {
    if (_state.results.length > _state.currentIndex &&
        _state.currentIndex >= 0 &&
        _state.currentIndex < _state.exercise.questions.length) {
      _lastResult = _state.results[_state.currentIndex];
      final q = _state.exercise.questions[_state.currentIndex];
      if (q.type == PracticeQuestionType.multipleChoice) {
        _selectedOption = _lastResult!.response;
      } else {
        _typedController.text = _lastResult!.response;
      }
    }
  }

  @override
  void dispose() {
    _typedController.dispose();
    super.dispose();
  }

  PracticeQuestion? get _current => _state.currentQuestion;

  PracticeSentence? get _linkedSentence {
    final q = _current;
    if (q == null) return null;
    for (final s in _state.exercise.sentences) {
      if (s.index == q.sentenceIndex) return s;
    }
    if (q.sentenceIndex >= 0 &&
        q.sentenceIndex < _state.exercise.sentences.length) {
      return _state.exercise.sentences[q.sentenceIndex];
    }
    return null;
  }

  Future<void> _check() async {
    final question = _current;
    if (question == null || _busy || _lastResult != null) return;

    final response = question.type == PracticeQuestionType.fillBlank
        ? _typedController.text
        : (_selectedOption ?? '');
    if (response.trim().isEmpty) return;

    setState(() => _busy = true);
    try {
      final next = await _engine.checkAnswer(
        state: _state,
        response: response,
      );
      if (!mounted) return;
      setState(() {
        _state = next;
        _lastResult = next.results.length > next.currentIndex
            ? next.results[next.currentIndex]
            : null;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not check answer.')),
      );
    }
  }

  Future<void> _next() async {
    if (_busy || _lastResult == null) return;
    setState(() => _busy = true);
    try {
      final next = await _engine.advance(_state);
      if (!mounted) return;
      if (next.completed) {
        setState(() {
          _state = next;
          _busy = false;
        });
        return;
      }
      setState(() {
        _state = next;
        _lastResult = null;
        _selectedOption = null;
        _typedController.clear();
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not save your progress. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final exercise = _state.exercise;

    if (_state.completed) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(title: const Text('Practice complete')),
        body: GradientShell(
          child: Padding(
            padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Nice work',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: LinguliaTokens.spaceMd),
                Text(
                  '${_state.correctCount} / ${exercise.questions.length} correct. '
                  '${_state.replay ? 'Replay complete.' : 'Your exercise is saved for replay.'}',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: LinguliaTokens.spaceLg),
                FilledButton(
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      goToLearnHome(context);
                    }
                  },
                  child: const Text('Done'),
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
        ),
      );
    }

    final question = _current;
    final sentence = _linkedSentence;
    final progressLabel =
        '${_state.currentIndex + 1} / ${exercise.questions.length}';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('AI Practice · $progressLabel'),
        leading: const BackOrLearnHomeLeading(),
        actions: [
          IconButton(
            tooltip: 'Discard',
            icon: const Icon(Icons.delete_outline),
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    final navigator = Navigator.of(context);
                    await _engine.discardSession();
                    if (!mounted) return;
                    if (navigator.canPop()) {
                      navigator.pop();
                    } else {
                      goToLearnHome(context);
                    }
                  },
          ),
        ],
      ),
      body: GradientShell(
        child: ListView(
          padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
          children: [
            if (exercise.needsApiKeyConfig)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: LinguliaTokens.spaceMd),
                padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
                ),
                child: Text(
                  exercise.configureHint!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onTertiaryContainer,
                      ),
                ),
              ),
            if (exercise.scenario != null) ...[
              Text(exercise.scenario!,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: LinguliaTokens.spaceSm),
            ],
            if (sentence != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: LinguliaTokens.spaceSm),
                padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
                  border:
                      Border.all(color: scheme.primary.withValues(alpha: 0.5)),
                ),
                child: Text(
                  sentence.text,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            if (question != null) ...[
              Text(
                question.prompt,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: LinguliaTokens.spaceMd),
              if (question.type == PracticeQuestionType.multipleChoice)
                ...question.options.map((option) {
                  final selected = _selectedOption == option;
                  return Padding(
                    padding:
                        const EdgeInsets.only(bottom: LinguliaTokens.spaceSm),
                    child: OutlinedButton(
                      onPressed: _lastResult != null || _busy
                          ? null
                          : () => setState(() => _selectedOption = option),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: selected
                            ? scheme.primary.withValues(alpha: 0.15)
                            : null,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
                      ),
                      child: Text(option),
                    ),
                  );
                })
              else
                TextField(
                  controller: _typedController,
                  enabled: _lastResult == null && !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Your answer',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _check(),
                ),
              const SizedBox(height: LinguliaTokens.spaceMd),
              if (_lastResult != null)
                Text(
                  _lastResult!.correct
                      ? 'Correct!'
                      : 'Not quite. Correct answer: ${question.correctAnswer}',
                  style: TextStyle(
                    color: _lastResult!.correct
                        ? Colors.green.shade400
                        : scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: LinguliaTokens.spaceMd),
              if (_lastResult == null)
                FilledButton(
                  onPressed: _busy ? null : _check,
                  child: const Text('Check'),
                )
              else
                FilledButton(
                  onPressed: _busy ? null : _next,
                  child: Text(
                    _state.currentIndex >= exercise.questions.length - 1
                        ? 'Finish'
                        : 'Next',
                  ),
                ),
            ],
            const SizedBox(height: LinguliaTokens.spaceLg),
            Text(
              '${exercise.isSample ? 'Offline sample (mock)' : 'Generated by ${exercise.provider}'}'
              '${exercise.cached ? ' · cached' : ''}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

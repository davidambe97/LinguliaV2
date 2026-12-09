import 'package:flutter/material.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_engine.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Hangman play surface — letter keyboard with autosave / resume.
class HangmanScreen extends StatefulWidget {
  const HangmanScreen({
    super.key,
    required this.initialState,
    this.engine,
  });

  final HangmanSessionState initialState;
  final HangmanEngine? engine;

  @override
  State<HangmanScreen> createState() => _HangmanScreenState();
}

class _HangmanScreenState extends State<HangmanScreen> {
  late final HangmanEngine _engine;
  late HangmanSessionState _state;
  bool _busy = false;

  static const _rows = [
    'QWERTYUIOP',
    'ASDFGHJKL',
    'ZXCVBNM',
  ];

  @override
  void initState() {
    super.initState();
    _engine = widget.engine ?? HangmanEngine();
    _state = widget.initialState;
  }

  Future<void> _guess(String letter) async {
    if (_busy || _state.status != HangmanStatus.playing) return;
    setState(() => _busy = true);
    try {
      final next = await _engine.guessLetter(state: _state, letter: letter);
      if (!mounted) return;
      setState(() => _state = next);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revealHint() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final next = await _engine.revealHint(_state);
      if (!mounted) return;
      setState(() => _state = next);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final status = _state.status;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Hangman'),
      ),
      body: GradientShell(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${_state.languageCode} · ${_state.difficulty.label}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: LinguliaTokens.spaceMd),
                _Gallows(wrongCount: _state.wrongCount, maxWrong: _state.maxWrong),
                const SizedBox(height: LinguliaTokens.spaceMd),
                Text(
                  'Lives: ${_state.remainingLives} / ${_state.maxWrong}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: LinguliaTokens.spaceLg),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: _state.displaySlots
                      .map(
                        (slot) => SizedBox(
                          width: 28,
                          child: Text(
                            slot,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: LinguliaTokens.spaceMd),
                if (_state.defaults.hintAvailable &&
                    _state.hint != null &&
                    status == HangmanStatus.playing) ...[
                  if (_state.hintRevealed)
                    Text(
                      'Hint: ${_state.hint}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: scheme.primary,
                          ),
                    )
                  else
                    TextButton.icon(
                      onPressed: _busy ? null : _revealHint,
                      icon: const Icon(Icons.lightbulb_outline),
                      label: const Text('Reveal hint (lower mastery weight)'),
                    ),
                ],
                if (status != HangmanStatus.playing &&
                    _state.hintRevealed &&
                    _state.hint != null)
                  Text(
                    'Hint used: ${_state.hint}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.mutedText,
                        ),
                  ),
                if (status == HangmanStatus.won)
                  Padding(
                    padding: const EdgeInsets.only(top: LinguliaTokens.spaceMd),
                    child: Text(
                      _state.hintRevealed
                          ? 'Solved with hint — lighter mastery bump.'
                          : 'Verified! Full mastery credit applied.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.green.shade400,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (status == HangmanStatus.lost)
                  Padding(
                    padding: const EdgeInsets.only(top: LinguliaTokens.spaceMd),
                    child: Text(
                      'Out of lives. Word was ${_state.secretWord}.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const Spacer(),
                for (final row in [
                  ..._rows,
                  if (_state.extraKeyboardLetters.isNotEmpty)
                    _state.extraKeyboardLetters.join(),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: row.split('').map((letter) {
                        final guessed = _state.guessedLetters.contains(letter);
                        final correct = _state.secretLetters.contains(letter);
                        Color? bg;
                        if (guessed) {
                          bg = correct
                              ? Colors.green.withValues(alpha: 0.35)
                              : scheme.error.withValues(alpha: 0.35);
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: SizedBox(
                            width: 32,
                            height: 40,
                            child: Material(
                              color: bg ?? colors.cardFill,
                              borderRadius: BorderRadius.circular(8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: guessed ||
                                        status != HangmanStatus.playing ||
                                        _busy
                                    ? null
                                    : () => _guess(letter),
                                child: Center(
                                  child: Text(
                                    letter,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                const SizedBox(height: LinguliaTokens.spaceMd),
                if (status != HangmanStatus.playing)
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Back to Games Hub'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Gallows extends StatelessWidget {
  const _Gallows({required this.wrongCount, required this.maxWrong});

  final int wrongCount;
  final int maxWrong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stage = (wrongCount / maxWrong.clamp(1, 99)).clamp(0.0, 1.0);
    return SizedBox(
      height: 120,
      child: CustomPaint(
        painter: _GallowsPainter(
          stage: stage,
          color: scheme.onSurface,
          accent: scheme.primary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _GallowsPainter extends CustomPainter {
  _GallowsPainter({
    required this.stage,
    required this.color,
    required this.accent,
  });

  final double stage;
  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final baseY = size.height * 0.92;
    final poleX = size.width * 0.28;
    final topY = size.height * 0.12;

    canvas.drawLine(Offset(size.width * 0.12, baseY), Offset(size.width * 0.55, baseY), paint);
    canvas.drawLine(Offset(poleX, baseY), Offset(poleX, topY), paint);
    canvas.drawLine(Offset(poleX, topY), Offset(size.width * 0.62, topY), paint);
    canvas.drawLine(
      Offset(size.width * 0.62, topY),
      Offset(size.width * 0.62, topY + 16),
      paint,
    );

    final figurePaint = Paint()
      ..color = accent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final headCenter = Offset(size.width * 0.62, topY + 28);
    if (stage > 0.12) {
      canvas.drawCircle(headCenter, 12, figurePaint);
    }
    if (stage > 0.28) {
      canvas.drawLine(
        Offset(headCenter.dx, headCenter.dy + 12),
        Offset(headCenter.dx, headCenter.dy + 48),
        figurePaint,
      );
    }
    if (stage > 0.44) {
      canvas.drawLine(
        Offset(headCenter.dx, headCenter.dy + 22),
        Offset(headCenter.dx - 18, headCenter.dy + 38),
        figurePaint,
      );
    }
    if (stage > 0.60) {
      canvas.drawLine(
        Offset(headCenter.dx, headCenter.dy + 22),
        Offset(headCenter.dx + 18, headCenter.dy + 38),
        figurePaint,
      );
    }
    if (stage > 0.76) {
      canvas.drawLine(
        Offset(headCenter.dx, headCenter.dy + 48),
        Offset(headCenter.dx - 16, headCenter.dy + 72),
        figurePaint,
      );
    }
    if (stage > 0.90) {
      canvas.drawLine(
        Offset(headCenter.dx, headCenter.dy + 48),
        Offset(headCenter.dx + 16, headCenter.dy + 72),
        figurePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GallowsPainter oldDelegate) =>
      oldDelegate.stage != stage ||
      oldDelegate.color != color ||
      oldDelegate.accent != accent;
}

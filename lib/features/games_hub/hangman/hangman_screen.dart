import 'dart:math';

import 'package:flutter/material.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_engine.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speak_button.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Hangman play surface — meaning hint, powers, letter keyboard.
///
/// Letter / power taps always update local board state first so unsigned
/// web previews stay playable. When [engine] is provided (signed-in Games
/// Hub), moves are also persisted through the engine.
class HangmanScreen extends StatefulWidget {
  const HangmanScreen({
    super.key,
    required this.initialState,
    this.engine,
    this.onExit,
    this.random,
  });

  final HangmanSessionState initialState;
  final HangmanEngine? engine;

  /// Used when this route cannot [Navigator.pop] (unsigned preview home).
  final VoidCallback? onExit;

  /// Injected for deterministic letter-reveal in tests.
  final Random? random;

  @override
  State<HangmanScreen> createState() => _HangmanScreenState();
}

class _HangmanScreenState extends State<HangmanScreen> {
  late HangmanSessionState _state;
  late final Random _random;
  bool _busy = false;

  static const _rows = [
    'QWERTYUIOP',
    'ASDFGHJKL',
    'ZXCVBNM',
  ];

  bool get _hasEngine => widget.engine != null;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    _random = widget.random ?? Random();
  }

  Future<void> _guess(String letter) async {
    if (_busy || _state.status != HangmanStatus.playing) return;
    if (_state.guessedLetters.contains(letter.trim().toUpperCase())) return;

    setState(() => _busy = true);
    try {
      if (_hasEngine) {
        try {
          final next = await widget.engine!.guessLetter(
            state: _state,
            letter: letter,
          );
          if (!mounted) return;
          setState(() => _state = next);
          return;
        } catch (_) {
          _showSaveError();
          return;
        }
      }
      final local = _state.applyGuess(letter);
      if (!mounted) return;
      if (!identical(local, _state)) {
        setState(() => _state = local);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revealLetter() async {
    if (_busy || !_state.canRevealLetter) return;

    setState(() => _busy = true);
    try {
      if (_hasEngine) {
        try {
          final next = await widget.engine!.revealLetter(_state);
          if (!mounted) return;
          setState(() => _state = next);
          return;
        } catch (_) {
          _showSaveError();
          return;
        }
      }
      final local = _state.applyRevealLetter(_random);
      if (!mounted) return;
      if (!identical(local, _state)) {
        setState(() => _state = local);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revealContext() async {
    if (_busy || !_state.canRevealContext) return;

    setState(() => _busy = true);
    try {
      if (_hasEngine) {
        try {
          final next = await widget.engine!.revealContext(_state);
          if (!mounted) return;
          setState(() => _state = next);
          return;
        } catch (_) {
          _showSaveError();
          return;
        }
      }
      final local = _state.applyRevealContext();
      if (!mounted) return;
      if (!identical(local, _state)) {
        setState(() => _state = local);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showSaveError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not save your move. Try again.')),
    );
  }

  void _backToHub() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    widget.onExit?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final status = _state.status;
    final language = languageDisplayName(_state.languageCode);
    final savedHint = _state.hint?.trim();
    final oldHintPrefix = '${_state.languageCode} word · ';
    final meaning = (_state.hint?.trim().isNotEmpty ?? false)
        ? savedHint!.startsWith(oldHintPrefix)
            ? '$language${savedHint.substring(_state.languageCode.length)}'
            : savedHint
        : '$language word · ${_state.secretWord.length} letters';
    final contextBlurb = _state.contextBlurb?.replaceAllMapped(
      RegExp(r'^(Language|List): ([^\r\n]+)', multiLine: true),
      (match) {
        final label = match[1]!;
        var code = match[2]!;
        if (label == 'List' && code.endsWith('phrases')) {
          code = code.substring(0, code.length - 'phrases'.length);
        }
        final name =
            label == 'List' && code == GameLaunchConfig.allCollectionsKey
                ? 'All collections'
                : languageDisplayName(code);
        return '$label: $name';
      },
    );
    final canExit = Navigator.of(context).canPop() || widget.onExit != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Hangman'),
        leading: canExit
            ? IconButton(
                key: const Key('hangman_back'),
                tooltip: 'Back to Games Hub',
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: _busy ? null : _backToHub,
              )
            : const LearnHomeButton(),
      ),
      body: GradientShell(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '$language · ${_state.difficulty.label}',
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: colors.mutedText,
                                  ),
                        ),
                        const SizedBox(height: LinguliaTokens.spaceSm),
                        Semantics(
                          label: 'Meaning hint',
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: LinguliaTokens.spaceMd,
                              vertical: LinguliaTokens.spaceSm,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: scheme.primary.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'Meaning',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: scheme.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  meaning,
                                  key: const Key('hangman_meaning_hint'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: LinguliaTokens.spaceMd),
                        _Gallows(
                          wrongCount: _state.wrongCount,
                          maxWrong: _state.maxWrong,
                        ),
                        const SizedBox(height: LinguliaTokens.spaceMd),
                        Text(
                          key: const Key('hangman_lives'),
                          'Lives: ${_state.remainingLives} / ${_state.maxWrong}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: LinguliaTokens.spaceLg),
                        Wrap(
                          key: const Key('hangman_slots'),
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: _state.displaySlots
                              .map(
                                (slot) => SizedBox(
                                  width: slot == ' ' ? 10 : 24,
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
                        if (status == HangmanStatus.playing) ...[
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                key: const Key('hangman_power_reveal_letter'),
                                onPressed: _busy ||
                                        _state.letterRevealUsed ||
                                        !_state.canRevealLetter
                                    ? null
                                    : _revealLetter,
                                icon: const Icon(
                                  Icons.font_download_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _state.letterRevealUsed
                                      ? 'Letter used'
                                      : 'Reveal 1 letter',
                                ),
                              ),
                              OutlinedButton.icon(
                                key: const Key('hangman_power_word_context'),
                                onPressed: _busy ||
                                        _state.contextRevealed ||
                                        !_state.canRevealContext
                                    ? null
                                    : _revealContext,
                                icon: const Icon(
                                  Icons.menu_book_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _state.contextRevealed
                                      ? 'Context used'
                                      : 'Word context',
                                ),
                              ),
                            ],
                          ),
                          if (_state.difficulty == GameDifficulty.advanced)
                            const Text('One optional power per phrase.',
                                textAlign: TextAlign.center),
                          if (_state.contextRevealed &&
                              (_state.contextBlurb?.trim().isNotEmpty ??
                                  false)) ...[
                            const SizedBox(height: LinguliaTokens.spaceSm),
                            Text(
                              contextBlurb!,
                              key: const Key('hangman_context_blurb'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: colors.mutedText,
                                  ),
                            ),
                          ],
                        ],
                        if (status != HangmanStatus.playing &&
                            _state.contextRevealed &&
                            (_state.contextBlurb?.trim().isNotEmpty ?? false))
                          Text(
                            contextBlurb!,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: colors.mutedText,
                                ),
                          ),
                        if (status == HangmanStatus.won)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: LinguliaTokens.spaceMd,
                            ),
                            child: Text(
                              key: const Key('hangman_won'),
                              _state.powerAssisted
                                  ? 'Solved with a power — lighter mastery bump.'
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
                            padding: const EdgeInsets.only(
                              top: LinguliaTokens.spaceMd,
                            ),
                            child: Text(
                              key: const Key('hangman_lost'),
                              'Out of lives. Answer: ${_state.secretWord}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: scheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (status != HangmanStatus.playing)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: LinguliaTokens.spaceSm,
                            ),
                            child: Center(
                              child: PhraseSpeakButton(
                                key: const Key('hangman_phrase_speaker'),
                                text: _state.secretWord,
                                languageCode: _state.languageCode,
                                tooltip: 'Play answer',
                              ),
                            ),
                          ),
                        // Keep Back reachable without scrolling past the keyboard.
                        if (canExit && status != HangmanStatus.playing) ...[
                          const SizedBox(height: LinguliaTokens.spaceMd),
                          ElevatedButton(
                            key: const Key('hangman_back_hub'),
                            onPressed: _busy ? null : _backToHub,
                            child: const Text('Back to Games Hub'),
                          ),
                        ],
                        const Spacer(),
                        for (final row in [
                          for (final row in _rows) row.split(''),
                          for (var i = 0;
                              i < _state.extraKeyboardLetters.length;
                              i += 9)
                            _state.extraKeyboardLetters.skip(i).take(9),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            // Scale the QWERTY row down on narrow phones so a
                            // 10-key row (10×36) cannot RIGHT OVERFLOW content.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: row.map((letter) {
                                  final guessed =
                                      _state.guessedLetters.contains(letter);
                                  final correct =
                                      _state.secretLetters.contains(letter);
                                  Color? bg;
                                  if (guessed) {
                                    bg = correct
                                        ? Colors.green.withValues(alpha: 0.35)
                                        : scheme.error.withValues(alpha: 0.35);
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: SizedBox(
                                      width: 32,
                                      height: 40,
                                      child: Material(
                                        color: bg ?? colors.cardFill,
                                        borderRadius: BorderRadius.circular(8),
                                        child: InkWell(
                                          key: Key('hangman_key_$letter'),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          onTap: guessed ||
                                                  status !=
                                                      HangmanStatus.playing ||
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
                          ),
                        const SizedBox(height: LinguliaTokens.spaceMd),
                        if (canExit && status == HangmanStatus.playing)
                          OutlinedButton(
                            key: const Key('hangman_back_hub'),
                            onPressed: _busy ? null : _backToHub,
                            child: const Text('Back to Games Hub'),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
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

    canvas.drawLine(Offset(size.width * 0.12, baseY),
        Offset(size.width * 0.55, baseY), paint);
    canvas.drawLine(Offset(poleX, baseY), Offset(poleX, topY), paint);
    canvas.drawLine(
        Offset(poleX, topY), Offset(size.width * 0.62, topY), paint);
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

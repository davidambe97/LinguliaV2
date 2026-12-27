import 'package:flutter/material.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_engine.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_state.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Word Sudoku play surface — grid + symbol picker with session restore.
class WordSudokuScreen extends StatefulWidget {
  const WordSudokuScreen({
    super.key,
    required this.initialState,
    this.engine,
    this.onExit,
  });

  final WordSudokuSessionState initialState;
  final WordSudokuEngine? engine;

  /// Used when this route cannot [Navigator.pop] (unsigned preview home).
  final VoidCallback? onExit;

  @override
  State<WordSudokuScreen> createState() => _WordSudokuScreenState();
}

class _WordSudokuScreenState extends State<WordSudokuScreen> {
  late final WordSudokuEngine _engine;
  late WordSudokuSessionState _state;
  int? _selectedRow;
  int? _selectedCol;
  bool _busy = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _engine = widget.engine ?? WordSudokuEngine();
    _state = widget.initialState;
  }

  Future<void> _selectCell(int row, int col) async {
    if (_state.givenMask[row][col]) return;
    if (_state.status == WordSudokuStatus.solved) return;
    setState(() {
      _selectedRow = row;
      _selectedCol = col;
      _statusMessage = null;
    });
  }

  Future<void> _placeSymbol(String symbol) async {
    if (_busy || _selectedRow == null || _selectedCol == null) return;
    if (_state.status == WordSudokuStatus.solved) return;
    setState(() => _busy = true);
    try {
      final next = await _engine.setCell(
        state: _state,
        row: _selectedRow!,
        col: _selectedCol!,
        value: symbol,
      );
      if (!mounted) return;
      setState(() {
        _state = next;
        if (next.status == WordSudokuStatus.solved) {
          _statusMessage = 'Solved! Mastery updated for grid words.';
          _selectedRow = null;
          _selectedCol = null;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearCell() async {
    if (_selectedRow == null || _selectedCol == null) return;
    await _placeSymbol('');
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await _engine.checkBoard(_state);
      if (!mounted) return;
      setState(() {
        _state = result.state;
        if (result.allCorrect) {
          _statusMessage = 'Perfect — unique solution matched.';
        } else if (result.mistakes == 0) {
          _statusMessage = 'No mistakes yet — keep filling empty cells.';
        } else {
          _statusMessage = '${result.mistakes} incorrect cell(s).';
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _backToHub() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    widget.onExit?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final size = _state.size;
    final canExit = Navigator.of(context).canPop() || widget.onExit != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Word Sudoku'),
        leading: canExit
            ? IconButton(
                key: const Key('sudoku_back'),
                tooltip: 'Back to Games Hub',
                icon: const Icon(Icons.arrow_back),
                onPressed: _backToHub,
              )
            : const LearnHomeButton(),
        actions: [
          IconButton(
            tooltip: 'Check',
            onPressed: _busy ? null : _check,
            icon: const Icon(Icons.fact_check_outlined),
          ),
        ],
      ),
      body: GradientShell(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${languageDisplayName(_state.languageCode)} · ${_state.difficulty.label} · $size×$size',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: LinguliaTokens.spaceSm),
                Text(
                  'Fill so each row, column, and ${_state.boxRows}×${_state.boxCols} '
                  'box contains each word once.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: LinguliaTokens.spaceMd),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.cardFill,
                          borderRadius:
                              BorderRadius.circular(LinguliaTokens.radiusMd),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: 0.4),
                          ),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final cell = constraints.maxWidth / size;
                            return Stack(
                              children: [
                                for (var r = 0; r < size; r++)
                                  for (var c = 0; c < size; c++)
                                    Positioned(
                                      left: c * cell,
                                      top: r * cell,
                                      width: cell,
                                      height: cell,
                                      child: _SudokuCell(
                                        value: _state.board[r][c],
                                        given: _state.givenMask[r][c],
                                        selected: _selectedRow == r &&
                                            _selectedCol == c,
                                        thickRight:
                                            (c + 1) % _state.boxCols == 0 &&
                                                c != size - 1,
                                        thickBottom:
                                            (r + 1) % _state.boxRows == 0 &&
                                                r != size - 1,
                                        onTap: () => _selectCell(r, c),
                                      ),
                                    ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                if (_statusMessage != null) ...[
                  const SizedBox(height: LinguliaTokens.spaceSm),
                  Text(
                    _statusMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _state.status == WordSudokuStatus.solved
                          ? Colors.green.shade400
                          : scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: LinguliaTokens.spaceMd),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ..._state.symbols.map(
                      (symbol) => ActionChip(
                        label: Text(symbol),
                        onPressed: _busy ||
                                _selectedRow == null ||
                                _state.status == WordSudokuStatus.solved
                            ? null
                            : () => _placeSymbol(symbol),
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.backspace_outlined, size: 16),
                      label: const Text('Clear'),
                      onPressed: _busy ||
                              _selectedRow == null ||
                              _state.status == WordSudokuStatus.solved
                          ? null
                          : _clearCell,
                    ),
                  ],
                ),
                const SizedBox(height: LinguliaTokens.spaceMd),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : _check,
                        child: const Text('Check'),
                      ),
                    ),
                    const SizedBox(width: LinguliaTokens.spaceSm),
                    Expanded(
                      child: ElevatedButton(
                        onPressed:
                            canExit ? _backToHub : () => goToLearnHome(context),
                        child: Text(
                          _state.status == WordSudokuStatus.solved
                              ? 'Back to Games Hub'
                              : 'Save & exit',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SudokuCell extends StatelessWidget {
  const _SudokuCell({
    required this.value,
    required this.given,
    required this.selected,
    required this.thickRight,
    required this.thickBottom,
    required this.onTap,
  });

  final String value;
  final bool given;
  final bool selected;
  final bool thickRight;
  final bool thickBottom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.18)
          : given
              ? scheme.surface.withValues(alpha: 0.35)
              : Colors.transparent,
      child: InkWell(
        onTap: given ? null : onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(
                color: scheme.onSurface.withValues(alpha: 0.35),
                width: thickRight ? 2.2 : 0.6,
              ),
              bottom: BorderSide(
                color: scheme.onSurface.withValues(alpha: 0.35),
                width: thickBottom ? 2.2 : 0.6,
              ),
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: given ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

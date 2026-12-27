import 'package:flutter/material.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_engine.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_state.dart';
import 'package:LingoMate/features/phrase_management/phrase_speak_button.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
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
  WordSudokuEngine? get _engine => widget.engine;
  late WordSudokuSessionState _state;
  int? _selectedRow;
  int? _selectedCol;
  bool _busy = false;
  bool _showTranslations = true;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
  }

  void _selectCell(int row, int col) {
    if (_busy) return;
    setState(() {
      _selectedRow = row;
      _selectedCol = col;
      _statusMessage = null;
    });
  }

  Future<void> _placeSymbol(String symbol) async {
    if (_busy || _selectedRow == null || _selectedCol == null) return;
    if (_state.givenMask[_selectedRow!][_selectedCol!]) return;
    if (_state.status == WordSudokuStatus.solved) return;
    setState(() => _busy = true);
    try {
      final next = await _engine?.setCell(
            state: _state,
            row: _selectedRow!,
            col: _selectedCol!,
            value: symbol,
          ) ??
          _state.withCell(_selectedRow!, _selectedCol!, symbol);
      if (!mounted) return;
      setState(() {
        _state = next;
        _statusMessage = null;
      });
    } catch (_) {
      if (mounted)
        setState(() => _statusMessage = 'Could not save your move. Try again.');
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
      final result = await _engine?.checkBoard(_state) ?? _checkPreview();
      if (!mounted) return;
      setState(() {
        _state = result.state;
        if (result.allCorrect) {
          _statusMessage = 'Solved! Every word is in the right place.';
          _selectedRow = null;
          _selectedCol = null;
        } else if (result.mistakes == 0) {
          _statusMessage = 'No mistakes yet — keep filling empty cells.';
        } else {
          _statusMessage = result.mistakes == 1
              ? '1 incorrect cell.'
              : '${result.mistakes} incorrect cells.';
        }
      });
    } catch (_) {
      if (mounted)
        setState(
            () => _statusMessage = 'Could not check the board. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  ({WordSudokuSessionState state, bool allCorrect, int mistakes})
      _checkPreview() {
    final solved = _state.isSolved;
    return (
      state: solved ? _state.copyWith(completed: true) : _state,
      allCorrect: solved,
      mistakes: [
        for (var r = 0; r < _state.size; r++)
          for (var c = 0; c < _state.size; c++)
            if (_state.board[r][c].isNotEmpty &&
                _state.board[r][c] != _state.solution[r][c])
              1,
      ].length,
    );
  }

  void _backToHub() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    widget.onExit?.call();
  }

  Future<void> _saveAndExit() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!_state.completed) await _engine?.saveSession(_state);
      if (!mounted) return;
      if (Navigator.of(context).canPop() || widget.onExit != null) {
        _backToHub();
      } else {
        goToLearnHome(context);
      }
    } catch (_) {
      if (mounted)
        setState(
            () => _statusMessage = 'Could not save the puzzle. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showRules() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('How to play'),
        content: Text(
          'Use each word once per row, column and ${_state.boxRows}×${_state.boxCols} box. '
          'Choose an empty cell, then tap a word tile. Use Check to validate your answers.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Got it')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final size = _state.size;
    final canExit = Navigator.of(context).canPop() || widget.onExit != null;
    final light = scheme.brightness == Brightness.light;
    final boardColor = light ? Colors.white : scheme.surface;
    final lineColor = scheme.primary.withValues(alpha: 0.26);
    final boxColor = light ? const Color(0xFF6D5B91) : scheme.onSurface;
    final playing = _state.status == WordSudokuStatus.playing;
    final selectedEditable = _selectedRow != null &&
        _selectedCol != null &&
        !_state.givenMask[_selectedRow!][_selectedCol!];
    final canPlace = playing && !_busy && selectedEditable;
    final canClear =
        canPlace && _state.board[_selectedRow!][_selectedCol!].isNotEmpty;
    const pill = StadiumBorder();

    return Scaffold(
      backgroundColor: light
          ? LinguliaTokens.brandLavender
          : Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Word Sudoku'),
        leading: canExit
            ? IconButton(
                key: const Key('sudoku_back'),
                tooltip: 'Back to Games Hub',
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: _busy ? null : _backToHub,
              )
            : const LearnHomeButton(),
        actions: [
          IconButton(
            tooltip: 'Grid rules',
            onPressed: _showRules,
            icon: const Icon(Icons.grid_on_rounded, size: 21),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${_state.difficulty.label} · $size×$size',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colors.mutedText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Use each word once per row, column and box.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.mutedText,
                        ),
                  ),
                  const SizedBox(height: 12),
                  AspectRatio(
                    aspectRatio: size == 9 ? 1.10 : 1.24,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: boardColor,
                          border: Border.all(color: lineColor),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth / size;
                            final height = constraints.maxHeight / size;
                            return Stack(
                              children: [
                                for (var r = 0; r < size; r++)
                                  for (var c = 0; c < size; c++)
                                    Positioned(
                                      left: c * width,
                                      top: r * height,
                                      width: width,
                                      height: height,
                                      child: _SudokuCell(
                                        key: Key('sudoku_cell_${r}_$c'),
                                        label: 'Row ${r + 1}, column ${c + 1}',
                                        value: _state.board[r][c],
                                        given: _state.givenMask[r][c],
                                        lastRow: r == size - 1,
                                        lastColumn: c == size - 1,
                                        lineColor: lineColor,
                                        boxColor: boxColor,
                                        selected: _selectedRow == r &&
                                            _selectedCol == c,
                                        thickRight:
                                            (c + 1) % _state.boxCols == 0 &&
                                                c != size - 1,
                                        thickBottom:
                                            (r + 1) % _state.boxRows == 0 &&
                                                r != size - 1,
                                        onTap: playing
                                            ? () => _selectCell(r, c)
                                            : null,
                                      ),
                                    ),
                              ],
                            );
                          },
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
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: const Text('Show translations'),
                    dense: true,
                    value: _showTranslations,
                    onChanged: (show) =>
                        setState(() => _showTranslations = show),
                  ),
                  GridView.count(
                    crossAxisCount: size == 4 ? 2 : 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisExtent: 53,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    children: [
                      for (final symbol in _state.symbols)
                        OutlinedButton(
                          key: ValueKey('sudoku_word_$symbol'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: boardColor,
                            disabledBackgroundColor: boardColor,
                            side: BorderSide(color: lineColor),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 3),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed:
                              canPlace ? () => _placeSymbol(symbol) : null,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(symbol,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w800)),
                              if (_showTranslations)
                                Text(
                                    _state.meanings[symbol] ??
                                        'No saved meaning',
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: colors.mutedText,
                                        fontSize: 11,
                                        height: 1.1)),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_selectedRow != null &&
                      _selectedCol != null &&
                      _state.board[_selectedRow!][_selectedCol!]
                          .trim()
                          .isNotEmpty)
                    Center(
                      child: PhraseSpeakButton(
                        key: const Key('sudoku_phrase_speaker'),
                        text: _state.board[_selectedRow!][_selectedCol!],
                        languageCode: _state.languageCode,
                        tooltip: 'Play selected word',
                      ),
                    ),
                  const SizedBox(height: 8),
                  Center(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.backspace_outlined, size: 16),
                      label: const Text('Clear'),
                      style: OutlinedButton.styleFrom(
                        shape: pill,
                        backgroundColor: boardColor,
                        side: BorderSide(color: lineColor),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: canClear ? _clearCell : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(shape: pill),
                          onPressed: _busy || !playing ? null : _check,
                          child: const Text('Check'),
                        ),
                      ),
                      const SizedBox(width: LinguliaTokens.spaceSm),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            shape: pill,
                            side: BorderSide(color: scheme.primary),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: _busy ? null : _saveAndExit,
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
      ),
    );
  }
}

class _SudokuCell extends StatelessWidget {
  const _SudokuCell({
    super.key,
    required this.label,
    required this.value,
    required this.given,
    required this.selected,
    required this.thickRight,
    required this.thickBottom,
    required this.lastRow,
    required this.lastColumn,
    required this.lineColor,
    required this.boxColor,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool given;
  final bool selected;
  final bool thickRight;
  final bool thickBottom;
  final bool lastRow;
  final bool lastColumn;
  final Color lineColor;
  final Color boxColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label:
          '$label, ${value.isEmpty ? 'empty' : value}${given ? ', given' : ''}',
      button: onTap != null,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                right: lastColumn
                    ? BorderSide.none
                    : BorderSide(
                        color: thickRight ? boxColor : lineColor,
                        width: thickRight ? 2.2 : 0.7,
                      ),
                bottom: lastRow
                    ? BorderSide.none
                    : BorderSide(
                        color: thickBottom ? boxColor : lineColor,
                        width: thickBottom ? 2.2 : 0.7,
                      ),
              ),
            ),
            child: Container(
              margin: selected ? const EdgeInsets.all(1) : null,
              decoration: selected
                  ? BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.17),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: scheme.primary, width: 1.6),
                    )
                  : null,
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: given ? scheme.onSurface : scheme.primary,
                      fontWeight: given ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 14,
                    ),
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

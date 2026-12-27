import 'dart:math';

/// Generates uniquely solvable Word Sudoku grids over a symbol list.
///
/// Symbols are vocabulary surface forms (or short labels). Grid sizes:
/// 4 (2×2 boxes), 6 (2×3 boxes), 9 (3×3 boxes).
class WordSudokuGenerator {
  WordSudokuGenerator({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// Returns a puzzle board + solution, or null if generation fails.
  WordSudokuPuzzle? generate({
    required List<String> symbols,
    required int size,
    required int boxRows,
    required int boxCols,
    required double clueRatio,
    int maxAttempts = 12,
  }) {
    if (!_validSymbols(symbols, size, boxRows, boxCols)) return null;
    if (!clueRatio.isFinite || clueRatio <= 0 || clueRatio >= 1) return null;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final solution = _generateFilled(symbols, size, boxRows, boxCols);

      final puzzle = _carveUnique(
        solution: solution,
        symbols: symbols,
        size: size,
        boxRows: boxRows,
        boxCols: boxCols,
        clueRatio: clueRatio,
      );
      if (puzzle != null) return puzzle;
    }
    return null;
  }

  List<List<String>> _generateFilled(
    List<String> symbols,
    int size,
    int boxRows,
    int boxCols,
  ) {
    final order = List<String>.from(symbols)..shuffle(_random);
    List<int> shuffled(int count) =>
        List<int>.generate(count, (i) => i)..shuffle(_random);

    List<int> permuteGroups(int groupSize) => [
          for (final group in shuffled(size ~/ groupSize))
            for (final offset in shuffled(groupSize))
              group * groupSize + offset,
        ];

    final rows = permuteGroups(boxRows);
    final cols = permuteGroups(boxCols);
    return [
      for (final r in rows)
        [
          for (final c in cols)
            order[(boxCols * (r % boxRows) + r ~/ boxRows + c) % size],
        ],
    ];
  }

  bool _validSymbols(List<String> symbols, int size, int boxRows, int boxCols) {
    if (boxRows <= 0 || boxCols <= 0 || size <= 1 || size > 9) return false;
    if (boxRows * boxCols != size || symbols.length != size) return false;
    final seen = <String>{};
    for (final symbol in symbols) {
      if (symbol.trim().isEmpty || !seen.add(symbol.trim().toLowerCase())) {
        return false;
      }
    }
    return true;
  }

  WordSudokuPuzzle? _carveUnique({
    required List<List<String>> solution,
    required List<String> symbols,
    required int size,
    required int boxRows,
    required int boxCols,
    required double clueRatio,
  }) {
    final puzzle =
        solution.map((row) => List<String>.from(row)).toList(growable: false);
    final cells = <(int, int)>[
      for (var r = 0; r < size; r++)
        for (var c = 0; c < size; c++) (r, c),
    ]..shuffle(_random);

    final targetClues =
        (size * size * clueRatio).round().clamp(size, size * size - 1);
    var filled = size * size;

    for (final (r, c) in cells) {
      if (filled <= targetClues) break;
      final backup = puzzle[r][c];
      puzzle[r][c] = '';
      final count = countSolutions(
        board: puzzle,
        symbols: symbols,
        size: size,
        boxRows: boxRows,
        boxCols: boxCols,
        limit: 2,
      );
      if (count != 1) {
        puzzle[r][c] = backup;
      } else {
        filled--;
      }
    }

    // Ensure uniqueness after carving.
    final solutions = countSolutions(
      board: puzzle,
      symbols: symbols,
      size: size,
      boxRows: boxRows,
      boxCols: boxCols,
      limit: 2,
    );
    if (solutions != 1) return null;

    final givenMask = List.generate(
      size,
      (r) => List.generate(size, (c) => puzzle[r][c].isNotEmpty),
    );

    return WordSudokuPuzzle(
      board: puzzle,
      solution: solution,
      givenMask: givenMask,
      symbols: List<String>.from(symbols),
    );
  }

  /// Counts solutions up to [limit] (used to enforce uniqueness).
  int countSolutions({
    required List<List<String>> board,
    required List<String> symbols,
    required int size,
    required int boxRows,
    required int boxCols,
    int limit = 2,
  }) {
    if (!_validSymbols(symbols, size, boxRows, boxCols) ||
        limit < 1 ||
        board.length != size ||
        board.any((row) => row.length != size)) {
      return 0;
    }
    final bits = {for (var i = 0; i < size; i++) symbols[i]: 1 << i};
    final rows = List.filled(size, 0);
    final cols = List.filled(size, 0);
    final boxes = List.filled(size, 0);
    final empty = <(int, int, int)>[];
    final all = (1 << size) - 1;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final b = (r ~/ boxRows) * (size ~/ boxCols) + c ~/ boxCols;
        final value = board[r][c];
        if (value.isEmpty) {
          empty.add((r, c, b));
        } else {
          final bit = bits[value];
          if (bit == null || ((rows[r] | cols[c] | boxes[b]) & bit) != 0) {
            return 0;
          }
          rows[r] |= bit;
          cols[c] |= bit;
          boxes[b] |= bit;
        }
      }
    }

    var count = 0;
    int options((int, int, int) cell) =>
        all & ~(rows[cell.$1] | cols[cell.$2] | boxes[cell.$3]);

    bool search(int depth) {
      if (depth == empty.length) {
        count++;
        return count >= limit;
      }

      var best = depth;
      var fewest = size + 1;
      var candidates = 0;
      for (var i = depth; i < empty.length; i++) {
        final available = options(empty[i]);
        if (available == 0) return false;
        var choices = 0;
        for (var mask = available; mask != 0; mask &= mask - 1) {
          choices++;
        }
        if (choices < fewest) {
          best = i;
          fewest = choices;
          candidates = available;
          if (fewest == 1) break;
        }
      }
      final (r, c, b) = empty[best];
      empty[best] = empty[depth];
      empty[depth] = (r, c, b);
      var stop = false;
      for (var mask = candidates; mask != 0 && !stop; mask &= mask - 1) {
        final bit = mask & -mask;
        rows[r] |= bit;
        cols[c] |= bit;
        boxes[b] |= bit;
        stop = search(depth + 1);
        rows[r] ^= bit;
        cols[c] ^= bit;
        boxes[b] ^= bit;
      }
      empty[depth] = empty[best];
      empty[best] = (r, c, b);
      return stop;
    }

    search(0);
    return count;
  }
}

class WordSudokuPuzzle {
  const WordSudokuPuzzle({
    required this.board,
    required this.solution,
    required this.givenMask,
    required this.symbols,
  });

  final List<List<String>> board;
  final List<List<String>> solution;
  final List<List<bool>> givenMask;
  final List<String> symbols;
}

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
    if (symbols.length != size) return null;
    if (boxRows * boxCols != size) return null;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final solution = _generateFilled(symbols, size, boxRows, boxCols);
      if (solution == null) continue;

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

  List<List<String>>? _generateFilled(
    List<String> symbols,
    int size,
    int boxRows,
    int boxCols,
  ) {
    final board = List.generate(size, (_) => List.filled(size, ''));
    final order = List<String>.from(symbols)..shuffle(_random);
    if (_fill(board, 0, 0, order, size, boxRows, boxCols)) {
      return board.map((row) => List<String>.from(row)).toList();
    }
    return null;
  }

  bool _fill(
    List<List<String>> board,
    int row,
    int col,
    List<String> symbols,
    int size,
    int boxRows,
    int boxCols,
  ) {
    if (row == size) return true;
    final nextRow = col == size - 1 ? row + 1 : row;
    final nextCol = col == size - 1 ? 0 : col + 1;

    final candidates = List<String>.from(symbols)..shuffle(_random);
    for (final symbol in candidates) {
      if (_canPlace(board, row, col, symbol, size, boxRows, boxCols)) {
        board[row][col] = symbol;
        if (_fill(board, nextRow, nextCol, symbols, size, boxRows, boxCols)) {
          return true;
        }
        board[row][col] = '';
      }
    }
    return false;
  }

  bool _canPlace(
    List<List<String>> board,
    int row,
    int col,
    String symbol,
    int size,
    int boxRows,
    int boxCols,
  ) {
    for (var c = 0; c < size; c++) {
      if (board[row][c] == symbol) return false;
    }
    for (var r = 0; r < size; r++) {
      if (board[r][col] == symbol) return false;
    }
    final startRow = (row ~/ boxRows) * boxRows;
    final startCol = (col ~/ boxCols) * boxCols;
    for (var r = startRow; r < startRow + boxRows; r++) {
      for (var c = startCol; c < startCol + boxCols; c++) {
        if (board[r][c] == symbol) return false;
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

    final targetClues = (size * size * clueRatio).round().clamp(size, size * size);
    var filled = size * size;

    for (final (r, c) in cells) {
      if (filled <= targetClues) break;
      final backup = puzzle[r][c];
      puzzle[r][c] = '';
      final count = countSolutions(
        board: puzzle.map((row) => List<String>.from(row)).toList(),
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
      board: puzzle.map((row) => List<String>.from(row)).toList(),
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
    var count = 0;

    bool search() {
      int? emptyR;
      int? emptyC;
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          if (board[r][c].isEmpty) {
            emptyR = r;
            emptyC = c;
            break;
          }
        }
        if (emptyR != null) break;
      }
      if (emptyR == null) {
        count++;
        return count >= limit;
      }

      for (final symbol in symbols) {
        if (_canPlace(board, emptyR, emptyC!, symbol, size, boxRows, boxCols)) {
          board[emptyR][emptyC] = symbol;
          final stop = search();
          board[emptyR][emptyC] = '';
          if (stop) return true;
        }
      }
      return false;
    }

    search();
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

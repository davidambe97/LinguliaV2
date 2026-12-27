import 'package:LingoMate/engines/game/game_config.dart';

enum WordSudokuStatus { playing, solved }

/// Serializable Word Sudoku session (grid restore payload).
class WordSudokuSessionState {
  const WordSudokuSessionState({
    required this.sessionId,
    required this.size,
    required this.boxRows,
    required this.boxCols,
    required this.symbols,
    this.meanings = const {},
    required this.vocabularyIds,
    required this.board,
    required this.solution,
    required this.givenMask,
    this.userId,
    this.difficulty = GameDifficulty.medium,
    this.collectionKey = GameLaunchConfig.allCollectionsKey,
    this.languageCode = 'General',
    this.startedAt,
    this.completed = false,
    this.masteryRecorded = false,
  });

  final String sessionId;

  /// Auth uid that owns this round (cross-account restore rejected).
  final String? userId;
  final int size;
  final int boxRows;
  final int boxCols;

  /// Unique words used as Sudoku symbols (length == [size]).
  final List<String> symbols;
  final Map<String, String> meanings;

  /// Vocabulary ids aligned with [symbols].
  final List<String> vocabularyIds;

  /// Current player board ('' = empty).
  final List<List<String>> board;
  final List<List<String>> solution;
  final List<List<bool>> givenMask;
  final GameDifficulty difficulty;
  final String collectionKey;
  final String languageCode;
  final DateTime? startedAt;
  final bool completed;
  final bool masteryRecorded;

  bool get isSolved {
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (board[r][c] != solution[r][c]) return false;
      }
    }
    return true;
  }

  WordSudokuStatus get status => completed && isSolved
      ? WordSudokuStatus.solved
      : WordSudokuStatus.playing;

  int get filledCount {
    var n = 0;
    for (final row in board) {
      for (final cell in row) {
        if (cell.isNotEmpty) n++;
      }
    }
    return n;
  }

  WordSudokuSessionState copyWith({
    String? sessionId,
    String? userId,
    int? size,
    int? boxRows,
    int? boxCols,
    List<String>? symbols,
    Map<String, String>? meanings,
    List<String>? vocabularyIds,
    List<List<String>>? board,
    List<List<String>>? solution,
    List<List<bool>>? givenMask,
    GameDifficulty? difficulty,
    String? collectionKey,
    String? languageCode,
    DateTime? startedAt,
    bool? completed,
    bool? masteryRecorded,
  }) {
    return WordSudokuSessionState(
      sessionId: sessionId ?? this.sessionId,
      userId: userId ?? this.userId,
      size: size ?? this.size,
      boxRows: boxRows ?? this.boxRows,
      boxCols: boxCols ?? this.boxCols,
      symbols: symbols ?? this.symbols,
      meanings: meanings ?? this.meanings,
      vocabularyIds: vocabularyIds ?? this.vocabularyIds,
      board: board ?? this.board,
      solution: solution ?? this.solution,
      givenMask: givenMask ?? this.givenMask,
      difficulty: difficulty ?? this.difficulty,
      collectionKey: collectionKey ?? this.collectionKey,
      languageCode: languageCode ?? this.languageCode,
      startedAt: startedAt ?? this.startedAt,
      completed: completed ?? this.completed,
      masteryRecorded: masteryRecorded ?? this.masteryRecorded,
    );
  }

  WordSudokuSessionState withCell(int row, int col, String value) {
    if (row < 0 ||
        row >= size ||
        col < 0 ||
        col >= size ||
        givenMask[row][col] ||
        (value.isNotEmpty && !symbols.contains(value))) return this;
    final nextBoard =
        board.map((r) => List<String>.from(r)).toList(growable: false);
    nextBoard[row][col] = value;
    return copyWith(board: nextBoard);
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        if (userId != null) 'userId': userId,
        'size': size,
        'boxRows': boxRows,
        'boxCols': boxCols,
        'symbols': symbols,
        'meanings': meanings,
        'vocabularyIds': vocabularyIds,
        'board': board,
        'solution': solution,
        'givenMask': givenMask,
        'difficulty': difficulty.storageKey,
        'collectionKey': collectionKey,
        'languageCode': languageCode,
        if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
        'completed': completed,
        'masteryRecorded': masteryRecorded,
      };

  factory WordSudokuSessionState.fromJson(Map<String, dynamic> json) {
    List<List<String>> readGrid(dynamic raw) {
      final rows = (raw as List<dynamic>?) ?? const [];
      return rows
          .map(
            (row) => ((row as List<dynamic>?) ?? const [])
                .map((e) => e.toString())
                .toList(),
          )
          .toList();
    }

    List<List<bool>> readMask(dynamic raw) {
      final rows = (raw as List<dynamic>?) ?? const [];
      return rows
          .map(
            (row) => ((row as List<dynamic>?) ?? const [])
                .map((e) => e == true)
                .toList(),
          )
          .toList();
    }

    return WordSudokuSessionState(
      sessionId: json['sessionId'] as String? ?? '',
      userId: json['userId'] as String?,
      size: (json['size'] as num?)?.toInt() ?? 4,
      boxRows: (json['boxRows'] as num?)?.toInt() ?? 2,
      boxCols: (json['boxCols'] as num?)?.toInt() ?? 2,
      symbols: (json['symbols'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      meanings: Map<String, String>.from(json['meanings'] as Map? ?? const {}),
      vocabularyIds: (json['vocabularyIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      board: readGrid(json['board']),
      solution: readGrid(json['solution']),
      givenMask: readMask(json['givenMask']),
      difficulty: GameDifficultyX.fromStorage(json['difficulty'] as String?),
      collectionKey: json['collectionKey'] as String? ??
          GameLaunchConfig.allCollectionsKey,
      languageCode: json['languageCode'] as String? ?? 'General',
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
      completed: json['completed'] as bool? ?? false,
      masteryRecorded: json['masteryRecorded'] as bool? ?? false,
    );
  }
}

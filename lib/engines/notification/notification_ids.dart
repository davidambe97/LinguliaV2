/// Stable local-notification id ranges so obsolete schedules can be cancelled
/// without wiping unrelated OS notifications.
class NotificationIds {
  const NotificationIds._();

  static const vocabBase = 1000;
  static const vocabMax = 1999;

  static const retentionDue = 2000;

  static const continuationBase = 2100;
  static const continuationReview = 2101;
  static const continuationHangman = 2102;
  static const continuationSudoku = 2103;
  static const continuationPractice = 2104;
  static const continuationMax = 2199;

  static const weeklyPuzzle = 2200;
  static const streak = 2300;

  static const testFlash = 10;

  static int continuationForKind(String kind) {
    switch (kind) {
      case 'review':
        return continuationReview;
      case 'game_hangman':
        return continuationHangman;
      case 'game_word_sudoku':
        return continuationSudoku;
      case 'practice':
        return continuationPractice;
      default:
        return continuationBase;
    }
  }

  static Iterable<int> get managedIds sync* {
    for (var i = vocabBase; i <= vocabMax; i++) {
      yield i;
    }
    yield retentionDue;
    for (var i = continuationBase; i <= continuationMax; i++) {
      yield i;
    }
    yield weeklyPuzzle;
    yield streak;
    yield testFlash;
  }
}

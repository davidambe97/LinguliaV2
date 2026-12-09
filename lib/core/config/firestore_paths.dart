/// Canonical Firestore path helpers for proposed + legacy shapes.
class FirestorePaths {
  const FirestorePaths._();

  static String user(String uid) => 'users/$uid';

  // Proposed shape
  static String vocabulary(String uid) => 'users/$uid/vocabulary';
  static String vocabularyDoc(String uid, String id) =>
      'users/$uid/vocabulary/$id';
  static String collections(String uid) => 'users/$uid/collections';
  static String mastery(String uid) => 'users/$uid/mastery';
  static String masteryDoc(String uid, String wordId) =>
      'users/$uid/mastery/$wordId';
  static String learningEvents(String uid) => 'users/$uid/learning_events';
  static String learningEventDoc(String uid, String eventId) =>
      'users/$uid/learning_events/$eventId';
  static String settings(String uid) => 'users/$uid/settings';
  static String devices(String uid) => 'users/$uid/devices';
  static String practiceSessions(String uid) =>
      'users/$uid/practice_sessions';
  static String practiceSessionDoc(String uid, String id) =>
      'users/$uid/practice_sessions/$id';

  // Legacy phrase paths (still live)
  static String legacyPhrases(String uid) => 'users/$uid/phrases';
  static String legacyLanguagePhrases(String uid, String languageCode) =>
      'users/$uid/${languageCode}phrases';

  /// Resolves which legacy subcollection holds items for [languageCode].
  static String legacyCollectionName(String languageCode) {
    if (languageCode == 'General' || languageCode.isEmpty) {
      return 'phrases';
    }
    return '${languageCode}phrases';
  }
}

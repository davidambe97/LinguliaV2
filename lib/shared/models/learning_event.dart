import 'package:cloud_firestore/cloud_firestore.dart';

/// Stub learning event for Progress Engine (Phase 5+).
/// Proposed path: `users/{uid}/learning_events/{eventId}`.
class LearningEvent {
  const LearningEvent({
    required this.id,
    required this.type,
    this.vocabularyId,
    this.sessionId,
    this.payload = const {},
    this.createdAt,
  });

  final String id;
  final LearningEventType type;
  final String? vocabularyId;
  final String? sessionId;
  final Map<String, dynamic> payload;
  final DateTime? createdAt;

  factory LearningEvent.fromFirestore(String id, Map<String, dynamic> data) {
    return LearningEvent(
      id: id,
      type: LearningEventTypeX.fromStorage(data['type'] as String?),
      vocabularyId: data['vocabularyId'] as String?,
      sessionId: data['sessionId'] as String?,
      payload: Map<String, dynamic>.from(
        (data['payload'] as Map<String, dynamic>?) ?? const {},
      ),
      createdAt: _readDate(data['createdAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'type': type.storageKey,
      if (vocabularyId != null) 'vocabularyId': vocabularyId,
      if (sessionId != null) 'sessionId': sessionId,
      'payload': payload,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

enum LearningEventType {
  vocabularyAdded,
  vocabularyDeleted,
  vocabularyReviewed,
  gamePlayed,
  practiceCompleted,
  streakContinued,
  unknown,
}

extension LearningEventTypeX on LearningEventType {
  String get storageKey {
    switch (this) {
      case LearningEventType.vocabularyAdded:
        return 'vocabulary_added';
      case LearningEventType.vocabularyDeleted:
        return 'vocabulary_deleted';
      case LearningEventType.vocabularyReviewed:
        return 'vocabulary_reviewed';
      case LearningEventType.gamePlayed:
        return 'game_played';
      case LearningEventType.practiceCompleted:
        return 'practice_completed';
      case LearningEventType.streakContinued:
        return 'streak_continued';
      case LearningEventType.unknown:
        return 'unknown';
    }
  }

  static LearningEventType fromStorage(String? value) {
    switch (value) {
      case 'vocabulary_added':
        return LearningEventType.vocabularyAdded;
      case 'vocabulary_deleted':
        return LearningEventType.vocabularyDeleted;
      case 'vocabulary_reviewed':
        return LearningEventType.vocabularyReviewed;
      case 'game_played':
        return LearningEventType.gamePlayed;
      case 'practice_completed':
        return LearningEventType.practiceCompleted;
      case 'streak_continued':
        return LearningEventType.streakContinued;
      default:
        return LearningEventType.unknown;
    }
  }
}

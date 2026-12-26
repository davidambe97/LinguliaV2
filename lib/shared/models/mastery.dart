import 'package:cloud_firestore/cloud_firestore.dart';

/// Stub mastery record for Progress Engine (Phase 5+).
/// Proposed path: `users/{uid}/mastery/{vocabularyId}`.
class Mastery {
  const Mastery({
    required this.vocabularyId,
    this.level = 0,
    this.easeFactor = 2.5,
    this.intervalDays = 0,
    this.repetitions = 0,
    this.lastReviewedAt,
    this.nextReviewAt,
  });

  final String vocabularyId;
  final int level;
  final double easeFactor;
  final int intervalDays;
  final int repetitions;
  final DateTime? lastReviewedAt;
  final DateTime? nextReviewAt;

  factory Mastery.initial(String vocabularyId) => Mastery(
        vocabularyId: vocabularyId,
      );

  factory Mastery.fromFirestore(String vocabularyId, Map<String, dynamic>? data) {
    final map = data ?? const <String, dynamic>{};
    return Mastery(
      vocabularyId: vocabularyId,
      level: (map['level'] as num?)?.toInt() ?? 0,
      easeFactor: (map['easeFactor'] as num?)?.toDouble() ?? 2.5,
      intervalDays: (map['intervalDays'] as num?)?.toInt() ?? 0,
      repetitions: (map['repetitions'] as num?)?.toInt() ?? 0,
      lastReviewedAt: _readDate(map['lastReviewedAt']),
      nextReviewAt: _readDate(map['nextReviewAt']),
    );
  }

  Mastery copyWith({
    String? vocabularyId,
    int? level,
    double? easeFactor,
    int? intervalDays,
    int? repetitions,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  }) {
    return Mastery(
      vocabularyId: vocabularyId ?? this.vocabularyId,
      level: level ?? this.level,
      easeFactor: easeFactor ?? this.easeFactor,
      intervalDays: intervalDays ?? this.intervalDays,
      repetitions: repetitions ?? this.repetitions,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'vocabularyId': vocabularyId,
      'level': level,
      'easeFactor': easeFactor,
      'intervalDays': intervalDays,
      'repetitions': repetitions,
      if (lastReviewedAt != null)
        'lastReviewedAt': Timestamp.fromDate(lastReviewedAt!),
      if (nextReviewAt != null)
        'nextReviewAt': Timestamp.fromDate(nextReviewAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

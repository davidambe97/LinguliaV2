import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Prompt / answer direction for retention reviews.
enum ReviewDirection {
  /// Show surface form (L2), expect gloss / native answer.
  foreignToNative,

  /// Show gloss (L1), expect surface form / foreign answer.
  nativeToForeign,
}

extension ReviewDirectionX on ReviewDirection {
  String get storageKey {
    switch (this) {
      case ReviewDirection.foreignToNative:
        return 'foreign_to_native';
      case ReviewDirection.nativeToForeign:
        return 'native_to_foreign';
    }
  }

  String get label {
    switch (this) {
      case ReviewDirection.foreignToNative:
        return 'Word → translation';
      case ReviewDirection.nativeToForeign:
        return 'Translation → word';
    }
  }

  static ReviewDirection fromStorage(String? value) {
    switch (value) {
      case 'native_to_foreign':
        return ReviewDirection.nativeToForeign;
      default:
        return ReviewDirection.foreignToNative;
    }
  }
}

/// Question format for a retention session.
enum ReviewQuestionFormat {
  multipleChoice,
  typed,
}

extension ReviewQuestionFormatX on ReviewQuestionFormat {
  String get storageKey {
    switch (this) {
      case ReviewQuestionFormat.multipleChoice:
        return 'multiple_choice';
      case ReviewQuestionFormat.typed:
        return 'typed';
    }
  }

  String get label {
    switch (this) {
      case ReviewQuestionFormat.multipleChoice:
        return 'Multiple choice';
      case ReviewQuestionFormat.typed:
        return 'Typed answer';
    }
  }

  static ReviewQuestionFormat fromStorage(String? value) {
    switch (value) {
      case 'typed':
        return ReviewQuestionFormat.typed;
      default:
        return ReviewQuestionFormat.multipleChoice;
    }
  }
}

/// User preferences for spaced review sessions (Remember tab).
class RetentionConfig {
  const RetentionConfig({
    this.collectionKey = allCollectionsKey,
    this.wordsPerSession = 12,
    this.frequencyDays = 2,
    this.direction = ReviewDirection.foreignToNative,
    this.format = ReviewQuestionFormat.multipleChoice,
  });

  /// Sentinel for "All collections".
  static const allCollectionsKey = 'all';

  /// Language / collection code, or [allCollectionsKey].
  final String collectionKey;

  final int wordsPerSession;

  /// Preferred review cadence in days — floors successful ladder intervals.
  final int frequencyDays;

  final ReviewDirection direction;
  final ReviewQuestionFormat format;

  static const List<int> wordsPerSessionOptions = [5, 8, 12, 20];
  static const List<int> frequencyDayOptions = [1, 2, 3, 7];

  RetentionConfig copyWith({
    String? collectionKey,
    int? wordsPerSession,
    int? frequencyDays,
    ReviewDirection? direction,
    ReviewQuestionFormat? format,
  }) {
    return RetentionConfig(
      collectionKey: collectionKey ?? this.collectionKey,
      wordsPerSession: wordsPerSession ?? this.wordsPerSession,
      frequencyDays: frequencyDays ?? this.frequencyDays,
      direction: direction ?? this.direction,
      format: format ?? this.format,
    );
  }

  Map<String, dynamic> toJson() => {
        'collectionKey': collectionKey,
        'wordsPerSession': wordsPerSession,
        'frequencyDays': frequencyDays,
        'direction': direction.storageKey,
        'format': format.storageKey,
      };

  factory RetentionConfig.fromJson(Map<String, dynamic> json) {
    return RetentionConfig(
      collectionKey: json['collectionKey'] as String? ?? allCollectionsKey,
      wordsPerSession: (json['wordsPerSession'] as num?)?.toInt() ?? 12,
      frequencyDays: (json['frequencyDays'] as num?)?.toInt() ?? 2,
      direction: ReviewDirectionX.fromStorage(json['direction'] as String?),
      format: ReviewQuestionFormatX.fromStorage(json['format'] as String?),
    );
  }
}

/// SharedPreferences-backed retention config store (scoped per auth user).
class RetentionConfigStore {
  RetentionConfigStore({
    SharedPreferences? prefs,
    FirebaseAuth? auth,
  })  : _prefs = prefs,
        _auth = auth ?? FirebaseAuth.instance;

  SharedPreferences? _prefs;
  final FirebaseAuth _auth;

  static const _prefix = 'lingulia_retention_config';

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  String get _key {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return _prefix;
    return '${_prefix}_$uid';
  }

  Future<RetentionConfig> load() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const RetentionConfig();
    try {
      return RetentionConfig.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return const RetentionConfig();
    }
  }

  Future<void> save(RetentionConfig config) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_key, jsonEncode(config.toJson()));
  }
}

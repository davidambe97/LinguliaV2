import 'dart:math';

import 'package:LingoMate/engines/retention/retention_config.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// One review prompt generated from a due vocabulary item.
class ReviewQuestion {
  const ReviewQuestion({
    required this.vocabularyId,
    required this.prompt,
    required this.correctAnswer,
    required this.languageCode,
    required this.direction,
    required this.format,
    this.options = const [],
    this.surfaceForm = '',
    this.gloss,
  });

  final String vocabularyId;
  final String prompt;
  final String correctAnswer;
  final String languageCode;
  final ReviewDirection direction;
  final ReviewQuestionFormat format;

  /// MC options (includes [correctAnswer]); empty for typed.
  final List<String> options;

  final String surfaceForm;
  final String? gloss;

  Map<String, dynamic> toJson() => {
        'vocabularyId': vocabularyId,
        'prompt': prompt,
        'correctAnswer': correctAnswer,
        'languageCode': languageCode,
        'direction': direction.storageKey,
        'format': format.storageKey,
        'options': options,
        'surfaceForm': surfaceForm,
        if (gloss != null) 'gloss': gloss,
      };

  factory ReviewQuestion.fromJson(Map<String, dynamic> json) {
    return ReviewQuestion(
      vocabularyId: json['vocabularyId'] as String? ?? '',
      prompt: json['prompt'] as String? ?? '',
      correctAnswer: json['correctAnswer'] as String? ?? '',
      languageCode: json['languageCode'] as String? ?? 'General',
      direction: ReviewDirectionX.fromStorage(json['direction'] as String?),
      format: ReviewQuestionFormatX.fromStorage(json['format'] as String?),
      options: (json['options'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      surfaceForm: json['surfaceForm'] as String? ?? '',
      gloss: json['gloss'] as String?,
    );
  }

  /// Normalize for typed comparison (trim + casefold).
  static String normalizeAnswer(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  bool matches(String response) =>
      normalizeAnswer(response) == normalizeAnswer(correctAnswer);
}

/// In-progress / completed review session snapshot (autosave payload).
class ReviewSessionState {
  const ReviewSessionState({
    required this.sessionId,
    required this.questions,
    this.currentIndex = 0,
    this.results = const [],
    this.config = const RetentionConfig(),
    this.startedAt,
    this.completed = false,
  });

  final String sessionId;
  final List<ReviewQuestion> questions;
  final int currentIndex;
  final List<ReviewAnswerResult> results;
  final RetentionConfig config;
  final DateTime? startedAt;
  final bool completed;

  int get total => questions.length;
  int get correctCount => results.where((r) => r.correct).length;
  bool get hasMore => currentIndex < questions.length && !completed;

  ReviewSessionState copyWith({
    String? sessionId,
    List<ReviewQuestion>? questions,
    int? currentIndex,
    List<ReviewAnswerResult>? results,
    RetentionConfig? config,
    DateTime? startedAt,
    bool? completed,
  }) {
    return ReviewSessionState(
      sessionId: sessionId ?? this.sessionId,
      questions: questions ?? this.questions,
      currentIndex: currentIndex ?? this.currentIndex,
      results: results ?? this.results,
      config: config ?? this.config,
      startedAt: startedAt ?? this.startedAt,
      completed: completed ?? this.completed,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'questions': questions.map((q) => q.toJson()).toList(),
        'currentIndex': currentIndex,
        'results': results.map((r) => r.toJson()).toList(),
        'config': config.toJson(),
        if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
        'completed': completed,
      };

  factory ReviewSessionState.fromJson(Map<String, dynamic> json) {
    return ReviewSessionState(
      sessionId: json['sessionId'] as String? ?? '',
      questions: (json['questions'] as List<dynamic>?)
              ?.map((e) => ReviewQuestion.fromJson(
                    Map<String, dynamic>.from(e as Map),
                  ))
              .toList() ??
          const [],
      currentIndex: (json['currentIndex'] as num?)?.toInt() ?? 0,
      results: (json['results'] as List<dynamic>?)
              ?.map((e) => ReviewAnswerResult.fromJson(
                    Map<String, dynamic>.from(e as Map),
                  ))
              .toList() ??
          const [],
      config: RetentionConfig.fromJson(
        Map<String, dynamic>.from(
          (json['config'] as Map?) ?? const {},
        ),
      ),
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
      completed: json['completed'] as bool? ?? false,
    );
  }

  factory ReviewSessionState.fromVocabulary({
    required String sessionId,
    required List<VocabularyItem> items,
    required RetentionConfig config,
    required List<VocabularyItem> distractorPool,
    DateTime? startedAt,
    Random? random,
  }) {
    final questions = <ReviewQuestion>[];
    for (final item in items) {
      final q = ReviewQuestionBuilder.build(
        item: item,
        config: config,
        distractorPool: distractorPool,
        random: random,
      );
      if (q != null) questions.add(q);
    }
    return ReviewSessionState(
      sessionId: sessionId,
      questions: questions,
      config: config,
      startedAt: startedAt ?? DateTime.now(),
    );
  }
}

class ReviewAnswerResult {
  const ReviewAnswerResult({
    required this.vocabularyId,
    required this.response,
    required this.correct,
    required this.quality,
  });

  final String vocabularyId;
  final String response;
  final bool correct;

  /// 0–5 recall quality passed to Progress / Retention scheduling.
  final int quality;

  Map<String, dynamic> toJson() => {
        'vocabularyId': vocabularyId,
        'response': response,
        'correct': correct,
        'quality': quality,
      };

  factory ReviewAnswerResult.fromJson(Map<String, dynamic> json) {
    return ReviewAnswerResult(
      vocabularyId: json['vocabularyId'] as String? ?? '',
      response: json['response'] as String? ?? '',
      correct: json['correct'] as bool? ?? false,
      quality: (json['quality'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Builds MC / typed prompts from vocabulary + config.
class ReviewQuestionBuilder {
  const ReviewQuestionBuilder._();

  static ReviewQuestion? build({
    required VocabularyItem item,
    required RetentionConfig config,
    required List<VocabularyItem> distractorPool,
    Random? random,
  }) {
    final surface = item.surfaceForm.trim();
    if (surface.isEmpty) return null;

    final gloss = item.gloss?.trim();
    // Translation recall requires a real gloss — never use surface as both
    // prompt and answer (that reveals the answer).
    if (gloss == null || gloss.isEmpty) return null;

    final direction = config.direction;
    final String prompt;
    final String correct;
    if (direction == ReviewDirection.foreignToNative) {
      prompt = surface;
      correct = gloss;
    } else {
      prompt = gloss;
      correct = surface;
    }

    if (config.format == ReviewQuestionFormat.typed) {
      return ReviewQuestion(
        vocabularyId: item.id,
        prompt: prompt,
        correctAnswer: correct,
        languageCode: item.languageCode,
        direction: direction,
        format: ReviewQuestionFormat.typed,
        surfaceForm: surface,
        gloss: gloss,
      );
    }

    final rng = random ?? Random();
    final options = _buildOptions(
      correct: correct,
      item: item,
      direction: direction,
      pool: distractorPool,
      random: rng,
    );

    // Not enough real distractors → typed instead of obvious placeholders.
    if (options == null) {
      return ReviewQuestion(
        vocabularyId: item.id,
        prompt: prompt,
        correctAnswer: correct,
        languageCode: item.languageCode,
        direction: direction,
        format: ReviewQuestionFormat.typed,
        surfaceForm: surface,
        gloss: gloss,
      );
    }

    return ReviewQuestion(
      vocabularyId: item.id,
      prompt: prompt,
      correctAnswer: correct,
      languageCode: item.languageCode,
      direction: direction,
      format: ReviewQuestionFormat.multipleChoice,
      options: options,
      surfaceForm: surface,
      gloss: gloss,
    );
  }

  /// Returns four shuffled options, or null when fewer than 3 real distractors.
  static List<String>? _buildOptions({
    required String correct,
    required VocabularyItem item,
    required ReviewDirection direction,
    required List<VocabularyItem> pool,
    required Random random,
  }) {
    final distractors = <String>{};
    final shuffled = List<VocabularyItem>.from(pool)..shuffle(random);
    for (final other in shuffled) {
      if (other.id == item.id) continue;
      final otherGloss = other.gloss?.trim();
      final candidate = direction == ReviewDirection.foreignToNative
          ? (otherGloss != null && otherGloss.isNotEmpty
              ? otherGloss
              : null)
          : other.surfaceForm.trim();
      if (candidate == null || candidate.isEmpty) continue;
      if (ReviewQuestion.normalizeAnswer(candidate) ==
          ReviewQuestion.normalizeAnswer(correct)) {
        continue;
      }
      distractors.add(candidate);
      if (distractors.length >= 3) break;
    }

    if (distractors.length < 3) return null;

    final options = [correct, ...distractors.take(3)];
    options.shuffle(random);
    return options;
  }
}

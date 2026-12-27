/// Linked-sentence AI practice models (Phase 8).
///
/// Exercises are generated server-side (or via deterministic mock). Clients
/// must never write [PracticeVocabularyRef] gloss/surfaceForm back onto
/// vocabulary documents — [vocabularyMutationAllowed] is always false.
class PracticeExercise {
  const PracticeExercise({
    required this.sessionId,
    required this.provider,
    required this.vocabulary,
    required this.sentences,
    required this.questions,
    this.configureHint,
    this.scenario,
    this.cached = false,
    this.vocabularyMutationAllowed = false,
  });

  final String sessionId;
  final String provider;
  final String? configureHint;
  final String? scenario;
  final List<PracticeVocabularyRef> vocabulary;
  final List<PracticeSentence> sentences;
  final List<PracticeQuestion> questions;
  final bool cached;

  /// Always false — AI must not silently overwrite vocabulary translations.
  final bool vocabularyMutationAllowed;

  bool get needsApiKeyConfig =>
      configureHint != null && configureHint!.trim().isNotEmpty;
  bool get isSample => provider.startsWith('mock');

  factory PracticeExercise.fromJson(Map<String, dynamic> json) {
    return PracticeExercise(
      sessionId: json['sessionId'] as String? ?? '',
      provider: json['provider'] as String? ?? 'unknown',
      configureHint: json['configureHint'] as String?,
      scenario: json['scenario'] as String?,
      vocabulary: (json['vocabulary'] as List<dynamic>? ?? const [])
          .map((e) => PracticeVocabularyRef.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
      sentences: (json['sentences'] as List<dynamic>? ?? const [])
          .map((e) => PracticeSentence.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
      questions: (json['questions'] as List<dynamic>? ?? const [])
          .map((e) => PracticeQuestion.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
      cached: json['cached'] == true,
      vocabularyMutationAllowed: false,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'provider': provider,
        if (configureHint != null) 'configureHint': configureHint,
        if (scenario != null) 'scenario': scenario,
        'vocabulary': vocabulary.map((v) => v.toJson()).toList(),
        'sentences': sentences.map((s) => s.toJson()).toList(),
        'questions': questions.map((q) => q.toJson()).toList(),
        'cached': cached,
        'vocabularyMutationAllowed': false,
      };
}

class PracticeVocabularyRef {
  const PracticeVocabularyRef({
    required this.id,
    required this.surfaceForm,
    this.gloss,
    this.languageCode = 'General',
  });

  final String id;
  final String surfaceForm;
  final String? gloss;
  final String languageCode;

  factory PracticeVocabularyRef.fromJson(Map<String, dynamic> json) {
    return PracticeVocabularyRef(
      id: json['id'] as String? ?? '',
      surfaceForm: json['surfaceForm'] as String? ?? '',
      gloss: json['gloss'] as String?,
      languageCode: json['languageCode'] as String? ?? 'General',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'surfaceForm': surfaceForm,
        if (gloss != null) 'gloss': gloss,
        'languageCode': languageCode,
      };
}

class PracticeSentence {
  const PracticeSentence({
    required this.index,
    required this.text,
    this.linkedVocabularyIds = const [],
  });

  final int index;
  final String text;
  final List<String> linkedVocabularyIds;

  factory PracticeSentence.fromJson(Map<String, dynamic> json) {
    return PracticeSentence(
      index: (json['index'] as num?)?.toInt() ?? 0,
      text: json['text'] as String? ?? '',
      linkedVocabularyIds:
          (json['linkedVocabularyIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'index': index,
        'text': text,
        'linkedVocabularyIds': linkedVocabularyIds,
      };
}

enum PracticeQuestionType { multipleChoice, fillBlank }

class PracticeQuestion {
  const PracticeQuestion({
    required this.id,
    required this.vocabularyId,
    required this.sentenceIndex,
    required this.type,
    required this.prompt,
    required this.correctAnswer,
    this.options = const [],
    this.blankLabel,
  });

  final String id;
  final String vocabularyId;
  final int sentenceIndex;
  final PracticeQuestionType type;
  final String prompt;
  final List<String> options;
  final String correctAnswer;
  final String? blankLabel;

  factory PracticeQuestion.fromJson(Map<String, dynamic> json) {
    final typeRaw = json['type'] as String?;
    return PracticeQuestion(
      id: json['id'] as String? ?? '',
      vocabularyId: json['vocabularyId'] as String? ?? '',
      sentenceIndex: (json['sentenceIndex'] as num?)?.toInt() ?? 0,
      type: typeRaw == 'fill_blank'
          ? PracticeQuestionType.fillBlank
          : PracticeQuestionType.multipleChoice,
      prompt: json['prompt'] as String? ?? '',
      options: (json['options'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      correctAnswer: json['correctAnswer'] as String? ?? '',
      blankLabel: json['blankLabel'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'vocabularyId': vocabularyId,
        'sentenceIndex': sentenceIndex,
        'type': type == PracticeQuestionType.fillBlank
            ? 'fill_blank'
            : 'multiple_choice',
        'prompt': prompt,
        'options': options,
        'correctAnswer': correctAnswer,
        if (blankLabel != null) 'blankLabel': blankLabel,
      };
}

class PracticeAnswerResult {
  const PracticeAnswerResult({
    required this.questionId,
    required this.vocabularyId,
    required this.response,
    required this.correct,
    required this.verified,
    this.quality = 0,
  });

  final String questionId;
  final String vocabularyId;
  final String response;
  final bool correct;

  /// Verified answers only drive mastery (correct + non-empty response).
  final bool verified;
  final int quality;

  Map<String, dynamic> toJson() => {
        'questionId': questionId,
        'vocabularyId': vocabularyId,
        'response': response,
        'correct': correct,
        'verified': verified,
        'quality': quality,
      };

  factory PracticeAnswerResult.fromJson(Map<String, dynamic> json) {
    return PracticeAnswerResult(
      questionId: json['questionId'] as String? ?? '',
      vocabularyId: json['vocabularyId'] as String? ?? '',
      response: json['response'] as String? ?? '',
      correct: json['correct'] == true,
      verified: json['verified'] == true,
      quality: (json['quality'] as num?)?.toInt() ?? 0,
    );
  }
}

/// In-progress practice session (autosaved locally).
class PracticeSessionState {
  const PracticeSessionState({
    required this.exercise,
    this.currentIndex = 0,
    this.results = const [],
    this.completed = false,
    this.replay = false,
    this.masteryRecorded = false,
    this.masteryAwardedQuestionIds = const [],
    this.startedAt,
  });

  final PracticeExercise exercise;
  final int currentIndex;
  final List<PracticeAnswerResult> results;
  final bool completed;
  final bool replay;
  final bool masteryRecorded;

  /// Question IDs that already received a verified mastery bump (idempotent).
  final List<String> masteryAwardedQuestionIds;
  final DateTime? startedAt;

  String get sessionId => exercise.sessionId;

  PracticeQuestion? get currentQuestion {
    if (currentIndex < 0 || currentIndex >= exercise.questions.length) {
      return null;
    }
    return exercise.questions[currentIndex];
  }

  int get correctCount => results.where((r) => r.correct).length;

  PracticeSessionState copyWith({
    PracticeExercise? exercise,
    int? currentIndex,
    List<PracticeAnswerResult>? results,
    bool? completed,
    bool? masteryRecorded,
    List<String>? masteryAwardedQuestionIds,
    DateTime? startedAt,
  }) {
    return PracticeSessionState(
      exercise: exercise ?? this.exercise,
      currentIndex: currentIndex ?? this.currentIndex,
      results: results ?? this.results,
      completed: completed ?? this.completed,
      replay: replay,
      masteryRecorded: masteryRecorded ?? this.masteryRecorded,
      masteryAwardedQuestionIds:
          masteryAwardedQuestionIds ?? this.masteryAwardedQuestionIds,
      startedAt: startedAt ?? this.startedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'exercise': exercise.toJson(),
        'currentIndex': currentIndex,
        'results': results.map((r) => r.toJson()).toList(),
        'completed': completed,
        'replay': replay,
        'masteryRecorded': masteryRecorded,
        'masteryAwardedQuestionIds': masteryAwardedQuestionIds,
        if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
      };

  factory PracticeSessionState.fromJson(Map<String, dynamic> json) {
    return PracticeSessionState(
      exercise: PracticeExercise.fromJson(
        Map<String, dynamic>.from(json['exercise'] as Map? ?? const {}),
      ),
      currentIndex: (json['currentIndex'] as num?)?.toInt() ?? 0,
      results: (json['results'] as List<dynamic>? ?? const [])
          .map((e) => PracticeAnswerResult.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
      completed: json['completed'] == true,
      replay: json['replay'] == true,
      masteryRecorded: json['masteryRecorded'] == true,
      masteryAwardedQuestionIds:
          (json['masteryAwardedQuestionIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
    );
  }
}

Map<String, dynamic> practiceJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return <String, dynamic>{};
}

/// Vocabulary-first AI practice models.
///
/// Exercises are generated server-side (or via an explicit labelled mock).
/// Clients must never write [PracticeVocabularyRef] gloss/surfaceForm back
/// onto vocabulary documents — [vocabularyMutationAllowed] is always false.
class PracticeExercise {
  const PracticeExercise({
    required this.sessionId,
    required this.provider,
    required this.vocabulary,
    required this.sentences,
    required this.questions,
    this.configureHint,
    this.scenario,
    this.mainLanguage,
    this.practiceLanguage,
    this.collectionName,
    this.cached = false,
    this.vocabularyMutationAllowed = false,
    this.teaching = const [],
    this.introduced = const [],
    this.corrections = const [],
    this.relatedAfter = const [],
    this.expansionEnabled = false,
    this.completedAt,
  });

  final String sessionId;
  final String provider;
  final String? configureHint;
  final String? scenario;
  final String? mainLanguage;
  final String? practiceLanguage;
  final String? collectionName;
  final List<PracticeVocabularyRef> vocabulary;
  final List<PracticeSentence> sentences;
  final List<PracticeQuestion> questions;
  final bool cached;

  /// Always false — AI must not silently overwrite vocabulary translations.
  final bool vocabularyMutationAllowed;
  final List<PracticeTeachingCard> teaching;
  final List<PracticeIntroducedItem> introduced;
  final List<PracticeCorrection> corrections;
  final List<PracticeIntroducedItem> relatedAfter;
  final bool expansionEnabled;

  /// Stored in the local library, not part of the generation contract.
  final DateTime? completedAt;

  /// Live and offline generators both embed creation time in the attempt ID.
  DateTime? get createdAt {
    final stamp = RegExp(r'^practice_(?:local_)?(\d{13})(?:_|$)')
        .firstMatch(sessionId)
        ?.group(1);
    return stamp == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(int.parse(stamp), isUtc: true);
  }

  bool get needsApiKeyConfig =>
      configureHint != null && configureHint!.trim().isNotEmpty;
  bool get isSample => provider.startsWith('mock');

  PracticeTeachingCard? teachingFor(String vocabularyId) {
    for (final card in teaching) {
      if (card.vocabularyId == vocabularyId) return card;
    }
    return null;
  }

  factory PracticeExercise.fromJson(Map<String, dynamic> json) {
    final expansion = practiceJsonMap(json['expansion']);
    return PracticeExercise(
      sessionId: json['sessionId'] as String? ?? '',
      provider: json['provider'] as String? ?? 'unknown',
      configureHint: json['configureHint'] as String?,
      scenario: json['scenario'] as String?,
      mainLanguage: json['mainLanguage'] as String?,
      practiceLanguage: json['practiceLanguage'] as String?,
      collectionName: json['collectionName'] as String?,
      vocabulary: (json['vocabulary'] as List<dynamic>? ?? const [])
          .map((e) => PracticeVocabularyRef.fromJson(practiceJsonMap(e)))
          .toList(),
      sentences: (json['sentences'] as List<dynamic>? ?? const [])
          .map((e) => PracticeSentence.fromJson(practiceJsonMap(e)))
          .toList(),
      questions: (json['questions'] as List<dynamic>? ?? const [])
          .map((e) => PracticeQuestion.fromJson(practiceJsonMap(e)))
          .toList(),
      cached: json['cached'] == true,
      vocabularyMutationAllowed: false,
      teaching: (json['teaching'] as List<dynamic>? ?? const [])
          .map((e) => PracticeTeachingCard.fromJson(practiceJsonMap(e)))
          .toList(),
      introduced: (json['introduced'] as List<dynamic>? ?? const [])
          .map((e) => PracticeIntroducedItem.fromJson(practiceJsonMap(e)))
          .toList(),
      corrections: (json['corrections'] as List<dynamic>? ?? const [])
          .map((e) => PracticeCorrection.fromJson(practiceJsonMap(e)))
          .toList(),
      relatedAfter: (json['relatedAfter'] as List<dynamic>? ?? const [])
          .map((e) => PracticeIntroducedItem.fromJson(practiceJsonMap(e)))
          .toList(),
      expansionEnabled: expansion['expansionEnabled'] == true,
      completedAt: DateTime.tryParse(json['completedAt'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'provider': provider,
        if (configureHint != null) 'configureHint': configureHint,
        if (scenario != null) 'scenario': scenario,
        if (mainLanguage != null) 'mainLanguage': mainLanguage,
        if (practiceLanguage != null) 'practiceLanguage': practiceLanguage,
        if (collectionName != null) 'collectionName': collectionName,
        'vocabulary': vocabulary.map((v) => v.toJson()).toList(),
        'sentences': sentences.map((s) => s.toJson()).toList(),
        'questions': questions.map((q) => q.toJson()).toList(),
        'cached': cached,
        'vocabularyMutationAllowed': false,
        'teaching': teaching.map((card) => card.toJson()).toList(),
        'introduced': introduced.map((item) => item.toJson()).toList(),
        'corrections': corrections.map((item) => item.toJson()).toList(),
        'relatedAfter': relatedAfter.map((item) => item.toJson()).toList(),
        'expansion': {'expansionEnabled': expansionEnabled},
        if (completedAt != null) 'completedAt': completedAt!.toIso8601String(),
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

class PracticeTeachingCard {
  const PracticeTeachingCard({
    required this.vocabularyId,
    required this.surfaceForm,
    this.gloss,
    this.example = '',
    this.languageCode = 'General',
    this.pronunciation = '',
  });

  final String vocabularyId;
  final String surfaceForm;
  final String? gloss;
  final String example;
  final String languageCode;
  final String pronunciation;

  factory PracticeTeachingCard.fromJson(Map<String, dynamic> json) {
    return PracticeTeachingCard(
      vocabularyId: json['vocabularyId'] as String? ?? '',
      surfaceForm: json['surfaceForm'] as String? ?? '',
      gloss: json['gloss'] as String?,
      example: json['example'] as String? ?? '',
      languageCode: json['languageCode'] as String? ?? 'General',
      pronunciation: json['pronunciation'] as String? ??
          json['surfaceForm'] as String? ??
          '',
    );
  }

  Map<String, dynamic> toJson() => {
        'vocabularyId': vocabularyId,
        'surfaceForm': surfaceForm,
        if (gloss != null) 'gloss': gloss,
        'example': example,
        'languageCode': languageCode,
        'pronunciation': pronunciation,
      };
}

class PracticeIntroducedItem {
  const PracticeIntroducedItem({
    required this.id,
    required this.surfaceForm,
    this.gloss,
    this.example = '',
    this.languageCode = 'General',
  });

  final String id;
  final String surfaceForm;
  final String? gloss;
  final String example;
  final String languageCode;

  factory PracticeIntroducedItem.fromJson(Map<String, dynamic> json) {
    return PracticeIntroducedItem(
      id: json['id'] as String? ?? json['vocabularyId'] as String? ?? '',
      surfaceForm: json['surfaceForm'] as String? ?? '',
      gloss: json['gloss'] as String?,
      example: json['example'] as String? ?? '',
      languageCode: json['languageCode'] as String? ?? 'General',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'surfaceForm': surfaceForm,
        if (gloss != null) 'gloss': gloss,
        'example': example,
        'languageCode': languageCode,
      };
}

class PracticeCorrection {
  const PracticeCorrection({
    required this.vocabularyId,
    required this.original,
    required this.suggestion,
    this.reason = '',
  });

  final String vocabularyId;
  final String original;
  final String suggestion;
  final String reason;

  factory PracticeCorrection.fromJson(Map<String, dynamic> json) {
    return PracticeCorrection(
      vocabularyId: json['vocabularyId'] as String? ?? '',
      original: json['original'] as String? ?? '',
      suggestion: json['suggestion'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'vocabularyId': vocabularyId,
        'original': original,
        'suggestion': suggestion,
        'reason': reason,
      };
}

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
    this.entryKind = 'word',
    this.source = 'saved',
    this.teachFirst = false,
  });

  final String id;
  final String vocabularyId;
  final int sentenceIndex;
  final PracticeQuestionType type;
  final String prompt;
  final List<String> options;
  final String correctAnswer;
  final String? blankLabel;
  final String entryKind;
  final String source;
  final bool teachFirst;

  factory PracticeQuestion.fromJson(Map<String, dynamic> json) {
    final typeRaw = json['type'] as String?;
    final options = (json['options'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final choice = typeRaw != 'fill_blank' &&
        typeRaw != 'produce_entry' &&
        typeRaw != 'type_meaning' &&
        (typeRaw == 'multiple_choice' ||
            typeRaw == 'choose_meaning' ||
            typeRaw == 'choose_entry' ||
            options.isNotEmpty);
    return PracticeQuestion(
      id: json['id'] as String? ?? '',
      vocabularyId: json['vocabularyId'] as String? ?? '',
      sentenceIndex: (json['sentenceIndex'] as num?)?.toInt() ?? 0,
      type: choice
          ? PracticeQuestionType.multipleChoice
          : PracticeQuestionType.fillBlank,
      prompt: json['prompt'] as String? ?? '',
      options: options,
      correctAnswer: json['correctAnswer'] as String? ?? '',
      blankLabel: json['blankLabel'] as String?,
      entryKind: json['entryKind'] as String? ?? 'word',
      source: json['source'] as String? ?? 'saved',
      teachFirst: json['teachFirst'] == true,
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
        'entryKind': entryKind,
        'source': source,
        'teachFirst': teachFirst,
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
    this.taughtVocabularyIds = const [],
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
  final List<String> taughtVocabularyIds;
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
    List<String>? taughtVocabularyIds,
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
      taughtVocabularyIds: taughtVocabularyIds ?? this.taughtVocabularyIds,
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
        'taughtVocabularyIds': taughtVocabularyIds,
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
      taughtVocabularyIds:
          (json['taughtVocabularyIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
    );
  }
}

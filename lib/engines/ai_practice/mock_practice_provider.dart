import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// Deterministic local mock used when Cloud Functions / AI_API_KEY are unavailable.
///
/// A clearly labelled sample for when live generation is unavailable.
class MockPracticeProvider {
  const MockPracticeProvider();

  static const configureHint =
      'Offline sample (mock). No AI service generated these questions. '
      'Live practice requires AI_API_KEY and the AI Practice deployment.';

  PracticeExercise generate({
    required List<VocabularyItem> vocabulary,
    String? promptHint,
    String? mainLanguage,
    String? practiceLanguage,
    String provider = 'mock_local',
    String? hint,
  }) {
    final items = vocabulary
        .where((v) => v.surfaceForm.trim().isNotEmpty)
        .take(8)
        .toList();
    if (items.isEmpty) {
      throw StateError('Select at least one vocabulary item.');
    }

    final sessionId = 'practice_local_${DateTime.now().millisecondsSinceEpoch}';
    final sentences = <PracticeSentence>[];
    final questions = <PracticeQuestion>[];
    final hintText = promptHint?.trim() ?? '';
    final main = mainLanguage?.toLowerCase();
    String? glossFor(VocabularyItem item) => main == null
        ? (practiceLanguage == null ? item.gloss : null)
        : item.translatedMeanings[main] ??
            (item.glossLanguage?.toLowerCase() == main ? item.gloss : null);

    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      final word = item.surfaceForm.trim();
      final gloss = glossFor(item)?.trim() ?? '';
      final wordCount = word.split(RegExp(r'\s+')).length;
      final kind = wordCount >= 6 || RegExp(r'[.!?]$').hasMatch(word)
          ? 'sentence'
          : (wordCount > 1 ? 'phrase' : 'word');
      final prompt = practiceLanguage != null
          ? '“${gloss.isEmpty ? word : gloss}” → …'
          : gloss.isEmpty
              ? 'Type the saved $kind “$word”.'
              : kind == 'word'
                  ? 'What does “$word” mean?'
                  : 'Type the saved $kind that matches “$gloss”.';
      sentences.add(
        PracticeSentence(
          index: index,
          text: prompt,
          linkedVocabularyIds: [item.id],
        ),
      );

      questions.add(
        PracticeQuestion(
          id: 'q_${index}_${item.id}',
          vocabularyId: item.id,
          sentenceIndex: index,
          type: PracticeQuestionType.fillBlank,
          prompt: prompt,
          correctAnswer:
              practiceLanguage == null && kind == 'word' && gloss.isNotEmpty
                  ? gloss
                  : word,
          blankLabel: practiceLanguage == null ? word : null,
          entryKind: kind,
        ),
      );
    }

    return PracticeExercise(
      sessionId: sessionId,
      provider: provider,
      configureHint: hint ?? configureHint,
      scenario: hintText.isEmpty ? null : hintText,
      mainLanguage: mainLanguage,
      practiceLanguage: practiceLanguage,
      vocabulary: items
          .map(
            (v) => PracticeVocabularyRef(
              id: v.id,
              surfaceForm: v.surfaceForm.trim(),
              gloss: glossFor(v),
              languageCode: practiceLanguage ?? v.languageCode,
            ),
          )
          .toList(),
      sentences: sentences,
      questions: questions,
      cached: false,
      vocabularyMutationAllowed: false,
    );
  }
}

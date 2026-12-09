import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// Deterministic local mock used when Cloud Functions / AI_API_KEY are unavailable.
///
/// Mirrors the server mock so Flutter UI works in local/dev and unsigned web
/// preview. Never mutates vocabulary translations. Sentences use cloze blanks
/// so answers are not revealed upfront.
class MockPracticeProvider {
  const MockPracticeProvider();

  static const configureHint =
      'configure AI_API_KEY — set the Firebase Functions secret AI_API_KEY '
      '(OpenAI or Anthropic), deploy generatePractice, then retry. '
      'Until then Lingulia uses this deterministic mock provider.';

  PracticeExercise generate({
    required List<VocabularyItem> vocabulary,
    String? promptHint,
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

    final sessionId =
        'practice_local_${DateTime.now().millisecondsSinceEpoch}';
    final sentences = <PracticeSentence>[];
    final questions = <PracticeQuestion>[];
    final hintText = promptHint?.trim() ?? '';

    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      final word = item.surfaceForm.trim();
      final gloss =
          (item.gloss?.trim().isNotEmpty ?? false) ? item.gloss!.trim() : 'meaning';
      final sentenceText =
          'In everyday use, ____ fits naturally — think of it as relating '
          'to $gloss.${hintText.isNotEmpty ? ' ($hintText)' : ''}';
      sentences.add(
        PracticeSentence(
          index: index,
          text: sentenceText,
          linkedVocabularyIds: [item.id],
        ),
      );

      final distractors = items
          .where((v) => v.id != item.id)
          .map((v) => v.surfaceForm.trim())
          .where((s) => s.isNotEmpty)
          .take(3)
          .toList();
      while (distractors.length < 3) {
        distractors.add('option_${distractors.length + 1}');
      }
      final options = _shuffle(
        [word, ...distractors],
        '$sessionId:${item.id}',
      );

      questions.add(
        PracticeQuestion(
          id: 'q_${index}_${item.id}',
          vocabularyId: item.id,
          sentenceIndex: index,
          type: PracticeQuestionType.multipleChoice,
          prompt:
              'Which vocabulary word completes the blank in sentence ${index + 1}?',
          options: options,
          correctAnswer: word,
          blankLabel: word,
        ),
      );
    }

    if (items.length >= 2) {
      final a = items[0];
      final b = items[1];
      final bridgeIndex = sentences.length;
      final aGloss =
          (a.gloss?.trim().isNotEmpty ?? false) ? a.gloss!.trim() : 'the first idea';
      final bGloss = (b.gloss?.trim().isNotEmpty ?? false)
          ? b.gloss!.trim()
          : 'the second idea';
      sentences.add(
        PracticeSentence(
          index: bridgeIndex,
          text:
              'Linking your words: first think of ____ ($aGloss), then connect '
              'it with ____ ($bGloss).',
          linkedVocabularyIds: [a.id, b.id],
        ),
      );
      questions.add(
        PracticeQuestion(
          id: 'q_bridge_${a.id}_${b.id}',
          vocabularyId: a.id,
          sentenceIndex: bridgeIndex,
          type: PracticeQuestionType.fillBlank,
          prompt:
              'Type the word for the first blank in sentence ${bridgeIndex + 1} '
              '($aGloss).',
          options: const [],
          correctAnswer: a.surfaceForm.trim(),
          blankLabel: a.surfaceForm.trim(),
        ),
      );
    }

    return PracticeExercise(
      sessionId: sessionId,
      provider: provider,
      configureHint: hint ?? configureHint,
      vocabulary: items
          .map(
            (v) => PracticeVocabularyRef(
              id: v.id,
              surfaceForm: v.surfaceForm.trim(),
              gloss: v.gloss,
              languageCode: v.languageCode,
            ),
          )
          .toList(),
      sentences: sentences,
      questions: questions,
      cached: false,
      vocabularyMutationAllowed: false,
    );
  }

  List<String> _shuffle(List<String> items, String seed) {
    final arr = [...items];
    var h = 0;
    for (var i = 0; i < seed.length; i++) {
      h = (((h << 5) - h) + seed.codeUnitAt(i)) & 0x7fffffff;
    }
    for (var i = arr.length - 1; i > 0; i--) {
      h = (h * 1664525 + 1013904223) & 0x7fffffff;
      final j = h % (i + 1);
      final tmp = arr[i];
      arr[i] = arr[j];
      arr[j] = tmp;
    }
    return arr;
  }
}

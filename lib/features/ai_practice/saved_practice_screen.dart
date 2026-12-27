import 'package:flutter/material.dart';

import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_scaffold.dart';
import 'package:LingoMate/features/ai_practice/practice_chrome.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

String practiceLanguage(PracticeExercise exercise) {
  final names = {
    for (final item in exercise.vocabulary)
      languageDisplayName(VocabularyItem.resolveLegacyLanguage(
        storedLanguageCode: item.languageCode,
        phrase: item.surfaceForm,
      )),
  };
  if (names.isEmpty || (names.length == 1 && names.first == 'General')) {
    return 'General';
  }
  return names.length == 1 ? names.single : 'Mixed languages';
}

class PracticeLibrary {
  const PracticeLibrary({
    this.unfinished,
    this.saved = const [],
    this.completedIds = const {},
  });

  final PracticeSessionState? unfinished;
  final List<PracticeExercise> saved;
  final Set<String> completedIds;
}

class SavedPracticeScreen extends StatefulWidget {
  const SavedPracticeScreen({
    super.key,
    required this.library,
    required this.onPlay,
  });

  final PracticeLibrary library;
  final Future<PracticeLibrary> Function(PracticeExercise exercise) onPlay;

  @override
  State<SavedPracticeScreen> createState() => _SavedPracticeScreenState();
}

class _SavedPracticeScreenState extends State<SavedPracticeScreen> {
  late PracticeLibrary _library = widget.library;
  bool _busy = false;

  Future<void> _play(PracticeExercise exercise) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final library = await widget.onPlay(exercise);
      if (mounted) setState(() => _library = library);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = practiceMuted(context);
    final ink = practiceInk(context);
    return AiPracticeScaffold(
      appBar: practiceAppBar(context, 'Saved practice'),
      body: SafeArea(
        child: PracticeWidth(
          child: ListView.separated(
            padding: const EdgeInsets.all(practicePadding),
            itemCount: _library.saved.isEmpty ? 1 : _library.saved.length,
            separatorBuilder: (_, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              if (_library.saved.isEmpty) {
                return PracticeCard(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const PracticeIconTile(
                            Icons.bookmark_border_rounded, PracticeTint.lilac),
                        const SizedBox(height: 12),
                        Text('No saved practice yet',
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        const Text(
                          'New exercises appear here so you can replay them for free.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              }
              final exercise = _library.saved[index];
              final unfinished = _library.unfinished;
              final canResume = unfinished?.sessionId == exercise.sessionId;
              final completed = exercise.completedAt != null ||
                  _library.completedIds.contains(exercise.sessionId);
              final createdAt = exercise.createdAt;
              final title = exercise.scenario?.trim();
              final total = exercise.questions.length;
              final status = canResume
                  ? '${unfinished!.results.length.clamp(0, total)} of $total complete'
                  : completed
                      ? 'Completed'
                      : 'No completion recorded';
              final date = createdAt == null
                  ? 'Creation date unavailable'
                  : MaterialLocalizations.of(context)
                      .formatCompactDate(createdAt.toLocal());
              return PracticeCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        practiceLanguage(exercise),
                        style: theme.textTheme.labelLarge?.copyWith(color: ink),
                      ),
                      Text(
                        title == null || title.isEmpty
                            ? 'Vocabulary practice'
                            : title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                          '$total ${total == 1 ? 'question' : 'questions'} · $status',
                          style: TextStyle(color: muted)),
                      Text(exercise.isSample ? '$date · Offline sample' : date,
                          style: TextStyle(color: muted)),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton.icon(
                          onPressed: _busy ? null : () => _play(exercise),
                          icon: Icon(canResume
                              ? Icons.play_arrow_rounded
                              : Icons.replay_rounded),
                          label: Text(canResume ? 'Resume' : 'Replay'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:LingoMate/engines/game/sentence_builder/sentence_builder_generator.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speak_button.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

class SentenceBuilderScreen extends StatefulWidget {
  const SentenceBuilderScreen({
    super.key,
    required this.loadRounds,
    required this.saveNewWord,
  });

  final Future<List<SentenceBuilderRound>> Function() loadRounds;
  final Future<void> Function(SentenceBuilderRound, SentenceBuilderTile)
      saveNewWord;

  @override
  State<SentenceBuilderScreen> createState() => _SentenceBuilderScreenState();
}

class _SentenceBuilderScreenState extends State<SentenceBuilderScreen> {
  late Future<List<SentenceBuilderRound>> _rounds;
  final _scroll = ScrollController();
  final _saved = <(String, String)>{};
  (String, String)? _saving;
  (String, String)? _saveFailed;
  int _roundIndex = 0;
  int _filled = 0;
  bool _showTranslations = false;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _rounds = widget.loadRounds();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _choose(SentenceBuilderRound round, SentenceBuilderTile tile) {
    if (_filled == round.blanks.length) return;
    setState(() {
      _wrong = round.blanks[_filled].answer.key != tile.key;
      if (!_wrong) _filled++;
    });
  }

  void _reset({int? nextRound}) {
    setState(() {
      _filled = 0;
      _wrong = false;
      _saveFailed = null;
      if (nextRound != null) _roundIndex = nextRound;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _save(
    SentenceBuilderRound round,
    SentenceBuilderTile tile,
  ) async {
    final key = (round.language, tile.key);
    if (_saving != null || _saved.contains(key)) return;
    setState(() {
      _saving = key;
      _saveFailed = null;
    });
    try {
      await widget.saveNewWord(round, tile);
      if (!mounted) return;
      setState(() => _saved.add(key));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveFailed = key);
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
        appBar: AppBar(title: const Text('Sentence Builder')),
        body: SizedBox.expand(
          child: FutureBuilder<List<SentenceBuilderRound>>(
            future: _rounds,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _message(
                  'Could not load your saved vocabulary.',
                  action: OutlinedButton(
                    onPressed: () {
                      final retry = widget.loadRounds();
                      setState(() {
                        _rounds = retry;
                      });
                    },
                    child: const Text('Retry'),
                  ),
                );
              }
              final rounds = snapshot.requireData;
              if (rounds.isEmpty) {
                return _message(
                  'No suitable material for Sentence Builder. Save a sentence '
                  'and a matching word or short phrase with meanings in your '
                  'main language, or try a different collection.',
                  key: const Key('sentence_builder_empty'),
                );
              }
              return _game(rounds);
            },
          ),
        ),
      );

  Widget _message(String message, {Key? key, Widget? action}) => ListView(
        padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
        children: [
          Text(message, key: key),
          if (action != null) action,
        ],
      );

  Widget _game(List<SentenceBuilderRound> rounds) {
    final round = rounds[_roundIndex];
    final theme = Theme.of(context);
    final solved = _filled == round.blanks.length;
    final newWords = round.choices.where((tile) => tile.isNew);
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
      children: [
        Text(languageDisplayName(round.language),
            style: theme.textTheme.labelLarge),
        const SizedBox(height: LinguliaTokens.spaceSm),
        Text('Meaning', style: theme.textTheme.titleSmall),
        Text(
          round.meaning,
          key: const Key('sentence_builder_meaning'),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: LinguliaTokens.spaceLg),
        const Text(
            'Choose a tile for each blank, in order, to rebuild the saved sentence.'),
        const SizedBox(height: LinguliaTokens.spaceMd),
        _sentence(round, solved),
        if (solved)
          Align(
            alignment: Alignment.centerLeft,
            child: PhraseSpeakButton(
              key: const Key('sentence_builder_phrase_speaker'),
              text: round.sentence,
              languageCode: round.language,
              tooltip: 'Play sentence',
            ),
          ),
        const SizedBox(height: LinguliaTokens.spaceMd),
        Semantics(
          liveRegion: true,
          child: Text(
            solved
                ? 'Correct! You rebuilt the sentence.'
                : _wrong
                    ? 'That tile doesn’t match this blank. Try another.'
                    : 'Fill blank ${_filled + 1} of ${round.blanks.length}.',
            key: const Key('sentence_builder_feedback'),
            style: TextStyle(color: _wrong ? theme.colorScheme.error : null),
          ),
        ),
        SwitchListTile(
          key: const Key('sentence_builder_translations'),
          title: const Text('Show translations'),
          contentPadding: EdgeInsets.zero,
          value: _showTranslations,
          onChanged: (value) => setState(() => _showTranslations = value),
        ),
        Wrap(
          spacing: LinguliaTokens.spaceSm,
          runSpacing: LinguliaTokens.spaceSm,
          children: [
            for (final tile in round.choices)
              OutlinedButton(
                key: ValueKey('sentence_builder_tile_${tile.key}'),
                onPressed: solved ? null : () => _choose(round, tile),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(tile.text, textAlign: TextAlign.center),
                          if (_showTranslations)
                            Text(
                              tile.meaning,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                      PhraseSpeakButton(
                        key: ValueKey(
                            'sentence_builder_tile_speaker_${tile.key}'),
                        text: tile.text,
                        languageCode: round.language,
                        compact: true,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: LinguliaTokens.spaceMd),
        Wrap(
          spacing: LinguliaTokens.spaceSm,
          children: [
            OutlinedButton(
              key: const Key('sentence_builder_reset'),
              onPressed: _filled == 0 && !_wrong ? null : () => _reset(),
              child: const Text('Reset'),
            ),
            if (solved && rounds.length > 1)
              FilledButton(
                onPressed: () =>
                    _reset(nextRound: (_roundIndex + 1) % rounds.length),
                child: const Text('Next sentence'),
              ),
          ],
        ),
        if (solved && newWords.isNotEmpty) ...[
          const SizedBox(height: LinguliaTokens.spaceLg),
          Text('New words', style: theme.textTheme.titleMedium),
          for (final tile in newWords) _newWord(round, tile),
        ],
      ],
    );
  }

  Widget _sentence(SentenceBuilderRound round, bool solved) {
    final theme = Theme.of(context);
    final direction = {'ar', 'fa', 'he', 'ur'}
            .contains(round.language.split(RegExp('[-_]')).first)
        ? TextDirection.rtl
        : TextDirection.ltr;
    final style = theme.textTheme.titleLarge;
    if (solved) {
      return Text(
        round.sentence,
        key: const Key('sentence_builder_sentence'),
        textDirection: direction,
        style: style,
      );
    }

    final parts = <InlineSpan>[];
    var cursor = 0;
    for (final (index, blank) in round.blanks.indexed) {
      parts.add(TextSpan(text: round.sentence.substring(cursor, blank.start)));
      if (index < _filled) {
        parts.add(TextSpan(text: round.originalText(blank)));
      } else {
        parts.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: index == _filled
                    ? theme.colorScheme.primaryContainer
                    : null,
                border: Border.all(color: theme.colorScheme.outline),
                borderRadius: BorderRadius.circular(LinguliaTokens.radiusSm),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  'Blank ${index + 1}',
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
          ),
        );
      }
      cursor = blank.end;
    }
    parts.add(TextSpan(text: round.sentence.substring(cursor)));

    return Text.rich(
      TextSpan(children: parts),
      key: const Key('sentence_builder_sentence'),
      textDirection: direction,
      style: style,
    );
  }

  Widget _newWord(SentenceBuilderRound round, SentenceBuilderTile tile) {
    final key = (round.language, tile.key);
    final saved = _saved.contains(key);
    final failed = _saveFailed == key;
    return Padding(
      padding: const EdgeInsets.only(top: LinguliaTokens.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${tile.text} — ${tile.meaning}'),
          if (saved)
            Semantics(
                liveRegion: true, child: const Text('Saved to dictionary'))
          else
            OutlinedButton(
              key: ValueKey('sentence_builder_save_${tile.key}'),
              onPressed: _saving == null ? () => _save(round, tile) : null,
              child: Text(
                _saving == key ? 'Saving…' : 'Add ${tile.text} to dictionary',
              ),
            ),
          if (failed)
            Semantics(
              liveRegion: true,
              child: const Text('Could not save this word. Try again.'),
            ),
        ],
      ),
    );
  }
}

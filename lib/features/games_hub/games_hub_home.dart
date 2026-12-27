import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_engine.dart';
import 'package:LingoMate/engines/game/sentence_builder/sentence_builder_engine.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/core/config/monetization_config.dart';
import 'package:LingoMate/features/ads/lingulia_banner_ad.dart';
import 'package:LingoMate/features/games_hub/hangman/hangman_screen.dart';
import 'package:LingoMate/features/games_hub/sentence_builder/sentence_builder_screen.dart';
import 'package:LingoMate/features/games_hub/sudoku/word_sudoku_screen.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Play tab — Games Hub (Hangman, Word Sudoku, Sentence Builder, weekly stub).
class GamesHubHome extends StatefulWidget {
  const GamesHubHome({
    super.key,
    this.vocabularyEngine,
    this.hangmanEngine,
    this.sudokuEngine,
    this.configStore,
  });

  final VocabularyEngine? vocabularyEngine;
  final HangmanEngine? hangmanEngine;
  final WordSudokuEngine? sudokuEngine;
  final GameLaunchConfigStore? configStore;

  @override
  State<GamesHubHome> createState() => _GamesHubHomeState();
}

class _GamesHubHomeState extends State<GamesHubHome> {
  static const _sentenceBuilderId = 'sentence_builder';

  late final VocabularyEngine _vocabulary;
  late final HangmanEngine _hangman;
  late final WordSudokuEngine _sudoku;
  late final GameLaunchConfigStore _configStore;

  GameLaunchConfig _hangmanConfig = const GameLaunchConfig();
  GameLaunchConfig _sudokuConfig = const GameLaunchConfig(
    difficulty: GameDifficulty.medium,
  );
  GameLaunchConfig _sentenceConfig = const GameLaunchConfig();
  List<String> _collections = const [];
  bool _loading = true;
  bool _hangmanResume = false;
  bool _sudokuResume = false;
  bool _launching = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _vocabulary = widget.vocabularyEngine ?? DefaultVocabularyEngine();
    _hangman = widget.hangmanEngine ?? HangmanEngine();
    _sudoku = widget.sudokuEngine ?? WordSudokuEngine();
    _configStore = widget.configStore ?? GameLaunchConfigStore();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    GameLaunchConfig hangmanConfig = const GameLaunchConfig();
    GameLaunchConfig sudokuConfig = const GameLaunchConfig(
      difficulty: GameDifficulty.medium,
    );
    GameLaunchConfig sentenceConfig = const GameLaunchConfig();
    List<String> collections = const [];
    var hangmanResume = false;
    var sudokuResume = false;

    try {
      hangmanConfig = await _configStore.load(GameIds.hangman);
      sudokuConfig = await _configStore.load(GameIds.wordSudoku);
      sentenceConfig = await _configStore.load(_sentenceBuilderId);
      if (FirebaseAuth.instance.currentUser != null) {
        collections = await loadCollectionChoices(_vocabulary.repository);
        hangmanResume = await _hangman.hasUnfinishedSession();
        sudokuResume = await _sudoku.hasUnfinishedSession();
      }
    } catch (_) {
      _error = 'Could not load Games Hub.';
    }

    if (!mounted) return;
    setState(() {
      _hangmanConfig = hangmanConfig;
      _sudokuConfig = sudokuConfig;
      _sentenceConfig = sentenceConfig;
      _collections = collections;
      _hangmanResume = hangmanResume;
      _sudokuResume = sudokuResume;
      _loading = false;
    });
  }

  Future<void> _updateHangman(GameLaunchConfig config) async {
    setState(() => _hangmanConfig = config);
    await _configStore.save(GameIds.hangman, config);
  }

  Future<void> _updateSudoku(GameLaunchConfig config) async {
    setState(() => _sudokuConfig = config);
    await _configStore.save(GameIds.wordSudoku, config);
  }

  Future<void> _updateSentenceBuilder(GameLaunchConfig config) async {
    setState(() => _sentenceConfig = config);
    await _configStore.save(_sentenceBuilderId, config);
  }

  GameLaunchConfig _resolvedConfig(GameLaunchConfig config) {
    final keys = {
      GameLaunchConfig.allCollectionsKey,
      ..._collections,
    };
    if (keys.contains(config.collectionKey)) return config;
    return config.copyWith(collectionKey: GameLaunchConfig.allCollectionsKey);
  }

  Future<void> _openHangman({required bool resume}) async {
    if (_launching) return;
    setState(() => _launching = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in to play Hangman.')),
        );
        return;
      }
      if (resume) {
        final existing = await _hangman.resumeSession(userId: uid);
        if (!mounted) return;
        if (existing == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No unfinished Hangman game.')),
          );
          await _bootstrap();
          return;
        }
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => HangmanScreen(
              initialState: existing,
              engine: _hangman,
            ),
          ),
        );
      } else {
        final config = _resolvedConfig(_hangmanConfig);
        if (config.collectionKey != _hangmanConfig.collectionKey) {
          await _updateHangman(config);
        }
        await _configStore.save(GameIds.hangman, config);
        final state = await _hangman.createSession(
          userId: uid,
          config: config,
        );
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => HangmanScreen(
              initialState: state,
              engine: _hangman,
            ),
          ),
        );
      }
      if (!mounted) return;
      await _bootstrap();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError ? e.message : 'Could not start Hangman.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  Future<void> _openSudoku({required bool resume}) async {
    if (_launching) return;
    setState(() => _launching = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in to play Word Sudoku.')),
        );
        return;
      }
      if (resume) {
        final existing = await _sudoku.resumeSession(userId: uid);
        if (!mounted) return;
        if (existing == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No unfinished Word Sudoku.')),
          );
          await _bootstrap();
          return;
        }
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WordSudokuScreen(
              initialState: existing,
              engine: _sudoku,
            ),
          ),
        );
      } else {
        final config = _resolvedConfig(_sudokuConfig);
        if (config.collectionKey != _sudokuConfig.collectionKey) {
          await _updateSudoku(config);
        }
        await _configStore.save(GameIds.wordSudoku, config);
        final state = await _sudoku.createSession(
          userId: uid,
          config: config,
        );
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WordSudokuScreen(
              initialState: state,
              engine: _sudoku,
            ),
          ),
        );
      }
      if (!mounted) return;
      await _bootstrap();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError ? e.message : 'Could not start Word Sudoku.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  Future<void> _openSentenceBuilder() async {
    if (_launching) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to play Sentence Builder.')),
      );
      return;
    }

    final config = _resolvedConfig(_sentenceConfig);
    final engine = SentenceBuilderEngine(userId: uid, vocabulary: _vocabulary);
    setState(() => _launching = true);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SentenceBuilderScreen(
            loadRounds: () => engine.load(config),
            saveNewWord: engine.saveNewWord,
          ),
        ),
      );
      if (mounted) await _bootstrap();
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const LearnHomeButton(),
        title: const Text('Games Hub'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loading || _launching ? null : _bootstrap,
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).pushNamed(AppSettings.id),
          ),
        ],
      ),
      body: GradientShell(
        child: ListView(
          padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
          children: [
            Text(
              'Practice your vocabulary through fun, leveled games.',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: LinguliaTokens.spaceMd),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            _GameCard(
              icon: Icons.sports_esports,
              title: 'Hangman',
              subtitle:
                  'Use the saved translation to spell the word or phrase.',
              config: _hangmanConfig,
              collections: _collections,
              loading: _loading || _launching,
              hasResume: _hangmanResume,
              onConfigChanged: _updateHangman,
              onPlay: () => _openHangman(resume: false),
              onResume: () => _openHangman(resume: true),
            ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            _GameCard(
              icon: Icons.grid_on,
              title: 'Word Sudoku',
              subtitle: 'Fill the grid using words from your collection.',
              config: _sudokuConfig,
              collections: _collections,
              loading: _loading || _launching,
              hasResume: _sudokuResume,
              difficultyFootnote: _sudokuSizeFootnote(_sudokuConfig.difficulty),
              onConfigChanged: _updateSudoku,
              onPlay: () => _openSudoku(resume: false),
              onResume: () => _openSudoku(resume: true),
            ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            _GameCard(
              key: const Key('sentence_builder_card'),
              icon: Icons.segment,
              title: 'Sentence Builder',
              subtitle: 'Fill in a saved sentence using word and phrase tiles.',
              config: _sentenceConfig,
              collections: _collections,
              loading: _loading || _launching,
              showDifficulty: false,
              playLabel: 'Play Sentence Builder',
              onConfigChanged: _updateSentenceBuilder,
              onPlay: _openSentenceBuilder,
            ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            const _WeeklyPuzzleStub(),
            const LinguliaBannerAd(slot: LinguliaAdSlot.gamesHub),
            const SizedBox(height: LinguliaTokens.spaceLg),
            Row(
              children: [
                Icon(Icons.check_circle,
                    color: Colors.green.shade400, size: 20),
                const SizedBox(width: LinguliaTokens.spaceSm),
                Expanded(
                  child: Text(
                    'Hangman and Word Sudoku progress is autosaved.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.mutedText,
                        ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _sudokuSizeFootnote(GameDifficulty difficulty) {
    switch (difficulty) {
      case GameDifficulty.beginner:
        return '4×4 grid';
      case GameDifficulty.medium:
        return '6×6 grid';
      case GameDifficulty.advanced:
        return '9×9 grid';
    }
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.config,
    required this.collections,
    required this.loading,
    required this.onConfigChanged,
    required this.onPlay,
    this.hasResume = false,
    this.onResume,
    this.difficultyFootnote,
    this.showDifficulty = true,
    this.playLabel = 'New game',
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final GameLaunchConfig config;
  final List<String> collections;
  final bool loading;
  final bool hasResume;
  final ValueChanged<GameLaunchConfig> onConfigChanged;
  final VoidCallback onPlay;
  final VoidCallback? onResume;
  final String? difficultyFootnote;
  final bool showDifficulty;
  final String playLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    final collectionItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem(
        value: GameLaunchConfig.allCollectionsKey,
        child: Text('All collections'),
      ),
      for (final code in collections)
        DropdownMenuItem(
          value: code,
          child: Text(languageDisplayName(code)),
        ),
    ];

    final selectedCollection = collectionItems.any(
      (i) => i.value == config.collectionKey,
    )
        ? config.collectionKey
        : GameLaunchConfig.allCollectionsKey;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cardFill,
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: scheme.primary),
                const SizedBox(width: LinguliaTokens.spaceSm),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            Text(
              'Language / collection',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            DropdownButtonFormField<String>(
              value: selectedCollection,
              items: collectionItems,
              onChanged: loading
                  ? null
                  : (value) {
                      if (value == null) return;
                      onConfigChanged(config.copyWith(collectionKey: value));
                    },
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            ),
            if (showDifficulty) ...[
              const SizedBox(height: LinguliaTokens.spaceMd),
              Text(
                'Difficulty',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: LinguliaTokens.spaceSm),
              Wrap(
                spacing: LinguliaTokens.spaceSm,
                runSpacing: LinguliaTokens.spaceSm,
                children: GameDifficulty.values.map((d) {
                  final selected = config.difficulty == d;
                  return ChoiceChip(
                    label: Text(d.label),
                    selected: selected,
                    onSelected: loading
                        ? null
                        : (_) =>
                            onConfigChanged(config.copyWith(difficulty: d)),
                  );
                }).toList(),
              ),
            ],
            if (difficultyFootnote != null) ...[
              const SizedBox(height: LinguliaTokens.spaceSm),
              Text(
                difficultyFootnote!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.mutedText,
                    ),
              ),
            ],
            const SizedBox(height: LinguliaTokens.spaceMd),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: loading ? null : onPlay,
                    child: Text(playLabel),
                  ),
                ),
                if (hasResume) ...[
                  const SizedBox(width: LinguliaTokens.spaceSm),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: loading ? null : onResume,
                      child: const Text('Resume'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyPuzzleStub extends StatelessWidget {
  const _WeeklyPuzzleStub();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cardFill.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_month, color: colors.mutedText),
                const SizedBox(width: LinguliaTokens.spaceSm),
                Text(
                  'Weekly Puzzle',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            Text(
              'Shared weekly Word Sudoku challenges land with Notifications. '
              'Placeholder for now — personal Sudoku above is fully playable.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            Text(
              'Coming soon',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

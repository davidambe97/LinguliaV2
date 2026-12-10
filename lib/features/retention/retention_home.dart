import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_home.dart';
import 'package:LingoMate/features/progress/progress_dashboard_section.dart';
import 'package:LingoMate/features/retention/retention_config_section.dart';
import 'package:LingoMate/features/retention/review_session_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Remember tab — Progress dashboard + Retention config → review flow.
///
/// Does not replace Home / Learn phrase list.
class RetentionHome extends StatefulWidget {
  const RetentionHome({
    super.key,
    this.retentionEngine,
    this.vocabularyEngine,
    this.configStore,
  });

  final RetentionEngine? retentionEngine;
  final VocabularyEngine? vocabularyEngine;
  final RetentionConfigStore? configStore;

  @override
  State<RetentionHome> createState() => _RetentionHomeState();
}

class _RetentionHomeState extends State<RetentionHome> {
  late final RetentionEngine _retention;
  late final VocabularyEngine _vocabulary;
  late final RetentionConfigStore _configStore;

  RetentionConfig _config = const RetentionConfig();
  List<VocabCollection> _collections = const [];
  int _dueCount = 0;
  bool _loading = true;
  bool _starting = false;
  bool _hasUnfinished = false;
  String? _error;
  int _configQueryGen = 0;
  int _progressEpoch = 0;

  @override
  void initState() {
    super.initState();
    _retention = widget.retentionEngine ?? DefaultRetentionEngine();
    _vocabulary = widget.vocabularyEngine ?? DefaultVocabularyEngine();
    _configStore = widget.configStore ?? RetentionConfigStore();
    _bootstrap();
  }

  RetentionConfig _normalizeConfig(
    RetentionConfig config,
    List<VocabCollection> collections,
  ) {
    if (config.collectionKey == RetentionConfig.allCollectionsKey) {
      return config;
    }
    final codes = collections
        .map((c) => c.languageCode ?? c.name)
        .where((c) => c.isNotEmpty)
        .toSet();
    if (codes.contains(config.collectionKey)) return config;
    return config.copyWith(collectionKey: RetentionConfig.allCollectionsKey);
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    RetentionConfig config = const RetentionConfig();
    List<VocabCollection> collections = const [];
    var dueCount = 0;
    var hasUnfinished = false;
    String? error;

    try {
      config = await _configStore.load();
      if (FirebaseAuth.instance.currentUser != null) {
        collections = await _vocabulary.listCollections();
        final normalized = _normalizeConfig(config, collections);
        if (normalized.collectionKey != config.collectionKey) {
          await _configStore.save(normalized);
        }
        config = normalized;
        final due = await _retention.getDueVocabulary(
          config: config,
          applySessionLimit: false,
        );
        dueCount = due.length;
        final unfinished = await _retention.loadUnfinishedSession();
        hasUnfinished = unfinished != null;
      }
    } catch (e) {
      error = 'Could not load retention data.';
    }

    if (!mounted) return;
    setState(() {
      _config = config;
      _collections = collections;
      _dueCount = dueCount;
      _hasUnfinished = hasUnfinished;
      _error = error;
      _loading = false;
      _progressEpoch++;
    });
  }

  Future<void> _onConfigChanged(RetentionConfig config) async {
    final gen = ++_configQueryGen;
    setState(() => _config = config);
    await _configStore.save(config);
    if (FirebaseAuth.instance.currentUser == null) return;
    try {
      final due = await _retention.getDueVocabulary(
        config: config,
        applySessionLimit: false,
      );
      if (!mounted || gen != _configQueryGen) return;
      setState(() => _dueCount = due.length);
    } catch (_) {
      if (!mounted || gen != _configQueryGen) return;
      setState(() => _error = 'Could not refresh due words.');
    }
  }

  Future<void> _startReview({bool resume = false}) async {
    if (_starting) return;
    setState(() => _starting = true);

    try {
      ReviewSessionState? state;
      if (resume) {
        state = await _retention.loadUnfinishedSession();
      }
      if (state == null) {
        await _configStore.save(_config);
        state = await _retention.startSession(config: _config);
      }

      if (!mounted) return;
      if (state.questions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No reviewable due words. Add phrases with translations in Learn.',
            ),
          ),
        );
        setState(() => _starting = false);
        await _bootstrap();
        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReviewSessionScreen(
            initialState: state!,
            retentionEngine: _retention,
          ),
        ),
      );
      if (!mounted) return;
      await _bootstrap();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not start review session.')),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const LearnHomeButton(),
        title: const Text('Remember'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _bootstrap,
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
            ProgressDashboardSection(key: ValueKey(_progressEpoch)),
            const SizedBox(height: LinguliaTokens.spaceLg),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: LinguliaTokens.spaceMd),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            RetentionConfigSection(
              config: _config,
              collections: _collections,
              dueCount: _dueCount,
              loading: _loading || _starting,
              hasUnfinished: _hasUnfinished,
              onChanged: _onConfigChanged,
              onStart: () => _startReview(resume: false),
              onResume: () => _startReview(resume: true),
            ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            _AiPracticeEntryCard(
              onOpen: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AiPracticeHome(),
                  ),
                );
              },
            ),
            const SizedBox(height: LinguliaTokens.spaceLg),
            Text(
              'Ladder: New → Learning → Familiar → Known → Strong → Mastered '
              '(0 / 1 / 3 / 7 / 14 / 30 days). Review schedule floors intervals.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: linguliaColorsOf(context).mutedText,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiPracticeEntryCard extends StatelessWidget {
  const _AiPracticeEntryCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    return Material(
      color: colors.cardFill.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
          child: Row(
            children: [
              Icon(Icons.auto_awesome, color: scheme.primary),
              const SizedBox(width: LinguliaTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Practice',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Linked-sentence exercises from your vocabulary. '
                      'Server-side keys only; glosses stay yours.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.mutedText,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}

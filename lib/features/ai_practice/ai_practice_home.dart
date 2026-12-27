import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/ai_practice/ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/default_ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_session_screen.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/collection_vocabulary.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/settings/billing_screen.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AI Practice entry — select vocabulary → generate linked-sentence exercise.
class AiPracticeHome extends StatefulWidget {
  static const String id = 'AiPracticeHome';

  const AiPracticeHome({
    super.key,
    this.vocabularyEngine,
    this.practiceEngine,
    this.embedded = false,
  });

  final VocabularyEngine? vocabularyEngine;
  final AiPracticeEngine? practiceEngine;

  /// When true, hide back affordance (embedded in Remember tab).
  final bool embedded;

  @override
  State<AiPracticeHome> createState() => _AiPracticeHomeState();
}

class _AiPracticeHomeState extends State<AiPracticeHome> {
  late final VocabularyEngine _vocabulary;
  late final AiPracticeEngine _practice;

  List<String> _collections = const [];
  String _collectionKey = '__all__';
  List<VocabularyItem> _items = const [];
  final Set<String> _selected = {};
  bool _loading = true;
  bool _generating = false;
  bool _hasResume = false;
  bool _offerSample = false;
  String? _error;
  String? _generationError;
  List<PracticeExercise> _saved = const [];
  String _scenario = '';
  bool _expansionEnabled = true;
  bool _plus = false;
  final _customScenario = TextEditingController();

  static const _allKey = '__all__';
  static const _scenarios = [
    'Ordering at a restaurant',
    'Shopping',
    'Travelling',
    'Everyday conversations',
    'Job interviews',
    'Custom scenario',
  ];

  String? get _promptHint =>
      _scenario == _scenarios.last ? _customScenario.text.trim() : _scenario;

  @override
  void initState() {
    super.initState();
    _vocabulary = widget.vocabularyEngine ?? DefaultVocabularyEngine();
    _practice = widget.practiceEngine ?? DefaultAiPracticeEngine();
    _bootstrap();
  }

  @override
  void dispose() {
    _customScenario.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    List<String> collections = const [];
    var collectionKey = _allKey;
    List<VocabularyItem> items = const [];
    var hasResume = false;
    List<PracticeExercise> saved = const [];
    String? error;

    try {
      if (FirebaseAuth.instance.currentUser != null) {
        collections = await loadCollectionChoices(_vocabulary.repository);
        if (collections.contains(_collectionKey))
          collectionKey = _collectionKey;
        items = await _loadItems(collectionKey, collections);
        hasResume = await _practice.hasUnfinishedSession();
        saved = await _practice.loadSavedExercises();
        await billingController.refresh();
        final prefs = await SharedPreferences.getInstance();
        _expansionEnabled =
            prefs.getBool('ai_practice_expansion_enabled') ?? true;
        _plus = billingController.status?.plus == true;
      }
    } catch (_) {
      error = 'Could not load vocabulary for AI Practice.';
    }

    if (!mounted) return;
    setState(() {
      _collections = collections;
      _collectionKey = collectionKey;
      _items = items;
      _hasResume = hasResume;
      _saved = saved;
      _error = error;
      _loading = false;
      _selected.removeWhere((id) => !items.any((i) => i.id == id));
    });
  }

  Future<List<VocabularyItem>> _loadItems(
    String collectionKey,
    List<String> collections,
  ) async {
    final all = collectionKey == _allKey;
    final codes = all ? collections : [collectionKey];

    final seen = <String>{};
    final items = <VocabularyItem>[];
    var failures = 0;
    for (final code in codes) {
      try {
        final list = all
            ? await _vocabulary.repository.listForLanguage(code)
            : await readCollectionVocabulary(_vocabulary.repository, code);
        for (final item in list) {
          if (item.surfaceForm.trim().isEmpty) continue;
          if (seen.add(item.id)) items.add(item);
        }
      } catch (_) {
        failures++;
      }
    }
    if (items.isEmpty && failures == codes.length && codes.isNotEmpty) {
      throw StateError('Could not load vocabulary collections.');
    }
    items.sort(
      (a, b) =>
          a.surfaceForm.toLowerCase().compareTo(b.surfaceForm.toLowerCase()),
    );
    return items;
  }

  Future<void> _onCollectionChanged(String? key) async {
    if (key == null) return;
    setState(() {
      _collectionKey = key;
      _loading = true;
      _error = null;
      _selected.clear();
    });
    try {
      final items = await _loadItems(key, _collections);
      if (!mounted) return;
      setState(() => _items = items);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items = [];
        _error = 'Could not load vocabulary for AI Practice.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggle(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else if (_selected.length < 8) {
        _selected.add(id);
      }
    });
  }

  Future<void> _resume() async {
    final state = await _practice.loadUnfinishedSession();
    if (!mounted) return;
    if (state == null) {
      setState(() => _hasResume = false);
      return;
    }
    await _openSession(state);
  }

  Future<void> _openSession(PracticeSessionState state) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiPracticeSessionScreen(
          initialState: state,
          practiceEngine: _practice,
        ),
      ),
    );
    if (!mounted) return;
    await _bootstrap();
  }

  Future<bool> _confirmNewSession() async {
    if (!_hasResume) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Replace unfinished practice?'),
            content: const Text(
                'The exercise stays saved, but its unfinished answers will be replaced.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Continue')),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _replay(PracticeExercise exercise) async {
    if (_generating || !await _confirmNewSession() || !mounted) return;
    setState(() => _generating = true);
    try {
      final state = PracticeSessionState(
          exercise: exercise, replay: true, startedAt: DateTime.now());
      await _practice.saveSession(state);
      if (mounted) await _openSession(state);
    } catch (_) {
      if (mounted)
        setState(
            () => _generationError = 'Could not open that saved practice.');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _generate({bool sample = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to generate AI practice.')),
      );
      return;
    }
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select 1–8 vocabulary words.')),
      );
      return;
    }
    if (_generating || !await _confirmNewSession() || !mounted) return;

    setState(() {
      _generating = true;
      _generationError = null;
      _offerSample = false;
    });
    try {
      final picked =
          _items.where((i) => _selected.contains(i.id)).toList(growable: false);
      final exercise = sample
          ? _practice.generateSample(items: picked, promptHint: _promptHint)
          : await _practice.generateForItems(
              userId: user.uid,
              items: picked,
              promptHint: _promptHint,
              expansionEnabled: _plus && _expansionEnabled,
            );
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid)
        return;
      final state = PracticeSessionState(
        exercise: exercise,
        startedAt: DateTime.now(),
      );
      await _practice.rememberExercise(exercise);
      await _practice.saveSession(state);

      if (mounted) await _openSession(state);
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      if (e.code == 'resource-exhausted') {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('AI credits used up'),
            content: const Text(
              'You have no AI credits remaining. Ordinary learning stays available. Upgrade or buy a top-up to generate more AI practice.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Not now'),
              ),
              FilledButton(
                key: const Key('ai_credits_paywall_billing'),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BillingScreen()),
                  );
                },
                child: const Text('Open Billing'),
              ),
            ],
          ),
        );
        return;
      }
      setState(() {
        _offerSample = const {
          'not-found',
          'unimplemented',
          'internal',
          'unavailable',
          'deadline-exceeded',
          'failed-precondition',
        }.contains(e.code);
        _generationError = switch (e.code) {
          'failed-precondition' =>
            e.message ?? 'Live AI practice needs AI_API_KEY configured.',
          'not-found' ||
          'unimplemented' ||
          'internal' =>
            'Could not reach the Firebase generatePractice callable. Check that it is deployed and reachable.',
          'unavailable' ||
          'deadline-exceeded' =>
            e.message?.startsWith('AI provider') == true
                ? e.message
                : 'The AI practice service is unavailable. Try again shortly.',
          _ => e.message ?? 'AI practice failed (${e.code}).',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(
          () => _generationError = 'Could not prepare practice. Try again.');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.embedded
            ? const LearnHomeButton()
            : const BackOrLearnHomeLeading(backTooltip: 'Back'),
        title: const Text('AI Practice'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loading || _generating ? null : _bootstrap,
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
              'Practise saved dictionary words and phrases. The question follows your vocabulary.',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
            if (_plus) ...[
              const SizedBox(height: LinguliaTokens.spaceMd),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Adaptive Vocabulary Expansion'),
                subtitle: const Text(
                  'Plus can introduce related new words after teaching them. Turn off to practise only saved entries.',
                ),
                value: _expansionEnabled,
                onChanged: _generating
                    ? null
                    : (value) async {
                        setState(() => _expansionEnabled = value);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool(
                            'ai_practice_expansion_enabled', value);
                      },
              ),
            ],
            const SizedBox(height: LinguliaTokens.spaceMd),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: LinguliaTokens.spaceMd),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            if (_hasResume) ...[
              FilledButton.tonalIcon(
                onPressed: _generating ? null : _resume,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Resume unfinished practice'),
              ),
              const SizedBox(height: LinguliaTokens.spaceMd),
            ],
            if (_saved.isNotEmpty)
              ExpansionTile(
                title: const Text('Saved practice'),
                subtitle: const Text('Replay without another AI request'),
                children: [
                  for (final exercise in _saved)
                    ListTile(
                      title: Text(exercise.scenario ??
                          exercise.vocabulary
                              .map((v) => v.surfaceForm)
                              .join(', ')),
                      subtitle: Text(
                          '${exercise.questions.length} questions${exercise.isSample ? ' · Offline sample' : ''}'),
                      trailing: const Icon(Icons.replay),
                      enabled: !_generating,
                      onTap: () => _replay(exercise),
                    ),
                ],
              ),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Collection',
                border: OutlineInputBorder(),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _collectionKey,
                  items: [
                    const DropdownMenuItem(
                      value: _allKey,
                      child: Text('All dictionary words'),
                    ),
                    for (final code in _collections)
                      DropdownMenuItem(
                        value: code,
                        child: Text(languageDisplayName(code)),
                      ),
                  ],
                  onChanged:
                      _loading || _generating ? null : _onCollectionChanged,
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Scenario (optional)',
                border: OutlineInputBorder(),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _scenario,
                  items: [
                    const DropdownMenuItem(
                        value: '', child: Text('No scenario')),
                    for (final scenario in _scenarios)
                      DropdownMenuItem(value: scenario, child: Text(scenario)),
                  ],
                  onChanged: _generating
                      ? null
                      : (value) => setState(() => _scenario = value!),
                ),
              ),
            ),
            if (_scenario == _scenarios.last) ...[
              const SizedBox(height: LinguliaTokens.spaceSm),
              TextField(
                controller: _customScenario,
                enabled: !_generating,
                maxLength: 240,
                decoration: const InputDecoration(
                  labelText: 'Describe your scenario',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: LinguliaTokens.spaceLg),
            Row(
              children: [
                Text(
                  'Vocabulary (${_selected.length}/8 selected)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const Spacer(),
                TextButton(
                  onPressed: _loading || _generating || _items.isEmpty
                      ? null
                      : () => setState(() {
                            _selected
                              ..clear()
                              ..addAll(_items.take(8).map((e) => e.id));
                          }),
                  child: const Text('Pick first 8'),
                ),
              ],
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(LinguliaTokens.spaceLg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_items.isEmpty)
              Text(
                'No vocabulary yet. Add phrases on Learn first.',
                style: TextStyle(color: colors.mutedText),
              )
            else
              ..._items.map((item) {
                final selected = _selected.contains(item.id);
                return CheckboxListTile(
                  value: selected,
                  onChanged: _generating || (!selected && _selected.length >= 8)
                      ? null
                      : (_) => _toggle(item.id),
                  title: Text(item.surfaceForm),
                  subtitle: Text(
                    [
                      languageDisplayName(item.languageCode),
                      if (item.gloss != null && item.gloss!.trim().isNotEmpty)
                        item.gloss!.trim(),
                    ].join(' · '),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                );
              }),
            const SizedBox(height: LinguliaTokens.spaceLg),
            FilledButton.icon(
              onPressed: _generating || _selected.isEmpty ? null : _generate,
              icon: _generating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(
                _generating ? 'Working…' : 'Generate practice',
              ),
            ),
            if (_generationError != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_generationError!,
                    style: TextStyle(color: scheme.error)),
              ),
            if (_offerSample)
              OutlinedButton(
                onPressed: _generating || _selected.isEmpty
                    ? null
                    : () => _generate(sample: true),
                child: const Text('Try offline sample (mock)'),
              ),
          ],
        ),
      ),
    );
  }
}

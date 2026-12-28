import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/ai_practice/ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/default_ai_practice_engine.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_scaffold.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_session_screen.dart';
import 'package:LingoMate/features/ai_practice/choose_practice_words_screen.dart';
import 'package:LingoMate/features/ai_practice/practice_chrome.dart';
import 'package:LingoMate/features/ai_practice/practice_vocabulary.dart';
import 'package:LingoMate/features/ai_practice/saved_practice_screen.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';
import 'package:LingoMate/features/home/dictionary_screen.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/settings/billing_screen.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/models/learning_event.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/storage/practice_language_preferences.dart';

class AiPracticeHome extends StatefulWidget {
  static const String id = 'AiPracticeHome';

  const AiPracticeHome({
    super.key,
    this.vocabularyEngine,
    this.practiceEngine,
    this.progressEngine,
    this.refreshBilling,
    this.embedded = false,
  });

  final VocabularyEngine? vocabularyEngine;
  final AiPracticeEngine? practiceEngine;
  final ProgressEngine? progressEngine;
  final Future<BillingStatus?> Function()? refreshBilling;
  final bool embedded;

  @override
  State<AiPracticeHome> createState() => _AiPracticeHomeState();
}

class _AiPracticeHomeState extends State<AiPracticeHome> {
  late final _vocabulary = widget.vocabularyEngine ?? DefaultVocabularyEngine();
  late final _practice = widget.practiceEngine ?? DefaultAiPracticeEngine();
  late final _progress = widget.progressEngine ?? DefaultProgressEngine();
  final _customScenario = TextEditingController();

  Map<String, List<VocabularyItem>> _collections = const {};
  PracticeCatalogue _catalogue = PracticeCatalogue(const {});
  String? _language;
  final _manualSelections = <String, Set<String>>{};
  String _collectionKey = allPracticeWords;
  Set<String> _selected = {};
  List<Mastery> _mastery = const [];
  List<LearningEvent> _events = const [];
  PracticeLibrary _library = const PracticeLibrary();
  Future<void>? _entitlementReady;
  PracticeSessionState? _pendingSave;
  bool _loading = true;
  bool _libraryReady = false;
  bool _selectionInitialised = false;
  bool _busy = false;
  bool _creating = false;
  bool _offerSample = false;
  bool _expansionEnabled = true;
  bool _plus = false;
  String? _error;
  String? _generationError;
  String _scenario = '';

  static const _custom = 'Custom scenario';
  static const _scenarios = [
    'Ordering at a restaurant',
    'Shopping',
    'Travelling',
    'Everyday conversations',
    'Job interviews',
    _custom,
  ];

  String get _uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } on FirebaseException {
      return '';
    }
  }

  String get _promptHint =>
      _scenario == _custom ? _customScenario.text.trim() : _scenario;
  List<VocabularyItem> get _items => _collections[_collectionKey] ?? const [];
  bool get _canGenerate =>
      !_loading &&
      !_busy &&
      _error == null &&
      _selected.length >= minPracticeWords;
  bool get _canEdit => !_loading && !_busy && _pendingSave == null;

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    _customScenario.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final uid = _uid;
    if (uid.isEmpty) {
      setState(() {
        _loading = false;
        _libraryReady = true;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final library = _readLibrary(uid);
    _entitlementReady = _refreshEntitlement(uid);
    final mastery = _optionalSnapshot(() => _progress.watchMastery(uid: uid));
    final events =
        _optionalSnapshot(() => _progress.watchRecentEvents(uid: uid));
    try {
      final prefs = await SharedPreferences.getInstance();
      final languagePrefs = PracticeLanguagePreferences(uid);
      final catalogue = PracticeCatalogue(
          await loadPracticeCollections(_vocabulary.repository));
      final language = catalogue.chooseLanguage(
        last: languagePrefs.last(prefs),
        preferred: languagePrefs.preferred(prefs),
      );
      final rows = await mastery;
      final recent = await events;
      await library;
      if (!mounted || uid != _uid) return;
      setState(() {
        final languageChanged = _language != language;
        _catalogue = catalogue;
        for (final code in catalogue.languages) {
          _manualSelections.putIfAbsent(
              code, () => languagePrefs.selectedWords(prefs, code));
        }
        _language = language;
        _collections = catalogue.collectionsFor(language);
        if (!_collections.containsKey(_collectionKey)) {
          _collectionKey = allPracticeWords;
        }
        _mastery = rows;
        _events = recent;
        if (languageChanged || !_selectionInitialised) {
          _restoreWords();
          _selectionInitialised = _items.isNotEmpty;
        } else {
          final eligible = _items.map((item) => item.id).toSet();
          final retained = _selected.intersection(eligible);
          _selected = retained.length == _selected.length
              ? retained
              : _fill(_items, retain: retained);
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted && uid == _uid) {
        setState(() {
          _error = 'Could not load vocabulary for AI Practice.';
          _loading = false;
        });
      }
    } finally {
      await library;
      if (mounted && uid == _uid) {
        setState(() => _library = PracticeLibrary(
              unfinished: _library.unfinished,
              saved: _library.saved,
              completedIds: {
                for (final event in _events)
                  if (event.type == LearningEventType.practiceCompleted &&
                      event.sessionId != null)
                    event.sessionId!,
              },
            ));
      }
    }
  }

  Future<List<T>> _optionalSnapshot<T>(Stream<List<T>> Function() read) async {
    StreamIterator<List<T>>? iterator;
    try {
      iterator = StreamIterator(read());
      final hasValue = await iterator.moveNext().timeout(
            const Duration(milliseconds: 900),
          );
      return hasValue ? iterator.current : [];
    } catch (_) {
      return [];
    } finally {
      if (iterator != null) unawaited(iterator.cancel());
    }
  }

  Future<void> _readLibrary(String uid) async {
    try {
      final unfinished = await _practice.loadUnfinishedSessions();
      final saved = await _practice.loadSavedExercises();
      if (!mounted || uid != _uid) return;
      setState(() {
        _library = PracticeLibrary(
          unfinished: unfinished,
          saved: saved,
          completedIds: _library.completedIds,
        );
      });
    } catch (_) {
      if (mounted && uid == _uid) _message('Could not load saved practice.');
    } finally {
      if (mounted && uid == _uid && !_libraryReady) {
        setState(() => _libraryReady = true);
      }
    }
  }

  Future<void> _refreshEntitlement(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final billing =
          await (widget.refreshBilling ?? billingController.refresh)();
      if (!mounted || uid != _uid) return;
      setState(() {
        _plus = billing?.plus == true;
        _expansionEnabled =
            prefs.getBool('ai_practice_expansion_enabled') ?? true;
      });
    } catch (_) {
      // The callable independently enforces entitlements and credit balance.
    }
  }

  Set<String> _fill(List<VocabularyItem> items,
          {Iterable<String> retain = const []}) =>
      fillPracticeWords(
        items,
        retain: retain,
        mastery: _mastery,
        incorrect: {
          ...practiceMistakes(_events),
          for (final result
              in _library.latest?.results ?? const <PracticeAnswerResult>[])
            if (!result.correct) result.vocabularyId,
        },
        now: DateTime.now(),
      );

  Future<void> _openSession(PracticeSessionState state) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AiPracticeSessionScreen(
        initialState: state,
        practiceEngine: _practice,
        vocabularyEngine: _vocabulary,
      ),
    ));
    if (mounted && _uid.isNotEmpty) await _bootstrap();
  }

  Future<PracticeLibrary> _playSaved(PracticeExercise exercise) async {
    if (_busy || _pendingSave != null) return _library;
    final uid = _uid;
    setState(() => _busy = true);
    try {
      final state =
          await _practice.loadUnfinishedSession(sessionId: exercise.sessionId);
      if (!mounted || uid != _uid) return _library;
      if (state != null) {
        if (_library.latest?.sessionId != state.sessionId) {
          await _practice.saveSession(state);
          if (!mounted || uid != _uid) return _library;
        }
        await _openSession(state);
      } else {
        final replay = PracticeSessionState(
          exercise: exercise,
          replay: true,
          startedAt: DateTime.now(),
        );
        await _practice.saveSession(replay);
        if (mounted && uid == _uid) await _openSession(replay);
      }
    } catch (_) {
      if (mounted) _message('Could not open that saved practice.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return _library;
  }

  Future<void> _resume(String sessionId) async {
    if (_busy || _pendingSave != null) return;
    final uid = _uid;
    setState(() => _busy = true);
    try {
      final state = await _practice.loadUnfinishedSession(sessionId: sessionId);
      if (!mounted || uid != _uid) return;
      if (state != null) {
        await _openSession(state);
      } else {
        await _readLibrary(uid);
      }
    } catch (_) {
      if (mounted) _message('Could not resume that practice.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generate({bool sample = false}) async {
    if (_busy || (!_canGenerate && _pendingSave == null)) return;
    final uid = _uid;
    if (uid.isEmpty) {
      _message('Sign in to generate AI practice.');
      return;
    }
    final language = _language;
    final picked = _items
        .where((item) =>
            _selected.contains(item.id) &&
            practiceWordLanguage(item) == language)
        .toList();
    final hint = _promptHint;
    if (_pendingSave == null) {
      if (language == null ||
          picked.length < minPracticeWords ||
          picked.length > maxPracticeWords) {
        _message(
            'Choose $minPracticeWords–$maxPracticeWords words from this collection.');
        return;
      }
      if (_scenario == _custom && hint.isEmpty) {
        _message('Describe your scenario or choose No scenario.');
        return;
      }
    }

    setState(() => _busy = true);
    try {
      if (!mounted || uid != _uid) return;
      setState(() {
        _creating = true;
        _generationError = null;
        _offerSample = false;
      });
      if (_pendingSave == null) {
        if (!sample) await _entitlementReady;
        if (!mounted || uid != _uid) return;
        final exercise = sample
            ? await _practice.generateSampleForUser(
                userId: uid,
                items: picked,
                promptHint: hint,
                practiceLanguage: language!,
              )
            : await _practice.generateForItems(
                userId: uid,
                items: picked,
                promptHint: hint,
                practiceLanguage: language!,
                expansionEnabled: _plus && _expansionEnabled,
              );
        if (!mounted || uid != _uid) return;
        if (exercise.questions.isEmpty) {
          throw StateError('AI returned no questions.');
        }
        _pendingSave =
            PracticeSessionState(exercise: exercise, startedAt: DateTime.now());
      }
      final state = _pendingSave!;
      await _practice.rememberExercise(state.exercise);
      if (!mounted || uid != _uid) return;
      await _practice.saveSession(state);
      if (!mounted || uid != _uid) return;
      setState(() {
        _pendingSave = null;
        _creating = false;
      });
      await _openSession(state);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted || uid != _uid) return;
      setState(() => _creating = false);
      if (error.code == 'resource-exhausted' &&
          error.message?.startsWith('Rate limit:') != true) {
        await _showPaywall();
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
        }.contains(error.code);
        _generationError = switch (error.code) {
          'not-found' ||
          'unimplemented' ||
          'internal' =>
            'AI practice is unavailable right now. Try again shortly.',
          'unavailable' ||
          'deadline-exceeded' =>
            error.message?.startsWith('AI provider') == true
                ? error.message
                : 'The AI practice service is unavailable. Try again shortly.',
          _ => error.message ?? 'AI practice failed (${error.code}).',
        };
      });
    } catch (_) {
      if (mounted && uid == _uid) {
        setState(() => _generationError = _pendingSave == null
            ? 'Could not prepare practice. Try again.'
            : 'Your practice was created but could not be saved. Retry without another AI request.');
      }
    } finally {
      if (mounted) {
        setState(() {
          if (uid != _uid) _pendingSave = null;
          _creating = false;
          _busy = false;
        });
      }
    }
  }

  Future<void> _showPaywall() => showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('AI credits used up'),
          content: const Text(
            'You have no AI credits remaining. Ordinary learning stays available. Upgrade or buy a top-up to generate more AI practice.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Not now')),
            FilledButton(
              key: const Key('ai_credits_paywall_billing'),
              onPressed: () {
                Navigator.pop(dialog);
                Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const BillingScreen()));
              },
              child: const Text('Open Billing'),
            ),
          ],
        ),
      );

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String _wordCount(int count) => '$count ${count == 1 ? 'word' : 'words'}';

  void _restoreWords() {
    final manual = _manualSelections[_language];
    final retained =
        _items.map((item) => item.id).toSet().intersection(manual ?? {});
    _selected = retained.isEmpty
        ? _fill(_items)
        : retained.take(maxPracticeWords).toSet();
  }

  void _switchLanguage(String? language) {
    _language = language;
    _collections = _catalogue.collectionsFor(language);
    if (!_collections.containsKey(_collectionKey)) {
      _collectionKey = allPracticeWords;
    }
    _restoreWords();
    _selectionInitialised = _items.isNotEmpty;
    _generationError = null;
    _offerSample = false;
  }

  Future<void> _openSettings() async {
    final uid = _uid;
    await Navigator.of(context).pushNamed(AppSettings.id);
    if (!mounted || uid != _uid || !_canEdit) return;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || uid != _uid || !_canEdit) return;
    final languagePrefs = PracticeLanguagePreferences(uid);
    final language = _catalogue.chooseLanguage(
      last: languagePrefs.last(prefs),
      preferred: languagePrefs.preferred(prefs),
    );
    if (language != _language) setState(() => _switchLanguage(language));
  }

  Future<void> _chooseLanguage() async {
    final uid = _uid;
    final language = await _pickOption(
      'Choose a language',
      _language ?? '',
      [
        for (final code in _catalogue.languages)
          (
            key: code,
            label: languageDisplayName(code),
            detail: _wordCount(_catalogue.count(code))
          ),
      ],
      languageOptions: true,
    );
    if (!mounted ||
        uid != _uid ||
        !_canEdit ||
        language == null ||
        language == _language ||
        _catalogue.count(language) == 0) {
      return;
    }
    setState(() => _switchLanguage(language));
    try {
      final prefs = await SharedPreferences.getInstance();
      await PracticeLanguagePreferences(uid).saveLast(prefs, language);
    } catch (_) {
      if (mounted && uid == _uid) {
        _message('Could not save your practice language.');
      }
    }
  }

  Future<void> _chooseCollection() async {
    const refresh = '__refresh__';
    final key = await _pickOption(
      'Choose collection',
      _collectionKey,
      [
        for (final entry in _collections.entries)
          (
            key: entry.key,
            label: _collectionLabel(entry.key),
            detail: _wordCount(entry.value.length),
          ),
      ],
      extraAction: (context) => TextButton.icon(
        onPressed: () => Navigator.pop(context, refresh),
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Refresh vocabulary'),
      ),
    );
    if (key == null || !mounted || key == _collectionKey) return;
    if (key == refresh) {
      await _bootstrap();
      return;
    }
    setState(() {
      _collectionKey = key;
      _selected = _fill(_items, retain: _selected);
      _selectionInitialised = _items.isNotEmpty;
    });
  }

  Future<void> _chooseScenario() async {
    final scenario = await _pickOption(
      'Choose scenario',
      _scenario,
      [
        (key: '', label: 'No scenario', detail: null),
        for (final name in _scenarios) (key: name, label: name, detail: null),
      ],
      hint:
          'Your saved words come first. If a situation doesn’t fit them, choose another or use No scenario.',
    );
    if (scenario != null && mounted) setState(() => _scenario = scenario);
  }

  Future<String?> _pickOption(
    String title,
    String selected,
    List<({String key, String label, String? detail})> options, {
    String? hint,
    WidgetBuilder? extraAction,
    bool languageOptions = false,
  }) =>
      showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        shape: languageOptions
            ? const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)))
            : null,
        builder: (sheet) => SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheet).height * 0.72),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child:
                      Text(title, style: Theme.of(sheet).textTheme.titleLarge),
                ),
                if (hint != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Text(hint),
                  ),
                for (final option in options)
                  ListTile(
                    leading: languageOptions
                        ? const Icon(Icons.language_rounded)
                        : null,
                    title: Text(option.label),
                    subtitle:
                        option.detail == null ? null : Text(option.detail!),
                    selected: option.key == selected,
                    selectedColor: languageOptions ? practiceInk(sheet) : null,
                    trailing: option.key == selected
                        ? Icon(Icons.check_rounded,
                            color: languageOptions ? practiceInk(sheet) : null)
                        : null,
                    onTap: () => Navigator.pop(sheet, option.key),
                  ),
                if (extraAction != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: extraAction(sheet),
                  ),
              ],
            ),
          ),
        ),
      );

  String _collectionLabel(String code) => code == allPracticeWords
      ? 'All dictionary words'
      : languageDisplayName(code);

  Future<void> _editWords() async {
    if (!_canEdit || _items.isEmpty) return;
    final uid = _uid;
    final language = _language;
    final selection = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) =>
            ChoosePracticeWordsScreen(items: _items, selected: _selected),
      ),
    );
    if (mounted && uid == _uid && language != null && selection != null) {
      setState(() {
        _selected = selection;
        _manualSelections[language] = selection;
      });
      try {
        final prefs = await SharedPreferences.getInstance();
        await PracticeLanguagePreferences(uid)
            .saveWords(prefs, language, selection);
      } catch (_) {
        if (mounted && uid == _uid) {
          _message('Could not save your practice words.');
        }
      }
    }
  }

  Future<void> _openSaved() => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              SavedPracticeScreen(library: _library, onPlay: _playSaved),
        ),
      );

  Future<void> _openVocabulary({required bool add, bool assign = false}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => add
          ? const PhraseManagementScreen()
          : DictionaryScreen(
              initialCollection: assign || _collectionKey == allPracticeWords
                  ? null
                  : _collectionKey),
    ));
    if (mounted) await _bootstrap();
  }

  Future<void> _setExpansion(bool enabled) async {
    setState(() => _expansionEnabled = enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool('ai_practice_expansion_enabled', enabled)) {
        throw StateError('Could not save practice preference.');
      }
    } catch (_) {
      if (mounted && _expansionEnabled == enabled) {
        setState(() => _expansionEnabled = !enabled);
        _message('Could not save your practice preference.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = practiceMuted(context);
    final ink = practiceInk(context);
    final selected = [
      for (final item in _items)
        if (_selected.contains(item.id)) item,
    ];
    final unfinished = _library.latest;
    final savedCount = _library.exercises.length;
    final showSelectionSummary = _pendingSave == null &&
        !_loading &&
        _error == null &&
        _items.isNotEmpty;

    return PopScope(
      canPop: !_creating,
      child: AiPracticeScaffold(
        appBar: practiceAppBar(
          context,
          'AI Practice',
          leading: widget.embedded
              ? const LearnHomeButton(tooltip: 'Back')
              : const BackOrLearnHomeLeading(),
          actions: [
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: _busy ? null : _openSettings,
            ),
          ],
        ),
        footer: _creating
            ? null
            : PracticeFooter(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showSelectionSummary)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${_selected.length} of $maxPracticeWords selected',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                      ),
                    PracticeButton(
                      label: _pendingSave == null
                          ? 'Generate practice'
                          : 'Retry saving practice',
                      icon: Icons.auto_awesome,
                      onPressed:
                          _canGenerate || (!_busy && _pendingSave != null)
                              ? _generate
                              : null,
                    ),
                    if (showSelectionSummary)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '1 AI credit for a new exercise · cached practice is free',
                          textAlign: TextAlign.center,
                          style:
                              theme.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ),
                  ],
                ),
              ),
        body: SafeArea(
          bottom: false,
          child: PracticeWidth(
            child: _creating
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(practicePadding),
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          children: [
                            const PracticeBook(size: 144),
                            const SizedBox(height: 14),
                            Text(
                              _pendingSave == null
                                  ? 'Creating your practice…'
                                  : 'Saving your practice…',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 16),
                            const SizedBox(
                                width: 132, child: LinearProgressIndicator()),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                        practicePadding, 12, practicePadding, 10),
                    children: [
                      if (unfinished != null) ...[
                        _ContinueCard(
                            state: unfinished,
                            onResume: _busy || _pendingSave != null
                                ? null
                                : () => _resume(unfinished.sessionId)),
                        const SizedBox(height: 12),
                      ],
                      PracticeCard(
                        child: ListTile(
                          leading:
                              Icon(Icons.bookmark_border_rounded, color: ink),
                          title: const Text('Saved practice',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (savedCount > 0)
                                Semantics(
                                    label: '$savedCount saved',
                                    excludeSemantics: true,
                                    child: Text('$savedCount',
                                        style: TextStyle(color: muted))),
                              Icon(Icons.chevron_right_rounded, color: muted),
                            ],
                          ),
                          onTap: !_libraryReady || _busy || _pendingSave != null
                              ? null
                              : _openSaved,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _heading(context, 'New practice'),
                      const SizedBox(height: 8),
                      PracticeCard(
                        child: Column(
                          children: [
                            if (_catalogue.languages.length > 1) ...[
                              _setupRow(
                                icon: const PracticeIconTile(
                                    Icons.language_rounded, PracticeTint.blue),
                                label: 'Language',
                                value: languageDisplayName(_language!),
                                onTap: _canEdit ? _chooseLanguage : null,
                              ),
                              const PracticeDivider(),
                            ],
                            _setupRow(
                              icon: const PracticeIconTile(
                                  Icons.layers_outlined, PracticeTint.peach),
                              label: 'Collection',
                              value: _collectionLabel(_collectionKey),
                              onTap: _canEdit && _collections.isNotEmpty
                                  ? _chooseCollection
                                  : null,
                            ),
                            const PracticeDivider(),
                            _setupRow(
                              icon: const PracticeIconTile(
                                  Icons.movie_creation_outlined,
                                  PracticeTint.mint),
                              label: 'Scenario',
                              value:
                                  _scenario.isEmpty ? 'No scenario' : _scenario,
                              onTap: _canEdit ? _chooseScenario : null,
                            ),
                          ],
                        ),
                      ),
                      if (_scenario == _custom) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _customScenario,
                          enabled: _canEdit,
                          maxLength: 240,
                          decoration: const InputDecoration(
                              labelText: 'Describe your scenario'),
                        ),
                      ],
                      if (_catalogue.hasUnassigned)
                        TextButton(
                          onPressed: _canEdit
                              ? () => _openVocabulary(add: false, assign: true)
                              : null,
                          child: const Text(
                              'Assign missing languages in Dictionary'),
                        ),
                      const SizedBox(height: 8),
                      if (_generationError != null)
                        Semantics(
                          liveRegion: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(_generationError!,
                                style:
                                    TextStyle(color: theme.colorScheme.error)),
                          ),
                        ),
                      if (_offerSample)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: OutlinedButton(
                            onPressed: _canGenerate
                                ? () => _generate(sample: true)
                                : null,
                            child: const Text('Try offline sample (mock)'),
                          ),
                        ),
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_error != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_error!,
                                style:
                                    TextStyle(color: theme.colorScheme.error)),
                            TextButton(
                                onPressed: _busy ? null : _bootstrap,
                                child: const Text('Try again')),
                          ],
                        )
                      else if (_items.isEmpty)
                        _emptyVocabulary(context)
                      else ...[
                        Row(
                          children: [
                            Expanded(
                                child: _heading(context, 'Vocabulary',
                                    compact: true)),
                            TextButton(
                              onPressed: _canEdit ? _editWords : null,
                              style: TextButton.styleFrom(foregroundColor: ink),
                              child: const Text('Edit'),
                            ),
                          ],
                        ),
                        if (_selected.length < minPracticeWords)
                          Text(
                              'Choose ${minPracticeWords - _selected.length} more word to start.'),
                        if (selected.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (var i = 0; i < selected.length && i < 3; i++)
                                _chip(selected[i].surfaceForm,
                                    PracticeTint.values[i]),
                              if (selected.length > 3)
                                _chip('+${selected.length - 3}',
                                    PracticeTint.lilac),
                            ],
                          ),
                          if (selected.any((item) =>
                              item.gloss == null &&
                              item.translatedMeanings.isEmpty))
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: _canEdit
                                    ? () => _openVocabulary(add: false)
                                    : null,
                                child: const Text(
                                    'Manage missing translations in Dictionary'),
                              ),
                            ),
                        ],
                      ],
                      if (_plus)
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text('Practice options'),
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title:
                                  const Text('Adaptive Vocabulary Expansion'),
                              subtitle: const Text(
                                  'Turn off to practise only your saved entries.'),
                              value: _expansionEnabled,
                              onChanged: _canEdit ? _setExpansion : null,
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, String label, {bool compact = false}) {
    final text = Theme.of(context).textTheme;
    return Text(label,
        style: (compact ? text.titleLarge : text.headlineSmall)
            ?.copyWith(fontWeight: FontWeight.w900));
  }

  Widget _setupRow({
    required Widget icon,
    required String label,
    required String value,
    required VoidCallback? onTap,
  }) =>
      ListTile(
        shape: const RoundedRectangleBorder(),
        visualDensity: const VisualDensity(vertical: -2),
        leading: icon,
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing:
            Icon(Icons.chevron_right_rounded, color: practiceMuted(context)),
        onTap: onTap,
      );

  Widget _chip(String label, PracticeTint tint) => ActionChip(
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 105),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        labelStyle:
            TextStyle(color: tint.ink(context), fontWeight: FontWeight.w700),
        backgroundColor: tint.fill(context),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        onPressed: _canEdit ? _editWords : null,
      );

  Widget _emptyVocabulary(BuildContext context) {
    final isCollection = _collectionKey != allPracticeWords;
    return PracticeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isCollection
                  ? 'No words in this collection yet.'
                  : 'Add some vocabulary to start practising.',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: _canEdit ? () => _openVocabulary(add: true) : null,
                  child: const Text('Add words'),
                ),
                if (isCollection)
                  TextButton(
                    onPressed: _canEdit ? _chooseCollection : null,
                    child: const Text('Choose another collection'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.state, required this.onResume});

  final PracticeSessionState state;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final language = practiceLanguage(state.exercise);
    final total = state.exercise.questions.length;
    final answered = state.results.length.clamp(0, total);
    final progress = total == 0 ? 0.0 : answered / total;
    final label = '$answered of $total complete';
    return Material(
      color: dark ? const Color(0xFF3B2A56) : const Color(0xFFE9D9FB),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showBook = constraints.maxWidth >= 240 &&
                MediaQuery.textScalerOf(context).scale(16) <= 23;
            return Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        language == null
                            ? 'Continue practice'
                            : '$language practice',
                        style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900, height: 1.08),
                      ),
                      const SizedBox(height: 6),
                      Text(label, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 8),
                      ExcludeSemantics(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: progress),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 450),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) =>
                              LinearProgressIndicator(
                            value: value,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(8),
                            backgroundColor:
                                practiceInk(context).withValues(alpha: 0.22),
                            color: practiceInk(context),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      PracticeButton(
                          label: 'Resume',
                          icon: Icons.play_arrow_rounded,
                          compact: true,
                          onPressed: onResume),
                    ],
                  ),
                ),
                if (showBook) ...[
                  const SizedBox(width: 10),
                  PracticeBook(
                      size: (constraints.maxWidth * 0.43)
                          .clamp(88, 140)
                          .toDouble()),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

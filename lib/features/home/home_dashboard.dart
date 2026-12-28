import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/dictionary_membership.dart';
import 'package:LingoMate/features/home/dictionary_pagination.dart';
import 'package:LingoMate/features/home/home_profile_controller.dart';
import 'package:LingoMate/features/home/home_profile_menu.dart';
import 'package:LingoMate/features/home/home_profile_preferences.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/home/lingulia_help_card.dart';
import 'package:LingoMate/features/phrase_management/change_phrase_category_dialog.dart';
import 'package:LingoMate/features/phrase_management/collection_meaning.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech.dart';
import 'package:LingoMate/features/phrase_management/save_phrase_dialog.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_chrome.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/shared/widgets/random_phrase.dart';
import 'package:LingoMate/shared/widgets/word_of_the_day_flip.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Unified Home: collapsing dashboard + Dictionary as the everyday surface.
class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  static const _allFilter = '__all__';

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _quickAddController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _savingQuickAdd = false;

  int? _dueCount;
  bool _loadingDue = true;

  VocabularyEngine? _vocabularyEngine;
  DefaultProgressEngine? _progressEngine;
  final Map<String, StreamSubscription<List<VocabularyItem>>> _vocabSubs = {};
  StreamSubscription<List<Mastery>>? _masterySub;

  final Map<String, List<VocabularyItem>> _itemsByLanguage = {};
  List<String> _collectionCodes = const [];
  Set<String> _removedCodes = const {};
  Map<String, Mastery> _masteryById = {};
  String _languageFilter = _allFilter;
  String _searchQuery = '';
  int _dictionaryPage = 0;
  bool _loadingDictionary = true;
  String? _dictionaryError;
  Uint8List? _profilePicture;

  VocabularyEngine get _vocabulary =>
      _vocabularyEngine ??= DefaultVocabularyEngine();

  String get _quickAddLabel => _languageFilter == _allFilter
      ? 'Add'
      : 'Add to ${languageDisplayName(_languageFilter)}';

  DefaultProgressEngine get _progress =>
      _progressEngine ??= DefaultProgressEngine();

  @override
  void initState() {
    super.initState();
    _loadDue();
    _bindDictionary();
    homeProfileController.addListener(_loadProfilePicture);
    _loadProfilePicture();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _quickAddController.dispose();
    _scrollController.dispose();
    for (final sub in _vocabSubs.values) {
      unawaited(sub.cancel());
    }
    unawaited(_masterySub?.cancel());
    homeProfileController.removeListener(_loadProfilePicture);
    super.dispose();
  }

  Future<void> _loadProfilePicture() async {
    final uid = _signedIn ? FirebaseAuth.instance.currentUser?.uid : null;
    if (uid == null) {
      if (mounted && _profilePicture != null) {
        setState(() => _profilePicture = null);
      }
      return;
    }
    try {
      final bytes = await HomeProfilePreferences(uid).loadPicture();
      if (!mounted) return;
      setState(() => _profilePicture = bytes);
    } catch (_) {
      if (mounted) setState(() => _profilePicture = null);
    }
  }

  bool get _signedIn {
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      // Unsigned widget tests / preview before Firebase.initializeApp.
      return false;
    }
  }

  Future<void> _loadDue() async {
    if (!_signedIn) {
      if (mounted) {
        setState(() {
          _dueCount = null;
          _loadingDue = false;
        });
      }
      return;
    }
    try {
      final RetentionEngine retention = DefaultRetentionEngine();
      final due = await retention.getDueVocabulary(
        config: const RetentionConfig(),
        applySessionLimit: false,
      );
      if (!mounted) return;
      setState(() {
        _dueCount = due.length;
        _loadingDue = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dueCount = null;
        _loadingDue = false;
      });
    }
  }

  Future<void> _bindDictionary() async {
    if (!_signedIn) {
      if (mounted) {
        setState(() {
          _itemsByLanguage.clear();
          _masteryById = {};
          _loadingDictionary = false;
          _dictionaryError = null;
        });
      }
      return;
    }

    setState(() {
      _loadingDictionary = true;
      _dictionaryError = null;
    });

    try {
      final codes =
          await LanguageCollectionStore.readCodes(includeRemoved: true);
      final removed = await LanguageCollectionStore.readRemovedCodes();
      if (!mounted) return;

      for (final sub in _vocabSubs.values) {
        unawaited(sub.cancel());
      }
      _vocabSubs.clear();
      _itemsByLanguage.clear();
      _collectionCodes = {...codes, ..._collectionCodes}.toList();
      _removedCodes = removed;

      _resetLanguageFilterIfMissing();

      for (final code in _collectionCodes) {
        _watchCollection(code);
      }

      await _masterySub?.cancel();
      try {
        _masterySub = _progress.watchMastery().listen((records) {
          if (!mounted) return;
          setState(() {
            _masteryById = {
              for (final record in records) record.vocabularyId: record,
            };
          });
        });
      } catch (_) {
        // Mastery is optional for dictionary cards; saved phrases still show.
      }

      if (codes.isEmpty && mounted) {
        setState(() => _loadingDictionary = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dictionaryError = 'Could not load saved phrases.';
        _loadingDictionary = false;
      });
    }
  }

  void _watchCollection(String code) {
    _vocabSubs.putIfAbsent(
      code,
      () => _vocabulary.watchLanguage(code).listen(
        (items) {
          if (!mounted) return;
          setState(() {
            _itemsByLanguage[code] = items;
            _loadingDictionary = false;
            _resetLanguageFilterIfMissing();
            _clampDictionaryPage();
          });
        },
        onError: (_) {
          if (!mounted) return;
          setState(() {
            _dictionaryError = 'Could not load saved phrases.';
            _loadingDictionary = false;
          });
        },
      ),
    );
  }

  void _open(ShellFeature feature) {
    MainShellScope.of(context).openFeature(feature);
  }

  Future<void> _quickAdd() async {
    final phrase = _quickAddController.text.trim();
    if (phrase.isEmpty || _savingQuickAdd) return;

    setState(() => _savingQuickAdd = true);
    try {
      final collection = await savePhraseToCollection(
        context,
        vocabulary: () => _vocabulary,
        phrase: phrase,
        collectionCode: _languageFilter == _allFilter ? null : _languageFilter,
        filterCodes: _itemsByLanguage['General']
            ?.map((item) => item.languageCode)
            .toList(),
      );
      if (!mounted || collection == null) return;
      if (_quickAddController.text.trim() == phrase) {
        _quickAddController.clear();
      }
      setState(() {
        if (!_collectionCodes.contains(collection)) {
          _collectionCodes = [..._collectionCodes, collection];
        }
        _dictionaryPage = 0;
      });
      _watchCollection(collection);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Phrase added to ${languageDisplayName(collection)}.'),
        ),
      );
    } on PhraseSaveException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.translationFailed
              ? '${error.message} Try again.'
              : error.message),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not add that phrase.')),
      );
    } finally {
      if (mounted) setState(() => _savingQuickAdd = false);
    }
  }

  Future<void> _changePhraseCategory(VocabularyItem item) async {
    if (!_signedIn) return;
    final moved = await showChangePhraseCategoryDialog(
      context,
      vocabulary: _vocabulary,
      item: item,
      filterCodes: _itemsByLanguage['General']
          ?.map((phrase) => phrase.languageCode)
          .toList(),
    );
    if (!mounted || moved == null) return;
    if (!_collectionCodes.contains(moved)) {
      setState(() => _collectionCodes = [..._collectionCodes, moved]);
    }
    _watchCollection(moved);
  }

  Future<void> _deletePhrase(VocabularyItem item) async {
    if (!_signedIn) return;
    try {
      await _vocabulary.delete(
        item.id,
        languageCode: storedCollectionCode(item),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete that phrase.')),
      );
    }
  }

  List<String> get _phraseLanguageCodes => !_signedIn
      ? const []
      : collectionChoiceCodes(
          collectionCodes: _collectionCodes,
          generalPhraseCodes: (_itemsByLanguage['General'] ?? [])
              .map((item) => item.languageCode),
          removedCodes: _removedCodes,
        );

  void _resetLanguageFilterIfMissing() {
    if (_languageFilter == _allFilter) return;
    final stillPresent = _phraseLanguageCodes.any(
      (code) => languageCodesMatch(code, _languageFilter),
    );
    if (!stillPresent) {
      _languageFilter = _allFilter;
    }
  }

  List<VocabularyItem> get _allItems {
    final seen = <String>{};
    final items = <VocabularyItem>[];
    for (final entry in _itemsByLanguage.entries) {
      for (final item in entry.value) {
        final key = '${item.legacyCollection ?? entry.key}::${item.id}';
        if (seen.add(key)) items.add(item);
      }
    }
    items.sort((a, b) {
      final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final byTime = bTime.compareTo(aTime);
      if (byTime != 0) return byTime;
      return a.surfaceForm.toLowerCase().compareTo(b.surfaceForm.toLowerCase());
    });
    return items;
  }

  List<VocabularyItem> get _visibleItems {
    final needle = _searchQuery.trim().toLowerCase();
    return _allItems.where((item) {
      if (_languageFilter != _allFilter &&
          !matchesDictionaryCollection(item, _languageFilter)) {
        return false;
      }
      if (needle.isEmpty) return true;
      final hay = [
        item.surfaceForm,
        item.gloss ?? '',
        item.lemma ?? '',
        languageDisplayName(item.languageCode),
      ].join(' ').toLowerCase();
      return hay.contains(needle);
    }).toList();
  }

  void _clampDictionaryPage() {
    _dictionaryPage =
        clampDictionaryPage(_dictionaryPage, _visibleItems.length);
  }

  List<VocabularyItem> get _pagedItems =>
      dictionaryPageItems(_visibleItems, _dictionaryPage);

  Color _statusColor(VocabularyItem item, LinguliaColors colors) {
    final mastery = _masteryById[item.id];
    if (mastery == null) return colors.success;
    final due = mastery.nextReviewAt == null ||
        !mastery.nextReviewAt!.isAfter(DateTime.now());
    if (due) return const Color(0xFFF59E0B);
    final stage = MasteryStageX.fromLevel(mastery.level);
    if (stage.index >= MasteryStage.known.index) return colors.success;
    return Theme.of(context).colorScheme.primary;
  }

  String _statusLabel(VocabularyItem item) {
    final mastery = _masteryById[item.id];
    if (mastery == null) return 'Saved';
    final due = mastery.nextReviewAt == null ||
        !mastery.nextReviewAt!.isAfter(DateTime.now());
    final stage = MasteryStageX.fromLevel(mastery.level).label;
    return due ? '$stage · due for review' : stage;
  }

  void _speak(VocabularyItem item) {
    playPhrase(
      context,
      item.surfaceForm,
      speechLocaleFor(item.languageCode, text: item.surfaceForm),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    // Solid brand purple for the Lingulia header; matches the status area.
    final headerBand = linguliaHeaderColor(context);
    final items = _visibleItems;
    final pageItems = _pagedItems;
    final showPagination = dictionaryShowsPagination(items.length);
    final pageCount = dictionaryPageCount(items.length);
    final safePage = clampDictionaryPage(_dictionaryPage, items.length);

    return CollectionMeaningScope(
        child: Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientShell(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            key: const Key('home_scroll_view'),
            controller: _scrollController,
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedHeaderDelegate(
                  height: 72,
                  background: headerBand,
                  child: Padding(
                    key: const Key('lingulia_header'),
                    padding: const EdgeInsets.fromLTRB(
                      LinguliaTokens.spaceLg,
                      4,
                      LinguliaTokens.spaceSm,
                      4,
                    ),
                    child: Row(
                      children: [
                        LinguliaHelpTrigger(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              0,
                              4,
                              8,
                              4,
                            ),
                            child: Container(
                              key: const Key('lingulia_logo'),
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                gradient: LinguliaTokens.brandGradient,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.menu_book_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Lingulia',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: linguliaHeaderForeground,
                                    ),
                              ),
                              Text(
                                'Memorising Made Simple',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: linguliaHeaderForeground
                                          .withValues(alpha: 0.86),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('home_profile_avatar'),
                          tooltip: 'Profile',
                          onPressed: () => showHomeProfileMenu(
                            context,
                            onChanged: () {
                              homeProfileController.notifyChanged();
                              unawaited(_loadProfilePicture());
                            },
                          ),
                          icon: CircleAvatar(
                            radius: 16,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.22),
                            backgroundImage: _profilePicture == null
                                ? null
                                : MemoryImage(_profilePicture!),
                            child: _profilePicture == null
                                ? const Icon(
                                    Icons.person_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  )
                                : null,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Settings',
                          onPressed: () => _open(ShellFeature.settings),
                          color: linguliaHeaderForeground,
                          icon: const Icon(Icons.settings_outlined),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceSm,
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceMd,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const WordOfTheDayCard(),
                      const SizedBox(height: LinguliaTokens.spaceMd),
                      LinguliaSurface(
                        key: const Key('daily_review_button'),
                        onTap: () => _open(ShellFeature.remember),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            scheme.primary,
                            LinguliaTokens.brandSecondary,
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: LinguliaTokens.spaceMd),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Daily Review',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _loadingDue
                                        ? 'Checking due words…'
                                        : _dueCount == null
                                            ? 'Open Remember to review your phrases.'
                                            : _dueCount == 0
                                                ? 'Nothing due right now — keep exploring.'
                                                : '$_dueCount word${_dueCount == 1 ? '' : 's'} due for review',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Colors.white.withValues(
                                            alpha: 0.9,
                                          ),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceMd),
                      Row(
                        children: [
                          Expanded(
                            child: CompactShortcutTile(
                              key: const Key('shortcut_collections'),
                              icon: Icons.layers_outlined,
                              label: 'Collections',
                              onTap: () => _open(ShellFeature.collections),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: CompactShortcutTile(
                              key: const Key('shortcut_remember'),
                              icon: Icons.psychology_outlined,
                              label: 'Remember',
                              color: LinguliaTokens.brandAccent,
                              onTap: () => _open(ShellFeature.remember),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: CompactShortcutTile(
                              key: const Key('shortcut_games'),
                              icon: Icons.sports_esports_outlined,
                              label: 'Games',
                              color: LinguliaTokens.brandSecondary,
                              onTap: () => _open(ShellFeature.gamesHub),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: CompactShortcutTile(
                              key: const Key('shortcut_ai'),
                              icon: Icons.auto_awesome,
                              label: 'AI Practice',
                              color: LinguliaTokens.brandAccent,
                              onTap: () => _open(ShellFeature.aiPractice),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedHeaderDelegate(
                  height: 216,
                  background: Colors.transparent,
                  overlapBackground: colors.gradientTop,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      LinguliaTokens.spaceLg,
                      LinguliaTokens.spaceSm,
                      LinguliaTokens.spaceLg,
                      LinguliaTokens.spaceSm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Dictionary',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: LinguliaTokens.spaceSm),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const Key('home_quick_add_field'),
                                controller: _quickAddController,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => unawaited(_quickAdd()),
                                decoration: InputDecoration(
                                  hintText: 'Enter a word or phrase',
                                  filled: true,
                                  fillColor: colors.cardFill,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: LinguliaTokens.spaceMd,
                                    vertical: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      LinguliaTokens.radiusPill,
                                    ),
                                    borderSide: BorderSide(
                                      color: scheme.primary,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      LinguliaTokens.radiusPill,
                                    ),
                                    borderSide: BorderSide(
                                      color: scheme.primary,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      LinguliaTokens.radiusPill,
                                    ),
                                    borderSide: BorderSide(
                                      color: scheme.primary,
                                      width: 1.6,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: LinguliaTokens.spaceSm),
                            Material(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(
                                LinguliaTokens.radiusSm,
                              ),
                              child: Semantics(
                                button: true,
                                label: _quickAddLabel,
                                child: Tooltip(
                                  message: _quickAddLabel,
                                  child: InkWell(
                                    key: const Key('home_quick_add_button'),
                                    onTap: _savingQuickAdd
                                        ? null
                                        : () => unawaited(_quickAdd()),
                                    borderRadius: BorderRadius.circular(
                                      LinguliaTokens.radiusSm,
                                    ),
                                    child: const SizedBox(
                                      width: 72,
                                      height: 48,
                                      child: Center(
                                        child: Icon(
                                          Icons.arrow_forward_rounded,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: LinguliaTokens.spaceSm),
                        Container(
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            borderRadius: BorderRadius.circular(
                              LinguliaTokens.radiusPill,
                            ),
                            border: Border.all(
                              color: Colors.white,
                              width: 2,
                            ),
                          ),
                          child: TextField(
                            key: const Key('home_dictionary_search'),
                            controller: _searchController,
                            onChanged: (value) {
                              setState(() {
                                _searchQuery = value;
                                _clampDictionaryPage();
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Search your phrases',
                              prefixIcon: const Icon(
                                Icons.search,
                                color: Colors.white,
                              ),
                              hintStyle: const TextStyle(
                                color: Colors.white,
                              ),
                              filled: true,
                              fillColor: scheme.primary,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: LinguliaTokens.spaceMd,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  LinguliaTokens.radiusPill,
                                ),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  LinguliaTokens.radiusPill,
                                ),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  LinguliaTokens.radiusPill,
                                ),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            style: const TextStyle(color: Colors.white),
                            cursorColor: Colors.white,
                          ),
                        ),
                        const SizedBox(height: LinguliaTokens.spaceSm),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _FilterChip(
                                key: const Key('home_filter_all'),
                                label: 'All',
                                selected: _languageFilter == _allFilter,
                                onTap: () => setState(() {
                                  _languageFilter = _allFilter;
                                  _clampDictionaryPage();
                                }),
                              ),
                              for (final code in _phraseLanguageCodes)
                                _FilterChip(
                                  key: Key('home_filter_$code'),
                                  label: languageDisplayName(code),
                                  selected: languageCodesMatch(
                                    _languageFilter,
                                    code,
                                  ),
                                  onTap: () => setState(() {
                                    _languageFilter = code;
                                    _clampDictionaryPage();
                                  }),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!_signedIn)
                SliverToBoxAdapter(
                  child: _DictionaryEmptyState(
                    icon: Icons.lock_outline,
                    title: 'Sign in to see your dictionary',
                    subtitle:
                        'Saved phrases appear here after you sign in. Nothing is shown until then.',
                  ),
                )
              else if (_loadingDictionary)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(LinguliaTokens.spaceXl),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (_dictionaryError != null)
                SliverToBoxAdapter(
                  child: _DictionaryEmptyState(
                    icon: Icons.error_outline,
                    title: _dictionaryError!,
                    subtitle: 'Pull to refresh is not required — reopen Home.',
                  ),
                )
              else if (_allItems.isEmpty)
                const SliverToBoxAdapter(
                  child: _DictionaryEmptyState(
                    icon: Icons.menu_book_outlined,
                    title: 'No saved phrases yet',
                    subtitle: 'Add a phrase to start your dictionary.',
                  ),
                )
              else if (items.isEmpty)
                SliverToBoxAdapter(
                  child: _DictionaryEmptyState(
                    icon: Icons.search_off,
                    title: 'No phrases match',
                    subtitle: _searchQuery.trim().isEmpty
                        ? 'No saved phrases in this language yet.'
                        : 'Try a different search or language filter.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    LinguliaTokens.spaceLg,
                    0,
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceXl,
                  ),
                  sliver: SliverList.separated(
                    itemCount: pageItems.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: LinguliaTokens.spaceSm),
                    itemBuilder: (context, index) {
                      final item = pageItems[index];
                      return _DictionaryPhraseCard(
                        item: item,
                        statusColor: _statusColor(item, colors),
                        statusLabel: _statusLabel(item),
                        onSpeak: () => _speak(item),
                        onDelete: () => unawaited(_deletePhrase(item)),
                        onChangeCategory: () =>
                            unawaited(_changePhraseCategory(item)),
                      );
                    },
                  ),
                ),
              if (showPagination)
                SliverToBoxAdapter(
                  child: DictionaryPager(
                    page: safePage,
                    pageCount: pageCount,
                    onPrevious: safePage > 0
                        ? () => setState(() => _dictionaryPage = safePage - 1)
                        : null,
                    onNext: safePage < pageCount - 1
                        ? () => setState(() => _dictionaryPage = safePage + 1)
                        : null,
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: 96),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}

class _PinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  _PinnedHeaderDelegate({
    required this.height,
    required this.child,
    required this.background,
    this.overlapBackground,
  });

  final double height;
  final Widget child;
  final Color background;
  final Color? overlapBackground;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final fill =
        overlapsContent ? (overlapBackground ?? background) : background;
    return DecoratedBox(
      decoration:
          BoxDecoration(color: fill, borderRadius: linguliaHeaderCorners),
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedHeaderDelegate oldDelegate) {
    return height != oldDelegate.height ||
        background != oldDelegate.background ||
        overlapBackground != oldDelegate.overlapBackground ||
        child != oldDelegate.child;
  }
}

class DictionaryPager extends StatelessWidget {
  const DictionaryPager({
    required this.page,
    required this.pageCount,
    required this.onPrevious,
    required this.onNext,
  });

  final int page;
  final int pageCount;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LinguliaTokens.spaceLg,
        0,
        LinguliaTokens.spaceLg,
        LinguliaTokens.spaceMd,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            key: const Key('home_dictionary_page_prev'),
            tooltip: 'Previous page',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
            color: scheme.primary,
          ),
          Text(
            '${page + 1} / $pageCount',
            key: const Key('home_dictionary_page_label'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          IconButton(
            key: const Key('home_dictionary_page_next'),
            tooltip: 'Next page',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
            color: scheme.primary,
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(right: LinguliaTokens.spaceSm),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
          border: linguliaDarkOutlineBorder(context),
        ),
        child: Material(
          color: selected
              ? scheme.primary
              : scheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DictionaryEmptyState extends StatelessWidget {
  const _DictionaryEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LinguliaTokens.spaceLg,
        LinguliaTokens.spaceLg,
        LinguliaTokens.spaceLg,
        LinguliaTokens.spaceXl,
      ),
      child: LinguliaSurface(
        darkOutline: true,
        child: Column(
          children: [
            Icon(icon, size: 36, color: colors.mutedText),
            const SizedBox(height: LinguliaTokens.spaceSm),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}

class _DictionaryPhraseCard extends StatelessWidget {
  const _DictionaryPhraseCard({
    required this.item,
    required this.statusColor,
    required this.statusLabel,
    required this.onSpeak,
    required this.onDelete,
    required this.onChangeCategory,
  });

  final VocabularyItem item;
  final Color statusColor;
  final String statusLabel;
  final VoidCallback onSpeak;
  final VoidCallback onDelete;
  final VoidCallback onChangeCategory;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    return LinguliaSurface(
      darkOutline: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: Key('home_phrase_category_${item.id}'),
                    onTap: onChangeCategory,
                    borderRadius: BorderRadius.circular(
                      LinguliaTokens.radiusPill,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(
                          LinguliaTokens.radiusPill,
                        ),
                      ),
                      child: Text(
                        dictionaryCardLabel(item),
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Tooltip(
                      message: statusLabel,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.surfaceForm,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: CollectionMeaningText(
                    item,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.mutedText,
                        ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('home_phrase_speaker_${item.id}'),
            tooltip: 'Play phrase',
            onPressed: onSpeak,
            style: IconButton.styleFrom(
              backgroundColor: scheme.primary.withValues(alpha: 0.12),
            ),
            icon: Icon(Icons.volume_up_rounded, color: scheme.primary),
          ),
          IconButton(
            key: Key('home_phrase_delete_${item.id}'),
            tooltip: 'Delete phrase',
            onPressed: onDelete,
            icon: Icon(Icons.delete, color: Colors.red.shade400),
          ),
        ],
      ),
    );
  }
}

/// Styled Word of the Day card reusing [RandomPhraseWidget] data source.
class WordOfTheDayCard extends StatefulWidget {
  const WordOfTheDayCard({super.key});

  @override
  State<WordOfTheDayCard> createState() => _WordOfTheDayCardState();
}

class _WordOfTheDayCardState extends State<WordOfTheDayCard> {
  final _cardKey = GlobalKey();
  String _phrase = 'Loading...';
  VocabularyItem? _item;
  bool _flipOpen = false;

  static const _placeholderPhrases = {
    'Loading...',
    'Add a phrase to get started',
    'No phrases available',
    'Error fetching phrase',
    'No phrase found',
  };

  bool get _canFlip =>
      _item != null && !_placeholderPhrases.contains(_phrase) && !_flipOpen;

  Future<void> _openFlip() async {
    final item = _item;
    if (!_canFlip || item == null) return;
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    setState(() => _flipOpen = true);
    try {
      await showWordOfTheDayFlip(
        context,
        origin: origin,
        item: item,
        phrase: _phrase,
      );
    } finally {
      if (mounted) setState(() => _flipOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: _flipOpen ? 0 : 1,
      child: Semantics(
        button: _canFlip,
        label: 'Word of the Day card',
        child: GestureDetector(
          key: const Key('word_of_the_day_card'),
          behavior: HitTestBehavior.opaque,
          onTap: _canFlip ? _openFlip : null,
          child: KeyedSubtree(
            key: _cardKey,
            child: LinguliaSurface(
              padding: EdgeInsets.zero,
              darkOutline: true,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LinguliaTokens.spaceMd,
                        vertical: LinguliaTokens.spaceSm,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            LinguliaTokens.brandPrimary,
                            LinguliaTokens.brandAccent,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.auto_awesome,
                              color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Word of the Day',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          if (Theme.of(context).brightness ==
                              Brightness.dark) ...[
                            const SizedBox(width: 8),
                            Text(
                              'Tap for translation',
                              key: const Key('word_of_the_day_hint'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.62),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    RandomPhraseWidget(
                      compact: true,
                      onChanged: (phrase, item, _) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          setState(() {
                            _phrase = phrase;
                            _item = item;
                          });
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

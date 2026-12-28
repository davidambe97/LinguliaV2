import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/dictionary_membership.dart';
import 'package:LingoMate/features/home/language_code_picker.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/collection_meaning.dart';
import 'package:LingoMate/features/phrase_management/phrase_speak_button.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';
import 'package:LingoMate/shared/storage/practice_language_preferences.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Menu Dictionary: every saved phrase in a table, with language filters.
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key, this.initialCollection});

  final String? initialCollection;

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  static const _allFilter = '__all__';

  VocabularyEngine? _engine;
  VocabularyEngine get _vocabulary => _engine ??= DefaultVocabularyEngine();
  final Map<String, List<VocabularyItem>> _itemsByLanguage = {};
  final List<StreamSubscription<List<VocabularyItem>>> _vocabSubs = [];
  final _search = TextEditingController();
  List<String> _collectionCodes = const [];
  Set<String> _removedCodes = const {};

  bool _loading = true;
  bool _assigningLanguage = false;
  String? _error;
  String _languageFilter = _allFilter;

  bool get _signedIn {
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCollection;
    if (initial != null) {
      _languageFilter =
          LanguageCollectionStore.normalizeCode(initial) ?? _allFilter;
    }
    unawaited(_bindDictionary());
  }

  @override
  void dispose() {
    _search.dispose();
    for (final sub in _vocabSubs) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }

  Future<void> _bindDictionary() async {
    if (!_signedIn) {
      if (mounted) {
        setState(() {
          _itemsByLanguage.clear();
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final codes =
          await LanguageCollectionStore.readCodes(includeRemoved: true);
      final removed = await LanguageCollectionStore.readRemovedCodes();
      if (!mounted) return;

      for (final sub in _vocabSubs) {
        unawaited(sub.cancel());
      }
      _vocabSubs.clear();
      _itemsByLanguage.clear();
      _collectionCodes = codes;
      _removedCodes = removed;
      _resetLanguageFilterIfMissing();

      for (final code in codes) {
        _vocabSubs.add(
          _vocabulary.watchLanguage(code).listen(
            (items) {
              if (!mounted) return;
              setState(() {
                _itemsByLanguage[code] = items;
                _loading = false;
                _resetLanguageFilterIfMissing();
              });
            },
            onError: (_) {
              if (!mounted) return;
              setState(() {
                _error = 'Could not load saved phrases.';
                _loading = false;
              });
            },
          ),
        );
      }

      if (codes.isEmpty && mounted) {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load saved phrases.';
        _loading = false;
      });
    }
  }

  List<VocabularyItem> get _allItems {
    final seen = <String>{};
    final items = <VocabularyItem>[];
    for (final entry in _itemsByLanguage.entries) {
      for (final item in entry.value) {
        final collection = item.legacyCollection ?? entry.key;
        final key = '$collection::${item.id}';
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

  Future<void> _assignLanguage(VocabularyItem item) async {
    if (_assigningLanguage) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    setState(() => _assigningLanguage = true);
    try {
      final code = await showLanguageCodePicker(
        context,
        title: 'Assign phrase language',
        current: practiceLanguageCode(item.languageCode),
      );
      if (code == null ||
          !mounted ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return;
      }
      await _vocabulary.updateItem(item.copyWith(languageCode: code),
          preserveCollection: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not assign the phrase language.')),
        );
      }
    } finally {
      if (mounted) setState(() => _assigningLanguage = false);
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
    if (!_itemsByLanguage.containsKey('General') &&
        !_removedCodes.contains(_languageFilter)) {
      return;
    }
    final stillPresent = _phraseLanguageCodes.any(
      (code) => languageCodesMatch(code, _languageFilter),
    );
    if (!stillPresent) {
      _languageFilter = _allFilter;
    }
  }

  List<VocabularyItem> get _visibleItems {
    final needle = _search.text.trim().toLowerCase();
    return _allItems.where((item) {
      if (_languageFilter != _allFilter &&
          !matchesDictionaryCollection(item, _languageFilter)) {
        return false;
      }
      return needle.isEmpty ||
          [
            item.surfaceForm,
            item.gloss ?? '',
            item.lemma ?? '',
            languageDisplayName(item.languageCode),
          ].any((value) => value.toLowerCase().contains(needle));
    }).toList();
  }

  String _meaning(VocabularyItem item) {
    final gloss = item.gloss?.trim() ?? '';
    if (gloss.isEmpty) return 'No meaning saved';
    return gloss;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = _visibleItems;
    final tableText = scheme.onSurface;
    final tableMuted = scheme.onSurface.withValues(alpha: 0.72);
    final tableRule = tableText.withValues(alpha: 0.14);

    return CollectionMeaningScope(
        child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const LearnHomeButton(),
        title: const Text('Dictionary'),
      ),
      body: GradientShell(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: TextField(
                    key: const Key('dictionary_search'),
                    controller: _search,
                    enabled: _signedIn,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search phrases or meanings',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () => setState(_search.clear),
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceMd,
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceSm,
                  ),
                  child: SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _DictionaryFilterChip(
                          key: const Key('dictionary_filter_all'),
                          label: 'All',
                          selected: _languageFilter == _allFilter,
                          onTap: () =>
                              setState(() => _languageFilter = _allFilter),
                        ),
                        for (final code in _phraseLanguageCodes)
                          _DictionaryFilterChip(
                            key: Key('dictionary_filter_$code'),
                            label: languageDisplayName(code),
                            selected: languageCodesMatch(_languageFilter, code),
                            onTap: () => setState(() => _languageFilter = code),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _languageFilter != _allFilter && items.isNotEmpty
                          ? ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                              itemCount: items.length,
                              separatorBuilder: (_, __) => const SizedBox(
                                  height: LinguliaTokens.spaceSm),
                              itemBuilder: (context, index) {
                                final item = items[index];
                                return LinguliaSurface(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        dictionaryCardLabel(item),
                                        style: TextStyle(color: scheme.primary),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.surfaceForm,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                      const SizedBox(height: 4),
                                      CollectionMeaningText(
                                        item,
                                        style: TextStyle(color: tableMuted),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(
                                LinguliaTokens.spaceLg,
                                0,
                                LinguliaTokens.spaceLg,
                                LinguliaTokens.spaceLg,
                              ),
                              children: [
                                if (_error != null)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: LinguliaTokens.spaceMd,
                                    ),
                                    child: Text(
                                      _error!,
                                      style: TextStyle(color: scheme.error),
                                    ),
                                  ),
                                LinguliaSurface(
                                  padding: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      _DictionaryTableHeader(color: tableMuted),
                                      Divider(height: 1, color: tableRule),
                                      if (!_signedIn)
                                        _DictionaryTableMessage(
                                          message:
                                              'Sign in to see your saved phrases. Nothing is shown until then.',
                                          color: tableText,
                                        )
                                      else if (items.isEmpty)
                                        _DictionaryTableMessage(
                                          message: _search.text
                                                  .trim()
                                                  .isNotEmpty
                                              ? 'No phrases match your search.'
                                              : _languageFilter != _allFilter
                                                  ? 'No phrases in this collection yet.'
                                                  : 'No saved phrases yet.',
                                          color: tableText,
                                        )
                                      else
                                        for (var i = 0;
                                            i < items.length;
                                            i++) ...[
                                          _DictionaryTableRow(
                                            item: items[i],
                                            language: languageDisplayName(
                                              items[i].languageCode,
                                            ),
                                            onAssignLanguage:
                                                practiceLanguageCode(items[i]
                                                                    .recordedLanguageCode ??
                                                                items[i]
                                                                    .languageCode) ==
                                                            null &&
                                                        !_assigningLanguage
                                                    ? () => _assignLanguage(
                                                        items[i])
                                                    : null,
                                            meaning: _meaning(items[i]),
                                            meaningMuted: items[i]
                                                    .gloss
                                                    ?.trim()
                                                    .isEmpty ??
                                                true,
                                            muted: tableMuted,
                                            shaded: i.isOdd,
                                          ),
                                          if (i != items.length - 1)
                                            Divider(
                                                height: 1, color: tableRule),
                                        ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }
}

class _DictionaryFilterChip extends StatelessWidget {
  const _DictionaryFilterChip({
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
      child: Material(
        color:
            selected ? scheme.primary : scheme.primary.withValues(alpha: 0.12),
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
    );
  }
}

class _DictionaryTableHeader extends StatelessWidget {
  const _DictionaryTableHeader({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = theme.textTheme.labelLarge?.copyWith(
      color: color,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.3,
    );
    return Container(
      key: const Key('dictionary_table_header'),
      color: theme.colorScheme.primary.withValues(alpha: 0.10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: _DictionaryCells(
        phrase: Text('Phrase', style: heading),
        language: Text('Language', style: heading),
        meaning: Text('Meaning', style: heading),
      ),
    );
  }
}

class _DictionaryTableRow extends StatelessWidget {
  const _DictionaryTableRow({
    required this.item,
    required this.language,
    required this.meaning,
    required this.meaningMuted,
    required this.muted,
    required this.shaded,
    this.onAssignLanguage,
  });

  final VocabularyItem item;
  final String language;
  final String meaning;
  final bool meaningMuted;
  final Color muted;
  final bool shaded;
  final VoidCallback? onAssignLanguage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      color: shaded ? scheme.primary.withValues(alpha: 0.045) : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: _DictionaryCells(
        phrase: Row(
          children: [
            Expanded(
              child: Text(
                item.surfaceForm,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            PhraseSpeakButton(
              key: Key('dictionary_phrase_speaker_${item.id}'),
              text: item.surfaceForm,
              languageCode: item.languageCode,
              compact: true,
            ),
          ],
        ),
        language: Align(
          alignment: AlignmentDirectional.centerStart,
          child: onAssignLanguage != null
              ? TextButton(
                  onPressed: onAssignLanguage,
                  style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6)),
                  child: const Text('Assign language',
                      style: TextStyle(fontSize: 12)),
                )
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    child: Text(
                      language,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
        ),
        meaning: Text(
          meaning,
          style: TextStyle(
            color: meaningMuted ? muted : null,
            fontStyle: meaningMuted ? FontStyle.italic : null,
          ),
        ),
      ),
    );
  }
}

class _DictionaryCells extends StatelessWidget {
  const _DictionaryCells({
    required this.phrase,
    required this.language,
    required this.meaning,
  });

  final Widget phrase;
  final Widget language;
  final Widget meaning;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: phrase),
          const SizedBox(width: 8),
          Expanded(flex: 3, child: language),
          const SizedBox(width: 8),
          Expanded(flex: 4, child: meaning),
        ],
      );
}

class _DictionaryTableMessage extends StatelessWidget {
  const _DictionaryTableMessage({
    required this.message,
    required this.color,
  });

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
      child: Text(
        message,
        style: TextStyle(color: color),
      ),
    );
  }
}

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Menu Dictionary: every saved phrase in a table, with language filters.
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  static const _allFilter = '__all__';

  final VocabularyEngine _vocabulary = DefaultVocabularyEngine();
  final Map<String, List<VocabularyItem>> _itemsByLanguage = {};
  final List<StreamSubscription<List<VocabularyItem>>> _vocabSubs = [];

  bool _loading = true;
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
    unawaited(_bindDictionary());
  }

  @override
  void dispose() {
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
      final collections = await _vocabulary.listCollections();
      if (!mounted) return;

      for (final sub in _vocabSubs) {
        unawaited(sub.cancel());
      }
      _vocabSubs.clear();
      _itemsByLanguage.clear();
      _resetLanguageFilterIfMissing();

      for (final collection in collections) {
        final code = collection.languageCode ?? collection.name;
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

      if (collections.isEmpty && mounted) {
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

  List<String> get _phraseLanguageCodes => languageFilterCodesFromPhrases(
        _allItems.map((item) => item.languageCode),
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

  List<VocabularyItem> get _visibleItems {
    return _allItems.where((item) {
      if (_languageFilter == _allFilter) return true;
      return languageCodesMatch(item.languageCode, _languageFilter);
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const LearnHomeButton(),
        title: const Text('Dictionary'),
      ),
      body: GradientShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                      onTap: () => setState(() => _languageFilter = _allFilter),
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
                          child: Column(
                            children: [
                              _DictionaryTableHeader(color: tableMuted),
                              const Divider(height: 1),
                              if (!_signedIn)
                                _DictionaryTableMessage(
                                  message:
                                      'Sign in to see your saved phrases. Nothing is shown until then.',
                                  color: tableText,
                                )
                              else if (items.isEmpty)
                                _DictionaryTableMessage(
                                  message: _allItems.isEmpty
                                      ? 'No saved phrases yet.'
                                      : 'No phrases match this language filter.',
                                  color: tableText,
                                )
                              else
                                for (var i = 0; i < items.length; i++) ...[
                                  _DictionaryTableRow(
                                    phrase: items[i].surfaceForm,
                                    language: languageDisplayName(
                                      items[i].languageCode,
                                    ),
                                    meaning: _meaning(items[i]),
                                    meaningMuted:
                                        items[i].gloss?.trim().isEmpty ?? true,
                                    muted: tableMuted,
                                  ),
                                  if (i != items.length - 1)
                                    const Divider(height: 1),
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
    );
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
    );
  }
}

class _DictionaryTableHeader extends StatelessWidget {
  const _DictionaryTableHeader({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('dictionary_table_header'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              'Phrase',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              'Language',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              'Meaning',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DictionaryTableRow extends StatelessWidget {
  const _DictionaryTableRow({
    required this.phrase,
    required this.language,
    required this.meaning,
    required this.meaningMuted,
    required this.muted,
  });

  final String phrase;
  final String language;
  final String meaning;
  final bool meaningMuted;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              phrase,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(language),
          ),
          Expanded(
            flex: 4,
            child: Text(
              meaning,
              style: TextStyle(
                color: meaningMuted ? muted : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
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

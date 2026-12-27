import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/progress/default_progress_engine.dart';
import 'package:LingoMate/engines/progress/progress_engine.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/collection_vocabulary.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/progress/collection_progress.dart';
import 'package:LingoMate/shared/models/mastery.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Progress counts from vocabulary + mastery.
///
/// Collection rows use real saved words and real mastery records.
class ProgressDashboardSection extends StatefulWidget {
  const ProgressDashboardSection({
    super.key,
    this.progressEngine,
    this.vocabularyEngine,
  });

  final ProgressEngine? progressEngine;
  final VocabularyEngine? vocabularyEngine;

  @override
  State<ProgressDashboardSection> createState() =>
      ProgressDashboardSectionState();
}

class ProgressDashboardSectionState extends State<ProgressDashboardSection>
    with WidgetsBindingObserver {
  late final ProgressEngine _engine;
  late final VocabularyEngine _vocabulary;
  ProgressSummary _summary = ProgressSummary.empty;
  List<CollectionProgress> _collections = const [];
  bool _loading = true;
  String? _collectionError;
  StreamSubscription<User?>? _authSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _engine = widget.progressEngine ?? DefaultProgressEngine();
    _vocabulary = widget.vocabularyEngine ?? DefaultVocabularyEngine();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((_) {
      refresh();
    });
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _collectionError = null;
    });
    ProgressSummary summary = ProgressSummary.empty;
    List<CollectionProgress> collections = const [];
    String? collectionError;
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        summary = await _engine.getSummary();
        collections = await _loadCollectionProgress();
      }
    } catch (_) {
      summary = ProgressSummary.signedInUnavailable;
      collectionError = 'Could not load collection progress.';
    }
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _collections = collections;
      _collectionError = collectionError;
      _loading = false;
    });
  }

  Future<List<CollectionProgress>> _loadCollectionProgress() async {
    final repository = _vocabulary.repository;
    final general = await repository.listForLanguage('General');
    final collections = await loadCollectionChoices(
      repository,
      generalPhraseCodes: general.map((item) => item.languageCode),
    );
    final masteryList = await _engine.watchMastery().first;
    final masteryById = <String, Mastery>{
      for (final record in masteryList) record.vocabularyId: record,
    };

    final rows = <CollectionProgress>[];
    for (final code in collections) {
      final items = await readCollectionVocabulary(
        repository,
        code,
        generalItems: general,
      );
      rows.add(
        collectionProgressFor(
          code: code,
          name: languageDisplayName(code),
          items: items,
          masteryById: masteryById,
        ),
      );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final signedIn = FirebaseAuth.instance.currentUser != null;

    String chipValue(int count) {
      if (!signedIn) return '—';
      if (_summary.unavailable) return '!';
      return '$count';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.cardFill,
            borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(Icons.insights_outlined, color: scheme.primary),
                    const SizedBox(width: LinguliaTokens.spaceSm),
                    Expanded(
                      child: Text(
                        'Progress',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _loading ? null : refresh,
                      icon: _loading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: scheme.primary,
                              ),
                            )
                          : const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: LinguliaTokens.spaceSm),
                Text(
                  !signedIn
                      ? 'Sign in to see live vocabulary and mastery counts.'
                      : _summary.unavailable
                          ? 'Progress data is temporarily unavailable. Pull to refresh.'
                          : 'Counts from your vocabulary lists and mastery records. Use Retention below to review due words.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: LinguliaTokens.spaceMd),
                Wrap(
                  spacing: LinguliaTokens.spaceSm,
                  runSpacing: LinguliaTokens.spaceSm,
                  children: [
                    _CountChip(
                      label: 'Vocabulary',
                      value: chipValue(_summary.vocabularyCount),
                      scheme: scheme,
                      colors: colors,
                    ),
                    _CountChip(
                      label: 'Mastery',
                      value: chipValue(_summary.masteryCount),
                      scheme: scheme,
                      colors: colors,
                    ),
                    _CountChip(
                      label: 'Learning',
                      value: chipValue(_summary.learningAtZero),
                      scheme: scheme,
                      colors: colors,
                    ),
                    _CountChip(
                      label: 'Events',
                      value: chipValue(_summary.recentEventCount),
                      scheme: scheme,
                      colors: colors,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: LinguliaTokens.spaceLg),
        Text(
          'Collections',
          key: const Key('progress_collections_heading'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: LinguliaTokens.spaceSm),
        Text(
          'Mastered words out of the words in each collection.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.mutedText,
              ),
        ),
        const SizedBox(height: LinguliaTokens.spaceMd),
        if (!signedIn)
          _CollectionProgressCard(
            key: const Key('progress_collections_unsigned'),
            child: Text(
              'Sign in to see collection progress. Nothing is counted until then.',
              style: TextStyle(color: colors.mutedText),
            ),
          )
        else if (_collectionError != null)
          _CollectionProgressCard(
            child: Text(
              _collectionError!,
              style: TextStyle(color: scheme.error),
            ),
          )
        else if (_loading)
          const Padding(
            padding: EdgeInsets.all(LinguliaTokens.spaceMd),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_collections.isEmpty)
          _CollectionProgressCard(
            child: Text(
              'No collections yet.',
              style: TextStyle(color: colors.mutedText),
            ),
          )
        else
          for (final row in _collections) ...[
            _CollectionProgressCard(
              key: Key('progress_collection_${row.code}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    row.isEmpty
                        ? 'No words in this collection yet.'
                        : '${row.masteredCount} of ${row.wordCount} mastered',
                    style: TextStyle(color: colors.mutedText),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
          ],
      ],
    );
  }
}

class _CollectionProgressCard extends StatelessWidget {
  const _CollectionProgressCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cardFill,
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
        child: child,
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.value,
    required this.scheme,
    required this.colors,
  });

  final String label;
  final String value;
  final ColorScheme scheme;
  final LinguliaColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      padding: const EdgeInsets.symmetric(
        horizontal: LinguliaTokens.spaceMd,
        vertical: LinguliaTokens.spaceSm,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.35)),
        color: scheme.surface.withValues(alpha: 0.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.mutedText,
                ),
          ),
        ],
      ),
    );
  }
}

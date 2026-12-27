import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'dart:async';

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_vocabulary.dart';
import 'package:LingoMate/features/home/home_profile_controller.dart';
import 'package:LingoMate/features/home/home_profile_preferences.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/word_of_the_day_flip.dart';
import 'package:LingoMate/theme/app_theme.dart';

class RandomPhraseWidget extends StatefulWidget {
  const RandomPhraseWidget({super.key, this.compact = false});

  /// When true, omit the legacy indigo card chrome (parent supplies surface).
  final bool compact;

  @override
  State<RandomPhraseWidget> createState() => _RandomPhraseWidgetState();
}

class _RandomPhraseWidgetState extends State<RandomPhraseWidget> {
  String _randomPhrase = 'Loading...';
  String _randomMeaning = '';
  String _randomLanguage = 'General';
  VocabularyItem? _item;
  bool _flipOpen = false;
  Timer? _timer;

  static const _placeholderPhrases = {
    'Loading...',
    'Add a phrase to get started',
    'No phrases available',
    'Error fetching phrase',
    'No phrase found',
  };

  bool get _hasSavedPhrase => !_placeholderPhrases.contains(_randomPhrase);

  @override
  void initState() {
    super.initState();
    homeProfileController.addListener(_fetchRandomPhrase);
    _fetchRandomPhrase();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    homeProfileController.removeListener(_fetchRandomPhrase);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchRandomPhrase() async {
    try {
      User? user;
      try {
        user = FirebaseAuth.instance.currentUser;
      } catch (_) {
        user = null;
      }
      if (user == null) {
        if (mounted) {
          _closeFlipIfOpen();
          setState(() {
            _randomPhrase = 'Add a phrase to get started';
            _randomMeaning = '';
            _item = null;
          });
        }
        return;
      }

      final collection =
          await HomeProfilePreferences(user.uid).loadWordCollection();
      final items = await _loadWordOfDayItems(collection);
      if (!mounted) return;
      if (items.isEmpty) {
        _closeFlipIfOpen();
        setState(() {
          _randomPhrase = 'No phrases available';
          _randomMeaning = '';
          _randomLanguage = collection;
          _item = null;
        });
        return;
      }

      final item = items[Random().nextInt(items.length)];
      final nextPhrase = item.surfaceForm.trim().isEmpty
          ? 'No phrase found'
          : item.surfaceForm;
      if (_flipOpen && nextPhrase != _randomPhrase) {
        _closeFlipIfOpen();
      }
      setState(() {
        _randomPhrase = nextPhrase;
        _randomMeaning = item.gloss?.trim() ?? '';
        _randomLanguage = item.languageCode;
        _item = item;
      });
    } catch (e) {
      if (mounted) {
        _closeFlipIfOpen();
        setState(() {
          _randomPhrase = 'Error fetching phrase';
          _randomMeaning = '';
          _item = null;
        });
      }
    }
  }

  Future<void> _openFlip() async {
    final item = _item;
    if (!_hasSavedPhrase || item == null || _flipOpen) return;
    _flipOpen = true;
    try {
      await showWordOfTheDayFlip(
        context,
        item: item,
        phrase: _randomPhrase,
      );
    } finally {
      _flipOpen = false;
    }
  }

  void _closeFlipIfOpen() {
    if (!_flipOpen || !mounted) return;
    Navigator.of(context, rootNavigator: true).maybePop();
  }

  Future<List<VocabularyItem>> _loadWordOfDayItems(String collection) async {
    final vocabulary = DefaultVocabularyEngine();
    if (collection != 'General') {
      return [
        for (final item in await readCollectionVocabulary(
            vocabulary.repository, collection))
          if (item.surfaceForm.trim().isNotEmpty) item,
      ];
    }

    final collections = await vocabulary.listCollections();
    final codes = {
      'General',
      ...collections.map((entry) => entry.languageCode ?? entry.name),
    };
    final seen = <String>{};
    final results = <VocabularyItem>[];
    var readable = false;
    for (final code in codes) {
      try {
        for (final item in await vocabulary.repository.listForLanguage(code)) {
          final key = '${item.legacyCollection ?? code}:${item.id}';
          if (item.surfaceForm.trim().isEmpty || !seen.add(key)) continue;
          results.add(item);
        }
        readable = true;
      } catch (_) {
        // Other readable collections still contribute words.
      }
    }
    if (!readable) throw StateError('Could not load vocabulary collections.');
    return results;
  }

  void _startAutoRefresh() {
    _timer = Timer.periodic(const Duration(minutes: 1, seconds: 30), (timer) {
      if (mounted) {
        _fetchRandomPhrase();
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final body = _randomPhrase == 'Loading...'
        ? const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _randomPhrase,
                key: const Key('word_of_the_day_phrase'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: widget.compact ? 26 : 18,
                  color: widget.compact ? scheme.onSurface : Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_randomMeaning.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  _randomMeaning,
                  key: const Key('word_of_the_day_meaning'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: widget.compact ? 16 : 14,
                    color: widget.compact
                        ? linguliaColorsOf(context).mutedText
                        : Colors.white70,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          );

    if (widget.compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          LinguliaTokens.spaceMd,
          LinguliaTokens.spaceMd,
          LinguliaTokens.spaceSm,
          LinguliaTokens.spaceMd,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Semantics(
                button: _hasSavedPhrase,
                label: 'Word of the Day card',
                child: GestureDetector(
                  key: const Key('word_of_the_day_card'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _hasSavedPhrase ? _openFlip : null,
                  child: body,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                key: const Key('word_of_the_day_speaker'),
                tooltip: 'Play phrase',
                onPressed: _hasSavedPhrase
                    ? () => playPhrase(
                          context,
                          _randomPhrase,
                          speechLocaleFor(
                            _randomLanguage,
                            text: _randomPhrase,
                          ),
                        )
                    : null,
                style: IconButton.styleFrom(
                  backgroundColor: scheme.primary.withValues(alpha: 0.12),
                ),
                icon: Icon(
                  Icons.volume_up_rounded,
                  color: scheme.primary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Container(
        width: 350,
        decoration: BoxDecoration(
          gradient: LinguliaTokens.brandGradient,
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusSm),
          boxShadow: LinguliaTokens.softShadow(
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: body is Text
            ? Text(
                _randomPhrase,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              )
            : body,
      ),
    );
  }
}

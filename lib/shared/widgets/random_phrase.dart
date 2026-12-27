import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'dart:async';

import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech.dart';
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
  Timer? _timer;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late CollectionReference _phrasesCollection;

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
    _fetchRandomPhrase();
    _startAutoRefresh();
  }

  @override
  void dispose() {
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
          setState(() {
            _randomPhrase = 'Add a phrase to get started';
            _randomMeaning = '';
          });
        }
        return;
      }

      _phrasesCollection =
          _firestore.collection('users').doc(user.uid).collection('phrases');

      QuerySnapshot snapshot = await _phrasesCollection.get();
      final activeDocs = snapshot.docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>?;
        return data == null || data['archived'] != true;
      }).toList();

      if (activeDocs.isNotEmpty) {
        Random random = Random();
        int randomIndex = random.nextInt(activeDocs.length);

        var randomDoc = activeDocs[randomIndex];
        if (mounted) {
          final data = randomDoc.data() as Map<String, dynamic>?;
          setState(() {
            _randomPhrase = data?['phrase'] ?? 'No phrase found';
            _randomMeaning = _savedMeaning(data?['translation']) ??
                _savedMeaning(data?['gloss']) ??
                '';
            _randomLanguage = (data?['language'] as String?) ?? 'General';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _randomPhrase = 'No phrases available';
            _randomMeaning = '';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _randomPhrase = 'Error fetching phrase';
          _randomMeaning = '';
        });
      }
    }
  }

  String? _savedMeaning(dynamic value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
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
              child: body,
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
                          speechLocaleFor(_randomLanguage),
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

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_translation.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';

String? signedInVocabularyUserId() {
  try {
    return FirebaseAuth.instance.currentUser?.uid;
  } catch (_) {
    return null;
  }
}

/// Returns the saved collection's name, or null if nothing was saved.
Future<String?> showSavePhraseDialog(
  BuildContext context, {
  required VocabularyEngine Function() vocabulary,
  required String phrase,
  String? sourceLanguage,
  VocabularySource source = VocabularySource.manual,
}) async {
  final uid = signedInVocabularyUserId();
  if (uid == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Please sign in to add phrases.')),
    );
    return null;
  }
  final engine = vocabulary();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SavePhraseDialog(
      vocabulary: engine,
      phrase: phrase,
      uid: uid,
      sourceLanguage: sourceLanguage,
      source: source,
    ),
  );
}

class _SavePhraseDialog extends StatefulWidget {
  const _SavePhraseDialog({
    required this.vocabulary,
    required this.phrase,
    required this.uid,
    required this.sourceLanguage,
    required this.source,
  });

  final VocabularyEngine vocabulary;
  final String phrase;
  final String uid;
  final String? sourceLanguage;
  final VocabularySource source;

  @override
  State<_SavePhraseDialog> createState() => _SavePhraseDialogState();
}

class _SavePhraseDialogState extends State<_SavePhraseDialog> {
  final _meaning = TextEditingController();
  late Future<List<VocabCollection>> _collections;
  String _selected = 'General';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _collections = widget.vocabulary.listCollections();
  }

  @override
  void dispose() {
    _meaning.dispose();
    super.dispose();
  }

  Future<void> _save(String code) async {
    if (_saving) return;
    if (signedInVocabularyUserId() != widget.uid) {
      setState(() => _error = 'Please sign in to add phrases.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    var meaning = _meaning.text.trim();
    try {
      if (meaning.isEmpty) {
        try {
          final target = await FirestoreUserSettingsRepository()
              .getMainLanguage(widget.uid);
          meaning = widget.sourceLanguage == target
              ? widget.phrase
              : await translatePhrase(
                  widget.phrase,
                  target,
                  sourceLanguage: widget.sourceLanguage,
                );
        } catch (_) {
          if (mounted) {
            setState(() => _error =
                'Could not translate this phrase. Try again or enter a meaning.');
          }
          return;
        }
      }

      if (!mounted) return;
      if (signedInVocabularyUserId() != widget.uid) {
        setState(() => _error = 'Please sign in to add phrases.');
        return;
      }
      await widget.vocabulary.addManual(
        surfaceForm: widget.phrase,
        languageCode: code,
        gloss: meaning,
        source: widget.source,
      );
      if (mounted) Navigator.of(context).pop(languageDisplayName(code));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save this phrase. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<VocabCollection>>(
      future: _collections,
      builder: (context, snapshot) {
        final choices = {
          for (final collection in snapshot.data ?? const <VocabCollection>[])
            collection.languageCode ?? collection.name,
        };
        final selected =
            choices.contains(_selected) ? _selected : choices.firstOrNull;
        return PopScope(
          canPop: !_saving,
          child: AlertDialog(
            scrollable: true,
            title: const Text('Save to collection'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.phrase, style: theme.textTheme.titleMedium),
                const SizedBox(height: 16),
                if (selected != null) ...[
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'Collection'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const Key('save_to_collection_dropdown'),
                        isExpanded: true,
                        isDense: true,
                        value: selected,
                        items: [
                          for (final code in choices)
                            DropdownMenuItem(
                              value: code,
                              child: Text(languageDisplayName(code)),
                            ),
                        ],
                        onChanged: _saving
                            ? null
                            : (value) => setState(() => _selected = value!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('save_phrase_meaning'),
                    controller: _meaning,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      labelText: 'Meaning (optional)',
                      helperText:
                          'Leave blank to translate into your main language.',
                      helperMaxLines: 2,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(selected),
                  ),
                ] else if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator()
                else
                  TextButton(
                    onPressed: () => setState(
                      () => _collections = widget.vocabulary.listCollections(),
                    ),
                    child: const Text('Could not load collections. Retry'),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const Key('save_phrase_confirm'),
                onPressed:
                    _saving || selected == null ? null : () => _save(selected),
                child: Text(_saving ? 'Saving…' : 'Save phrase'),
              ),
            ],
          ),
        );
      },
    );
  }
}

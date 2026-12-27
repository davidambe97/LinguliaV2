import 'package:flutter/material.dart';

import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

/// Saves directly when [collectionCode] is already chosen. Otherwise asks for
/// a collection and optional meaning. Returns the storage code on success.
Future<String?> savePhraseToCollection(
  BuildContext context, {
  required VocabularyEngine Function() vocabulary,
  required String phrase,
  String? collectionCode,
  List<String>? filterCodes,
  String? sourceLanguage,
  ({String text, String language})? previewMeaning,
  VocabularySource source = VocabularySource.manual,
}) async {
  final uid = signedInVocabularyUserId();
  if (uid == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Please sign in to add phrases.')),
    );
    return null;
  }
  final saver = PhraseSaver(uid: uid, vocabulary: vocabulary());
  if (collectionCode != null) {
    return saver.save(
      phrase: phrase,
      collectionCode: collectionCode,
      sourceLanguage: sourceLanguage,
      previewMeaning: previewMeaning,
      source: source,
    );
  }
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SavePhraseDialog(
      saver: saver,
      phrase: phrase,
      filterCodes: filterCodes,
      sourceLanguage: sourceLanguage,
      previewMeaning: previewMeaning,
      source: source,
    ),
  );
}

class _SavePhraseDialog extends StatefulWidget {
  const _SavePhraseDialog({
    required this.saver,
    required this.phrase,
    required this.filterCodes,
    required this.sourceLanguage,
    required this.previewMeaning,
    required this.source,
  });

  final PhraseSaver saver;
  final String phrase;
  final List<String>? filterCodes;
  final String? sourceLanguage;
  final ({String text, String language})? previewMeaning;
  final VocabularySource source;

  @override
  State<_SavePhraseDialog> createState() => _SavePhraseDialogState();
}

class _SavePhraseDialogState extends State<_SavePhraseDialog> {
  final _meaning = TextEditingController();
  late Future<List<String>> _collections;
  String _selected = 'General';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _collections =
        widget.saver.collectionChoices(filterCodes: widget.filterCodes);
  }

  @override
  void dispose() {
    _meaning.dispose();
    super.dispose();
  }

  Future<void> _save(String code) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final saved = await widget.saver.save(
        phrase: widget.phrase,
        collectionCode: code,
        typedMeaning: _meaning.text,
        sourceLanguage: widget.sourceLanguage,
        previewMeaning: widget.previewMeaning,
        source: widget.source,
      );
      if (mounted) Navigator.of(context).pop(saved);
    } on PhraseSaveException catch (error) {
      if (mounted) {
        setState(() => _error = error.translationFailed
            ? '${error.message} Try again or enter a meaning.'
            : error.message);
      }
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
    return FutureBuilder<List<String>>(
      future: _collections,
      builder: (context, snapshot) {
        final choices = snapshot.data ?? const [];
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
                      () => _collections = widget.saver.collectionChoices(
                        filterCodes: widget.filterCodes,
                      ),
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

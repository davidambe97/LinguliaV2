import 'package:flutter/material.dart';

import 'package:LingoMate/core/config/firestore_paths.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/dictionary_membership.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Asks for a new collection and moves [item] there. Returns the saved code.
Future<String?> showChangePhraseCategoryDialog(
  BuildContext context, {
  required VocabularyEngine vocabulary,
  required VocabularyItem item,
  List<String>? filterCodes,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ChangePhraseCategoryDialog(
      vocabulary: vocabulary,
      item: item,
      filterCodes: filterCodes,
    ),
  );
}

class _ChangePhraseCategoryDialog extends StatefulWidget {
  const _ChangePhraseCategoryDialog({
    required this.vocabulary,
    required this.item,
    required this.filterCodes,
  });

  final VocabularyEngine vocabulary;
  final VocabularyItem item;
  final List<String>? filterCodes;

  @override
  State<_ChangePhraseCategoryDialog> createState() =>
      _ChangePhraseCategoryDialogState();
}

class _ChangePhraseCategoryDialogState
    extends State<_ChangePhraseCategoryDialog> {
  late Future<List<String>> _collections;
  late String _selected;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selected = storedCollectionCode(widget.item);
    _collections = loadCollectionChoices(
      widget.vocabulary.repository,
      generalPhraseCodes: widget.filterCodes,
    );
  }

  Future<void> _save(String code) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final current = storedCollectionCode(widget.item);
      if (!languageCodesMatch(current, code)) {
        final destinationError =
            await LanguageCollectionStore.ensureSaveDestination(code);
        if (destinationError != null) {
          throw StateError(destinationError);
        }
        await widget.vocabulary.updateItem(
          widget.item.copyWith(
            languageCode: code,
            preservePhraseLanguage: true,
            legacyCollection: widget.item.legacyCollection ??
                FirestorePaths.legacyCollectionName(current),
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(code);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not change that category. Try again.');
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
            title: const Text('Change category'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.item.surfaceForm,
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 16),
                if (selected != null)
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'Category'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const Key('change_category_dropdown'),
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
                  )
                else if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator()
                else
                  TextButton(
                    onPressed: () => setState(() {
                      _collections = loadCollectionChoices(
                        widget.vocabulary.repository,
                        generalPhraseCodes: widget.filterCodes,
                      );
                    }),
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
                key: const Key('change_category_save'),
                onPressed:
                    _saving || selected == null ? null : () => _save(selected),
                child: Text(_saving ? 'Saving…' : 'Save'),
              ),
            ],
          ),
        );
      },
    );
  }
}

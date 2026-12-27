import 'package:flutter/material.dart';

import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/dictionary_bulk_translate.dart';
import 'package:LingoMate/features/home/dictionary_membership.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/collection_meaning.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';
import 'package:LingoMate/theme/app_theme.dart';

Future<void> showDictionaryTranslateDialog({
  required BuildContext context,
  required List<VocabularyItem> items,
  required List<String> collectionCodes,
  CollectionMeanings? meanings,
  Future<String> Function()? loadMainLanguage,
  Future<List<String>> Function()? loadCollections,
  FillMissingMeaning? fillMissing,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => DictionaryTranslateDialog(
      items: items,
      collectionCodes: collectionCodes,
      meanings: meanings,
      loadMainLanguage: loadMainLanguage,
      loadCollections: loadCollections,
      fillMissing: fillMissing,
    ),
  );
}

class DictionaryTranslateDialog extends StatefulWidget {
  const DictionaryTranslateDialog({
    super.key,
    required this.items,
    required this.collectionCodes,
    this.meanings,
    this.loadMainLanguage,
    this.loadCollections,
    this.fillMissing,
  });

  final List<VocabularyItem> items;
  final List<String> collectionCodes;
  final CollectionMeanings? meanings;
  final Future<String> Function()? loadMainLanguage;
  final Future<List<String>> Function()? loadCollections;
  final FillMissingMeaning? fillMissing;

  @override
  State<DictionaryTranslateDialog> createState() =>
      _DictionaryTranslateDialogState();
}

class _DictionaryTranslateDialogState extends State<DictionaryTranslateDialog> {
  String _scope = dictionaryTranslateAllScope;
  bool _chooseLanguage = false;
  String _otherLanguage = 'es';
  String? _mainLanguage;
  String? _loadError;
  bool _running = false;
  DictionaryTranslateProgress? _progress;
  DictionaryTranslateResult? _result;
  List<String>? _loadedCollections;

  List<String> get _collections =>
      _loadedCollections ??
      collectionChoiceCodes(
        collectionCodes: [
          ...widget.collectionCodes,
          ...widget.items.map(storedCollectionCode),
        ],
        generalPhraseCodes: widget.items.map((item) => item.languageCode),
        removedCodes: const {},
      );

  List<(String, String)> get _languageChoices => [
        for (final entry in kLanguageDisplayNames.entries)
          if (entry.key != 'GENERAL') (entry.key.toLowerCase(), entry.value),
      ];

  String get _targetLanguage {
    if (_chooseLanguage) return _otherLanguage;
    return (_mainLanguage ?? 'en').trim().toLowerCase();
  }

  @override
  void initState() {
    super.initState();
    _loadMainLanguage();
    _loadCollections();
  }

  Future<void> _loadCollections() async {
    try {
      final loader = widget.loadCollections ?? _defaultLoadCollections;
      final codes = await loader();
      if (!mounted) return;
      setState(() => _loadedCollections = codes);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadedCollections = _collections);
    }
  }

  Future<List<String>> _defaultLoadCollections() async {
    final stored = await LanguageCollectionStore.readCodes();
    final removed = await LanguageCollectionStore.readRemovedCodes();
    return collectionChoiceCodes(
      collectionCodes: [
        ...stored,
        ...widget.collectionCodes,
        ...widget.items.map(storedCollectionCode),
      ],
      generalPhraseCodes: widget.items.map((item) => item.languageCode),
      removedCodes: removed,
    );
  }

  Future<void> _loadMainLanguage() async {
    try {
      final loader = widget.loadMainLanguage ?? _defaultMainLanguage;
      final language = (await loader()).trim().toLowerCase();
      if (!mounted) return;
      setState(() {
        _mainLanguage = language.isEmpty ? 'en' : language;
        _loadError = null;
        if (_languageChoices.every((choice) => choice.$1 != _otherLanguage) ||
            _otherLanguage == _mainLanguage) {
          _otherLanguage = _languageChoices
              .map((choice) => choice.$1)
              .firstWhere(
                (code) => code != _mainLanguage,
                orElse: () => 'es',
              );
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mainLanguage = 'en';
        _loadError = 'Could not load your main language. Using English.';
      });
    }
  }

  Future<String> _defaultMainLanguage() async {
    final uid = signedInVocabularyUserId();
    if (uid == null) return 'en';
    return FirestoreUserSettingsRepository().getMainLanguage(uid);
  }

  Future<bool> _fillMissing(VocabularyItem item, String target) async {
    final custom = widget.fillMissing;
    if (custom != null) return custom(item, target);
    final uid = signedInVocabularyUserId();
    if (uid == null) {
      throw StateError('Please sign in to translate phrases.');
    }
    final meanings = widget.meanings ?? CollectionMeanings(uid);
    final outcome = await meanings.fillMissing(item, target);
    return outcome.wrote;
  }

  Future<void> _apply({List<VocabularyItem>? retryItems}) async {
    final selected = retryItems ??
        dictionaryItemsForTranslateScope(widget.items, _scope);
    setState(() {
      _running = true;
      _result = null;
      _progress = DictionaryTranslateProgress(
        done: 0,
        total: selected.length,
        phrase: '',
      );
    });
    final result = await runDictionaryBulkTranslate(
      items: selected,
      targetLanguage: _targetLanguage,
      fillMissing: _fillMissing,
      onProgress: (progress) {
        if (!mounted) return;
        setState(() => _progress = progress);
      },
    );
    if (!mounted) return;
    setState(() {
      _running = false;
      _progress = null;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final result = _result;
    final progress = _progress;
    final canApply = !_running && _mainLanguage != null;

    return AlertDialog(
      key: const Key('dictionary_translate_dialog'),
      scrollable: true,
      title: const Text('Translate dictionary'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fill only missing meanings. Saved and typed translations stay as they are.',
              style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.78)),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            Text(
              'Collections',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            RadioGroup<String>(
              groupValue: _scope,
              onChanged: _running
                  ? (_) {}
                  : (value) {
                      if (value != null) setState(() => _scope = value);
                    },
              child: Column(
                children: [
                  RadioListTile<String>(
                    key: const Key('dictionary_translate_scope_all'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('All collections'),
                    value: dictionaryTranslateAllScope,
                  ),
                  for (final code in _collections)
                    RadioListTile<String>(
                      key: Key('dictionary_translate_scope_$code'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isCollectionOnlyLanguage(code)
                            ? 'General'
                            : languageDisplayName(code),
                      ),
                      value: code,
                    ),
                ],
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceSm),
            SwitchListTile(
              key: const Key('dictionary_translate_language_toggle'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Choose another language'),
              subtitle: Text(
                _chooseLanguage
                    ? 'Translate into the language below.'
                    : 'Uses your main language${_mainLanguage == null ? '' : ' (${languageDisplayName(_mainLanguage!)})'}.',
              ),
              value: _chooseLanguage,
              onChanged: _running
                  ? null
                  : (value) => setState(() => _chooseLanguage = value),
            ),
            if (_chooseLanguage)
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Language'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: const Key('dictionary_translate_language_dropdown'),
                    isExpanded: true,
                    value: _languageChoices.any(
                      (choice) => choice.$1 == _otherLanguage,
                    )
                        ? _otherLanguage
                        : _languageChoices.first.$1,
                    items: [
                      for (final choice in _languageChoices)
                        DropdownMenuItem(
                          value: choice.$1,
                          child: Text(choice.$2),
                        ),
                    ],
                    onChanged: _running
                        ? null
                        : (value) => setState(() => _otherLanguage = value!),
                  ),
                ),
              ),
            if (_loadError != null) ...[
              const SizedBox(height: LinguliaTokens.spaceSm),
              Text(_loadError!, style: TextStyle(color: scheme.error)),
            ],
            if (_running && progress != null) ...[
              const SizedBox(height: LinguliaTokens.spaceMd),
              LinearProgressIndicator(
                key: const Key('dictionary_translate_progress'),
                value: progress.total == 0
                    ? 1
                    : progress.done / progress.total,
                color: scheme.primary,
              ),
              const SizedBox(height: LinguliaTokens.spaceSm),
              Text(
                progress.total == 0
                    ? 'No phrases in this selection.'
                    : 'Translating ${progress.done} of ${progress.total}'
                        '${progress.phrase.isEmpty ? '' : ' · ${progress.phrase}'}',
                key: const Key('dictionary_translate_progress_label'),
              ),
            ],
            if (result != null) ...[
              const SizedBox(height: LinguliaTokens.spaceMd),
              Text(
                'Translated ${result.translated} · Skipped ${result.skipped} · Failed ${result.failed}',
                key: const Key('dictionary_translate_results'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('dictionary_translate_close'),
          onPressed: _running ? null : () => Navigator.of(context).pop(),
          child: Text(result == null ? 'Cancel' : 'Close'),
        ),
        if (result != null && result.failed > 0)
          TextButton(
            key: const Key('dictionary_translate_retry'),
            onPressed: _running
                ? null
                : () => _apply(retryItems: result.failedItems),
            child: const Text('Retry failed'),
          ),
        FilledButton(
          key: const Key('dictionary_translate_apply'),
          onPressed: canApply ? () => _apply() : null,
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

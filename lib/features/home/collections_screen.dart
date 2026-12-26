import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/storage/language_collection_store.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Collections hub — lists real language collections from the vocabulary engine.
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  VocabularyEngine? _engine;
  VocabularyEngine get _vocabulary => _engine ??= DefaultVocabularyEngine();
  List<VocabCollection> _collections = const [];
  bool _loading = true;
  String? _error;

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
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_signedIn) {
        if (!mounted) return;
        setState(() {
          _collections = [];
          _loading = false;
        });
        return;
      }
      final list = await _vocabulary.listCollections();
      if (!mounted) return;
      setState(() {
        _collections = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load collections.';
        _loading = false;
      });
    }
  }

  Future<void> _openCreateCollection() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => const _CreateCollectionDialog(),
    );
    if (created == true && mounted) {
      await _load();
    }
  }

  Future<void> _deleteCollection(VocabCollection collection) async {
    final code = collection.languageCode ?? collection.name;
    final name = languageDisplayName(code);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete $name collection?'),
        content: const Text(
          'This only removes the collection. All its phrases stay in your dictionary.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete collection'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_signedIn) return;
    setState(() => _loading = true);
    String? error;
    try {
      error = await LanguageCollectionStore.removeLanguageCode(code);
    } catch (_) {
      error = 'Could not delete that collection.';
    }
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(error ?? '$name collection deleted. Phrases kept.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const LearnHomeButton(),
        title: const Text('Collections'),
        actions: [
          IconButton(
            key: const Key('collections_create_button'),
            tooltip: 'Create collection',
            onPressed: _loading ? null : _openCreateCollection,
            icon: const Icon(Icons.add),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: GradientShell(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
                children: [
                  Text(
                    _signedIn
                        ? 'Organize your saved phrases by language.'
                        : 'Please sign in to see or create collections.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.mutedText,
                        ),
                  ),
                  const SizedBox(height: LinguliaTokens.spaceMd),
                  FilledButton.icon(
                    key: const Key('collections_create_cta'),
                    onPressed: _openCreateCollection,
                    icon: const Icon(Icons.add),
                    label: const Text('Create collection'),
                  ),
                  const SizedBox(height: LinguliaTokens.spaceMd),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: LinguliaTokens.spaceMd,
                      ),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  for (final collection in _collections) ...[
                    LinguliaSurface(
                      onTap: () {
                        MainShellScope.of(context)
                            .openFeature(ShellFeature.dictionary);
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(
                                LinguliaTokens.radiusSm,
                              ),
                            ),
                            child: Icon(
                              collection.isDefault
                                  ? Icons.folder
                                  : Icons.language,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: LinguliaTokens.spaceMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  languageDisplayName(
                                    collection.languageCode ?? collection.name,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  collection.languageCode ?? collection.id,
                                  style: TextStyle(color: colors.mutedText),
                                ),
                              ],
                            ),
                          ),
                          if (!collection.isDefault)
                            IconButton(
                              tooltip:
                                  'Delete ${languageDisplayName(collection.languageCode ?? collection.name)} collection',
                              onPressed: () => _deleteCollection(collection),
                              icon: Icon(
                                Icons.delete_outline,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            )
                          else
                            Icon(Icons.chevron_right, color: colors.mutedText),
                        ],
                      ),
                    ),
                    const SizedBox(height: LinguliaTokens.spaceMd),
                  ],
                  if (_signedIn && _collections.isEmpty)
                    LinguliaSurface(
                      child: Text(
                        'No collections yet. Create a collection or add phrases from the Add tab.',
                        style: TextStyle(color: colors.mutedText),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _CreateCollectionDialog extends StatefulWidget {
  const _CreateCollectionDialog();

  @override
  State<_CreateCollectionDialog> createState() =>
      _CreateCollectionDialogState();
}

class _CreateCollectionDialogState extends State<_CreateCollectionDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;
  bool _saving = false;
  List<String> _existing = const ['General'];

  @override
  void initState() {
    super.initState();
    if (_isSignedIn) _loadExisting();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    final codes = await LanguageCollectionStore.readCodes();
    if (!mounted) return;
    setState(() => _existing = codes);
  }

  bool get _isSignedIn {
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_isSignedIn) {
      setState(() {
        _error = 'Please sign in to create a collection.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    String? error;
    try {
      error = await LanguageCollectionStore.addLanguageCode(_controller.text);
    } catch (_) {
      error = 'Could not create that collection.';
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    final suggestions = kLanguageDisplayNames.entries
        .where((entry) => entry.key != 'GENERAL')
        .where((entry) => !_existing.contains(entry.key))
        .toList();

    return AlertDialog(
      title: const Text('Create collection'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('collections_create_code_field'),
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              maxLength: 2,
              decoration: const InputDecoration(
                labelText: '2-letter code, e.g. ES',
                hintText: 'ES',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Text(
              'Common languages',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in suggestions)
                  ActionChip(
                    label: Text('${entry.key} (${entry.value})'),
                    onPressed: () {
                      _controller.text = entry.key;
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('collections_create_confirm'),
          onPressed: _saving ? null : _save,
          child: const Text('Create'),
        ),
      ],
    );
  }
}

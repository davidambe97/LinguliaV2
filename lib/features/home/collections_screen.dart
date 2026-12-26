import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/shared/models/collection.dart';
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
  final VocabularyEngine _vocabulary = DefaultVocabularyEngine();
  List<VocabCollection> _collections = const [];
  bool _loading = true;
  String? _error;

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
      if (FirebaseAuth.instance.currentUser == null) {
        if (!mounted) return;
        setState(() {
          _collections = [VocabCollection.general()];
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
                    'Language lists synced with Dictionary',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.mutedText,
                        ),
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
                                  collection.name,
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
                          Icon(Icons.chevron_right, color: colors.mutedText),
                        ],
                      ),
                    ),
                    const SizedBox(height: LinguliaTokens.spaceMd),
                  ],
                  if (_collections.isEmpty)
                    LinguliaSurface(
                      child: Text(
                        'No collections yet. Add phrases from the Add tab.',
                        style: TextStyle(color: colors.mutedText),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

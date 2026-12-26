import 'package:flutter/material.dart';

import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/save_phrase_dialog.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';

class MainLanguageTile extends StatefulWidget {
  const MainLanguageTile({super.key});

  @override
  State<MainLanguageTile> createState() => _MainLanguageTileState();
}

class _MainLanguageTileState extends State<MainLanguageTile> {
  String? _language;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final uid = signedInVocabularyUserId();
    if (uid != null) _load(uid);
  }

  Future<void> _load(String uid) async {
    try {
      final code = await FirestoreUserSettingsRepository().getMainLanguage(uid);
      if (mounted && !_busy && signedInVocabularyUserId() == uid) {
        setState(() => _language = code);
      }
    } catch (_) {
      // The chooser remains available if reading the current value failed.
    }
  }

  Future<void> _edit() async {
    final uid = signedInVocabularyUserId();
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please sign in to set your main language.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Main language'),
          children: [
            for (final entry in kLanguageDisplayNames.entries
                .where((entry) => entry.key != 'GENERAL'))
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.pop(context, entry.key.toLowerCase()),
                child: Row(
                  children: [
                    Expanded(child: Text(entry.value)),
                    if (languageCodesMatch(_language ?? '', entry.key))
                      const Icon(Icons.check),
                  ],
                ),
              ),
          ],
        ),
      );
      if (selected == null || !mounted || signedInVocabularyUserId() != uid) {
        return;
      }
      await FirestoreUserSettingsRepository().setMainLanguage(uid, selected);
      if (mounted) setState(() => _language = selected);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your main language.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
        title: const Text('Main language'),
        subtitle: Text(
          _language == null
              ? 'Used for automatic meanings'
              : '${languageDisplayName(_language!)} · Used for automatic meanings',
        ),
        leading: const Icon(Icons.translate),
        trailing: const Icon(Icons.chevron_right),
        onTap: _busy ? null : _edit,
      );
}

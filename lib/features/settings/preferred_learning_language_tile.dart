import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/home/language_code_picker.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/shared/storage/practice_language_preferences.dart';

class PreferredLearningLanguageTile extends StatefulWidget {
  const PreferredLearningLanguageTile({super.key});

  @override
  State<PreferredLearningLanguageTile> createState() =>
      _PreferredLearningLanguageTileState();
}

class _PreferredLearningLanguageTileState
    extends State<PreferredLearningLanguageTile> {
  String? _selected;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final uid = signedInVocabularyUserId();
    if (uid != null) _load(uid);
  }

  Future<void> _load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _busy || signedInVocabularyUserId() != uid) return;
    setState(
        () => _selected = PracticeLanguagePreferences(uid).preferred(prefs));
  }

  Future<void> _edit() async {
    final uid = signedInVocabularyUserId();
    if (uid == null) return;
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || signedInVocabularyUserId() != uid) return;
      final store = PracticeLanguagePreferences(uid);
      final choice = await showLanguageCodePicker(
        context,
        title: 'Preferred learning language',
        current: store.preferred(prefs),
        automaticLabel: 'Automatic (from Dictionary)',
      );
      if (!mounted || signedInVocabularyUserId() != uid || choice == null) {
        return;
      }
      final code = practiceLanguageCode(choice);
      await store.savePreferred(prefs, code);
      if (mounted) setState(() => _selected = code);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not save your learning language.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
        title: const Text('Preferred learning language',
            textAlign: TextAlign.center),
        subtitle: Text(
          _selected == null
              ? 'Automatic (from Dictionary)'
              : languageDisplayName(_selected!),
          textAlign: TextAlign.center,
        ),
        leading: const Icon(Icons.language_rounded),
        trailing: const Icon(Icons.chevron_right),
        onTap: _busy ? null : _edit,
      );
}

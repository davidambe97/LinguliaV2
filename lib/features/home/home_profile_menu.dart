import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/features/home/collection_choices.dart';
import 'package:LingoMate/features/home/home_profile_controller.dart';
import 'package:LingoMate/features/home/home_profile_preferences.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/features/settings/main_language_tile.dart';
import 'package:LingoMate/features/settings/pronunciation_settings.dart';

Future<void> showHomeProfileMenu(
  BuildContext context, {
  required VoidCallback onChanged,
}) async {
  final uid = signedInVocabularyUserId();
  if (uid == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Please sign in to edit your profile.')),
    );
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('home_profile_change_picture'),
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Change profile picture'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _changePicture(context, uid);
                onChanged();
              },
            ),
            ListTile(
              key: const Key('home_profile_pronunciation'),
              leading: const Icon(Icons.record_voice_over_outlined),
              title: const Text('Edit pronunciation'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await showPronunciationSettings(context);
              },
            ),
            ListTile(
              key: const Key('home_profile_main_language'),
              leading: const Icon(Icons.language),
              title: const Text('Change main language'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await showMainLanguagePicker(context);
                onChanged();
              },
            ),
            ListTile(
              key: const Key('home_profile_word_collection'),
              leading: const Icon(Icons.auto_stories_outlined),
              title: const Text('Change Word of the Day collection'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _changeWordCollection(context, uid);
                onChanged();
              },
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _changePicture(BuildContext context, String uid) async {
  try {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 256,
      maxHeight: 256,
      imageQuality: 80,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) throw StateError('Empty picture.');
    await HomeProfilePreferences(uid).savePicture(Uint8List.fromList(bytes));
    homeProfileController.notifyChanged();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture updated.')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update the profile picture.')),
      );
    }
  }
}

Future<void> _changeWordCollection(BuildContext context, String uid) async {
  try {
    final prefs = HomeProfilePreferences(uid);
    final current = await prefs.loadWordCollection();
    final choices = await loadCollectionChoices(
      DefaultVocabularyEngine().repository,
    );
    if (!context.mounted || signedInVocabularyUserId() != uid) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Word of the Day collection'),
        children: [
          for (final code in choices)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, code),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      code == 'General'
                          ? 'General · all collections'
                          : languageDisplayName(code),
                    ),
                  ),
                  if (code == current) const Icon(Icons.check),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected == null || signedInVocabularyUserId() != uid) return;
    await prefs.saveWordCollection(selected);
    homeProfileController.notifyChanged();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            selected == 'General'
                ? 'Word of the Day now uses all collections.'
                : 'Word of the Day now uses ${languageDisplayName(selected)}.',
          ),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not update the Word of the Day collection.')),
      );
    }
  }
}

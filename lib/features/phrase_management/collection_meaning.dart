import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/core/config/firestore_paths.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_saver.dart';
import 'package:LingoMate/features/phrase_management/phrase_translation.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';

/// Shares a lookup between cards while a missing meaning is being filled.
class CollectionMeanings {
  CollectionMeanings(this.uid, {TranslateMeaning translate = translatePhrase})
      : _translate = translate;

  final String uid;
  final TranslateMeaning _translate;
  final _pending = <(String, String, String, String), Future<String>>{};

  Future<String> resolve(VocabularyItem item, String target) async {
    final saved = item.meaningIn(target);
    if (saved != null) return saved;
    return (await fillMissing(item, target)).meaning;
  }

  /// Writes a meaning only when the saved phrase still has none for [target].
  /// Existing translations and unlabelled manual glosses are left unchanged.
  Future<({String meaning, bool wrote})> fillMissing(
    VocabularyItem item,
    String target,
  ) async {
    final collection = item.legacyCollection ??
        FirestorePaths.legacyCollectionName(item.languageCode);
    final key = (collection, item.id, item.surfaceForm, target);
    final pending = _pending[key];
    if (pending != null) {
      final meaning = await pending;
      return (meaning: meaning, wrote: false);
    }
    final future = _fill(item, collection, target);
    final meaningFuture = future.then((result) => result.meaning);
    _pending[key] = meaningFuture;
    try {
      return await future;
    } finally {
      meaningFuture.ignore();
      _pending.remove(key);
    }
  }

  Future<({String meaning, bool wrote})> _fill(
    VocabularyItem item,
    String collection,
    String target,
  ) async {
    if (signedInVocabularyUserId() != uid || item.surfaceForm.isEmpty) {
      throw StateError('Phrase is not available.');
    }
    final firestore = FirebaseFirestore.instance;
    final ref = firestore
        .collection('users')
        .doc(uid)
        .collection(collection)
        .doc(item.id);

    VocabularyItem read(DocumentSnapshot<Map<String, dynamic>> snapshot) {
      final data = snapshot.data();
      if (signedInVocabularyUserId() != uid ||
          data == null ||
          data['archived'] == true ||
          (data['phrase'] as String?)?.trim() != item.surfaceForm) {
        throw StateError('Phrase changed.');
      }
      return VocabularyItem.fromLegacyPhrase(item.id, data);
    }

    // A card may have mounted from an older snapshot, or another view may have
    // already filled the same meaning. Check the original document first.
    final saved = read(await ref.get()).meaningIn(target);
    if (saved != null) return (meaning: saved, wrote: false);
    final source = item.languageCode.trim().toLowerCase();
    final translated = source == target
        ? item.surfaceForm
        : await _translate(
            item.surfaceForm,
            target,
            sourceLanguage: isCollectionOnlyLanguage(source) ? null : source,
          );
    return firestore.runTransaction((transaction) async {
      final current = read(await transaction.get(ref));
      final existing = current.meaningIn(target);
      if (existing != null) return (meaning: existing, wrote: false);
      transaction.update(ref, {
        // Keep a primary gloss for readers of the legacy phrase format.
        if (current.gloss == null) ...{
          'translation': translated,
          'glossLanguage': target,
        },
        'translatedMeanings.$target': translated,
      });
      return (meaning: translated, wrote: true);
    });
  }
}

/// One Settings stream per screen, with explicit state when it cannot load.
class CollectionMeaningScope extends StatefulWidget {
  const CollectionMeaningScope({super.key, required this.child});

  final Widget child;

  @override
  State<CollectionMeaningScope> createState() => _CollectionMeaningScopeState();
}

class _CollectionMeaningScopeState extends State<CollectionMeaningScope> {
  String? _uid;
  Stream<String>? _language;
  CollectionMeanings? _resolver;

  @override
  Widget build(BuildContext context) {
    final uid = signedInVocabularyUserId();
    if (_uid != uid) {
      _uid = uid;
      _language = uid == null
          ? null
          : FirestoreUserSettingsRepository().watchMainLanguage(uid);
      _resolver = uid == null ? null : CollectionMeanings(uid);
    }
    return StreamBuilder<String>(
      key: ValueKey(uid),
      stream: _language,
      builder: (context, snapshot) => _MeaningSettings(
        resolver: _resolver,
        target: snapshot.data,
        loading: snapshot.connectionState == ConnectionState.waiting,
        child: widget.child,
      ),
    );
  }
}

class _MeaningSettings extends InheritedWidget {
  const _MeaningSettings({
    required this.resolver,
    required this.target,
    required this.loading,
    required super.child,
  });

  final CollectionMeanings? resolver;
  final String? target;
  final bool loading;

  @override
  bool updateShouldNotify(_MeaningSettings oldWidget) =>
      oldWidget.resolver != resolver ||
      oldWidget.target != target ||
      oldWidget.loading != loading;
}

class CollectionMeaningText extends StatefulWidget {
  const CollectionMeaningText(this.item, {super.key, this.style});

  final VocabularyItem item;
  final TextStyle? style;

  @override
  State<CollectionMeaningText> createState() => _CollectionMeaningTextState();
}

class _CollectionMeaningTextState extends State<CollectionMeaningText> {
  (CollectionMeanings, String, String?, String, String, String)? _request;
  Future<String>? _meaning;

  @override
  Widget build(BuildContext context) {
    final settings =
        context.dependOnInheritedWidgetOfExactType<_MeaningSettings>();
    final item = widget.item;
    final target = settings?.target;
    final saved = target == null ? item.gloss : item.meaningIn(target);
    if (saved != null) return Text(saved, style: widget.style);
    final resolver = settings?.resolver;
    if (target == null || resolver == null || item.surfaceForm.isEmpty) {
      return Text(
        settings?.loading == true ? 'Loading meaning…' : 'No meaning saved',
        style: widget.style,
      );
    }
    final request = (
      resolver,
      item.id,
      item.legacyCollection,
      item.surfaceForm,
      item.languageCode,
      target,
    );
    if (_request != request) {
      _request = request;
      _meaning = resolver.resolve(item, target);
    }
    return FutureBuilder<String>(
      key: ValueKey(request),
      future: _meaning,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Text('Translating…', style: widget.style);
        }
        if (snapshot.hasError) {
          return TextButton(
            onPressed: () => setState(() => _request = null),
            child: const Text('Meaning unavailable · Retry'),
          );
        }
        return Text(snapshot.requireData, style: widget.style);
      },
    );
  }
}

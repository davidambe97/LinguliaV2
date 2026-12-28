import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:LingoMate/shared/language/phrase_language_detect.dart';
import 'package:LingoMate/shared/storage/practice_language_preferences.dart';

/// Unified vocabulary entry (Phase 2/4 model).
///
/// Maps from legacy phrase docs:
/// - `phrase` → [surfaceForm]
/// - `translation` → [gloss]
/// - real `language` / `languageCode` / `{CODE}phrases` → [languageCode]
/// - `timestamp` → [createdAt]
///
/// Display language prefers a confident reading of the phrase text. A stored
/// code such as `en` is used only when that reading is uncertain.
class VocabularyItem {
  const VocabularyItem({
    required this.id,
    required this.surfaceForm,
    this.lemma,
    this.gloss,
    this.glossLanguage,
    this.translatedMeanings = const {},
    this.languageCode = 'General',
    this.recordedLanguageCode,
    this.assignedLanguageCode,
    this.collectionIds = const [],
    this.source = VocabularySource.manual,
    this.createdAt,
    this.updatedAt,
    this.legacyCollection,
  });

  final String id;

  /// Display / phrase text (legacy `phrase`).
  final String surfaceForm;

  /// Normalized lemma when available.
  final String? lemma;

  /// Translation / sense gloss (legacy `translation`).
  final String? gloss;

  /// Unlabelled meanings are user-entered or legacy and remain authoritative.
  final String? glossLanguage;
  final Map<String, String> translatedMeanings;

  String? meaningIn(String language) {
    final target = language.toLowerCase();
    return glossLanguage == null || glossLanguage == target
        ? gloss ?? translatedMeanings[target]
        : translatedMeanings[target];
  }

  /// Language id; `General` for the legacy default list.
  final String languageCode;

  /// Reliable stored language for practice, not an inferred display label.
  /// General means there is no trustworthy stored phrase language.
  final String? recordedLanguageCode;

  /// New writes distinguish the phrase's language from its collection.
  final String? assignedLanguageCode;

  /// Membership in proposed `collections` docs.
  final List<String> collectionIds;

  final VocabularySource source;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Original Firestore subcollection name when read via legacy adapter
  /// (`phrases` or e.g. `ESphrases`).
  final String? legacyCollection;

  factory VocabularyItem.fromLegacyPhrase(
    String id,
    Map<String, dynamic> data, {
    String languageCode = 'General',
    String? legacyCollection,
  }) {
    final storedSource = data['source'] as String?;
    final surfaceForm = (data['phrase'] as String?)?.trim() ?? '';
    final assigned =
        practiceLanguageCode(data['phraseLanguageCode'] as String?);
    final declared = practiceLanguageCode(data['language'] as String?);
    final legacyCode = practiceLanguageCode(data['languageCode'] as String?);
    final collectionCode = practiceLanguageCode(languageCode);
    final stored = (declared != collectionCode ? declared : null) ??
        legacyCode ??
        declared ??
        collectionCode;
    final detected = detectPhraseLanguage(surfaceForm);
    // Older `language` values can name the collection, not the phrase. Some
    // General records also carry an old `languageCode: en` that conflicts with
    // their text. Detection can flag these weak tags, but it never supplies a
    // missing practice language or vetoes an independent stored language.
    final legacyEnglish =
        collectionCode == null && declared == null && legacyCode == 'EN';
    final collectionOnly = collectionCode != null &&
        stored == collectionCode &&
        (legacyCode == null || legacyCode == collectionCode);
    final conflictingWeakTag = (legacyEnglish || collectionOnly) &&
        detected != null &&
        detected != stored?.split('-').first;
    return VocabularyItem(
      id: id,
      surfaceForm: surfaceForm,
      lemma: data['lemma'] as String?,
      gloss: _savedMeaning(data['translation']) ?? _savedMeaning(data['gloss']),
      glossLanguage: _savedMeaning(data['glossLanguage'])?.toLowerCase(),
      translatedMeanings: _readMeanings(data['translatedMeanings']),
      assignedLanguageCode: assigned,
      recordedLanguageCode:
          assigned ?? (conflictingWeakTag ? null : stored) ?? 'General',
      languageCode: assigned ??
          resolveLegacyLanguage(
            storedLanguage: data['language'] as String?,
            storedLanguageCode: data['languageCode'] as String?,
            collectionLanguage: languageCode,
            phrase: surfaceForm,
          ),
      collectionIds: (data['collectionIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      source: storedSource != null
          ? VocabularySourceX.fromStorage(storedSource)
          : VocabularySource.legacyPhrase,
      createdAt: _readDate(data['timestamp'] ?? data['createdAt']),
      updatedAt: _readDate(data['updatedAt']),
      legacyCollection: legacyCollection,
    );
  }

  factory VocabularyItem.fromFirestore(String id, Map<String, dynamic> data) {
    final sourceName = data['source'] as String?;
    return VocabularyItem(
      id: id,
      surfaceForm:
          (data['surfaceForm'] as String?) ?? (data['phrase'] as String?) ?? '',
      lemma: data['lemma'] as String?,
      gloss: (data['gloss'] as String?) ?? (data['translation'] as String?),
      glossLanguage: _savedMeaning(data['glossLanguage'])?.toLowerCase(),
      translatedMeanings: _readMeanings(data['translatedMeanings']),
      assignedLanguageCode: data['phraseLanguageCode'] as String?,
      recordedLanguageCode:
          practiceLanguageCode(data['phraseLanguageCode'] as String?),
      languageCode: (data['languageCode'] as String?) ??
          (data['language'] as String?) ??
          'General',
      collectionIds: (data['collectionIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      source: VocabularySourceX.fromStorage(sourceName),
      createdAt: _readDate(data['createdAt'] ?? data['timestamp']),
      updatedAt: _readDate(data['updatedAt']),
      legacyCollection: data['legacyCollection'] as String?,
    );
  }

  /// Proposed `users/{uid}/vocabulary/{id}` shape.
  Map<String, dynamic> toProposedFirestore({
    bool clearGloss = false,
    bool clearLemma = false,
  }) {
    return {
      'surfaceForm': surfaceForm,
      if (lemma != null)
        'lemma': lemma
      else if (clearLemma)
        'lemma': FieldValue.delete(),
      if (gloss != null)
        'gloss': gloss
      else if (clearGloss)
        'gloss': FieldValue.delete(),
      if (glossLanguage != null)
        'glossLanguage': glossLanguage
      else if (clearGloss)
        'glossLanguage': FieldValue.delete(),
      if (translatedMeanings.isNotEmpty)
        'translatedMeanings': translatedMeanings,
      'languageCode': languageCode,
      if (assignedLanguageCode != null)
        'phraseLanguageCode': assignedLanguageCode,
      'collectionIds': collectionIds,
      'source': source.storageKey,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (legacyCollection != null) 'legacyCollection': legacyCollection,
    };
  }

  /// Legacy phrase write shape for dual-write period.
  ///
  /// [forUpdate] omits `timestamp` so creation time is preserved; only
  /// `updatedAt` is refreshed. Cleared gloss/lemma delete stored keys.
  Map<String, dynamic> toLegacyPhraseFirestore({
    bool includeArchivedFlag = false,
    bool forUpdate = false,
    bool clearGloss = false,
    bool clearLemma = false,
  }) {
    return {
      'phrase': surfaceForm,
      'language': languageCode,
      if (assignedLanguageCode != null)
        'phraseLanguageCode': assignedLanguageCode,
      if (gloss != null)
        'translation': gloss
      else if (clearGloss)
        'translation': FieldValue.delete(),
      if (glossLanguage != null)
        'glossLanguage': glossLanguage
      else if (forUpdate)
        'glossLanguage': FieldValue.delete(),
      if (translatedMeanings.isNotEmpty)
        'translatedMeanings': translatedMeanings,
      if (lemma != null)
        'lemma': lemma
      else if (clearLemma)
        'lemma': FieldValue.delete(),
      'source': source.storageKey,
      'collectionIds': collectionIds,
      if (!forUpdate) 'timestamp': FieldValue.serverTimestamp(),
      if (includeArchivedFlag) 'archived': false,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// [preservePhraseLanguage] lets a legacy collection move use [languageCode]
  /// as the destination without assigning that language to the phrase.
  VocabularyItem copyWith({
    String? id,
    String? surfaceForm,
    String? lemma,
    String? gloss,
    String? glossLanguage,
    String? languageCode,
    List<String>? collectionIds,
    VocabularySource? source,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? legacyCollection,
    bool clearGloss = false,
    bool clearLemma = false,
    bool preservePhraseLanguage = false,
  }) {
    return VocabularyItem(
      id: id ?? this.id,
      surfaceForm: surfaceForm ?? this.surfaceForm,
      lemma: clearLemma ? null : (lemma ?? this.lemma),
      gloss: clearGloss ? null : (gloss ?? this.gloss),
      glossLanguage: clearGloss ? null : (glossLanguage ?? this.glossLanguage),
      translatedMeanings: translatedMeanings,
      languageCode: languageCode ?? this.languageCode,
      recordedLanguageCode: preservePhraseLanguage
          ? recordedLanguageCode
          : languageCode ?? recordedLanguageCode,
      assignedLanguageCode: preservePhraseLanguage
          ? assignedLanguageCode ?? practiceLanguageCode(recordedLanguageCode)
          : languageCode ?? assignedLanguageCode,
      collectionIds: collectionIds ?? this.collectionIds,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      legacyCollection: legacyCollection ?? this.legacyCollection,
    );
  }

  /// Picks the phrase language for display and filters.
  ///
  /// A confident reading of [phrase] wins, including when a General-list record
  /// stored `languageCode: en` for Spanish text. The stored-code mapper is only
  /// a fallback when detection is uncertain and a real language code exists.
  static String resolveLegacyLanguage({
    String? storedLanguage,
    String? storedLanguageCode,
    String collectionLanguage = 'General',
    String? phrase,
  }) {
    final detected = detectPhraseLanguage(phrase ?? '');
    if (detected != null) return detected;

    for (final candidate in [
      storedLanguage,
      storedLanguageCode,
      collectionLanguage,
    ]) {
      final value = candidate?.trim() ?? '';
      if (value.isEmpty) continue;
      if (value.toLowerCase() == 'general') continue;
      return value;
    }
    final fallback =
        (storedLanguage ?? storedLanguageCode ?? collectionLanguage).trim();
    return fallback.isEmpty ? 'General' : fallback;
  }

  static String? _savedMeaning(dynamic value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static Map<String, String> _readMeanings(dynamic data) => data is Map
      ? {
          for (final entry in data.entries)
            if (entry.key is String && _savedMeaning(entry.value) != null)
              (entry.key as String).toLowerCase(): _savedMeaning(entry.value)!,
        }
      : const {};

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}

enum VocabularySource {
  manual,
  importCsv,
  translate,
  aiPractice,
  legacyPhrase,
}

extension VocabularySourceX on VocabularySource {
  String get storageKey {
    switch (this) {
      case VocabularySource.manual:
        return 'manual';
      case VocabularySource.importCsv:
        return 'import_csv';
      case VocabularySource.translate:
        return 'translate';
      case VocabularySource.aiPractice:
        return 'ai_practice';
      case VocabularySource.legacyPhrase:
        return 'legacy_phrase';
    }
  }

  static VocabularySource fromStorage(String? value) {
    switch (value) {
      case 'import_csv':
        return VocabularySource.importCsv;
      case 'translate':
        return VocabularySource.translate;
      case 'ai_practice':
        return VocabularySource.aiPractice;
      case 'legacy_phrase':
        return VocabularySource.legacyPhrase;
      default:
        return VocabularySource.manual;
    }
  }
}

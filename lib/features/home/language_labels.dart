import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Display names and speech locales for saved language codes.
///
/// These labels only pretty-print codes from the catalogue or vocabulary.
const Map<String, String> kLanguageDisplayNames = {
  'GENERAL': 'General',
  'ES': 'Spanish',
  'EN': 'English',
  'FR': 'French',
  'DE': 'German',
  'IT': 'Italian',
  'PT': 'Portuguese',
  'RU': 'Russian',
  'JA': 'Japanese',
  'KO': 'Korean',
  'ZH': 'Chinese',
  'AR': 'Arabic',
  'HI': 'Hindi',
  'NL': 'Dutch',
  'SV': 'Swedish',
  'NO': 'Norwegian',
  'DA': 'Danish',
};

const Map<String, String> kSpeechLocales = {
  'GENERAL': 'en-US',
  'ES': 'es-ES',
  'EN': 'en-US',
  'FR': 'fr-FR',
  'DE': 'de-DE',
  'IT': 'it-IT',
  'PT': 'pt-PT',
  'RU': 'ru-RU',
  'JA': 'ja-JP',
  'KO': 'ko-KR',
  'ZH': 'zh-CN',
  'AR': 'ar-SA',
  'HI': 'hi-IN',
  'NL': 'nl-NL',
  'SV': 'sv-SE',
  'NO': 'nb-NO',
  'DA': 'da-DK',
};

String languageDisplayName(String code) {
  final trimmed = code.trim();
  if (trimmed.isEmpty) return 'General';
  return kLanguageDisplayNames[trimmed.toUpperCase()] ?? trimmed;
}

String speechLocaleFor(String code) {
  final trimmed = code.trim();
  if (trimmed.isEmpty) return 'en-US';
  return kSpeechLocales[trimmed.toUpperCase()] ?? trimmed.toLowerCase();
}

bool languageCodesMatch(String a, String b) {
  return a.trim().toUpperCase() == b.trim().toUpperCase();
}

bool isCollectionOnlyLanguage(String code) {
  final trimmed = code.trim();
  return trimmed.isEmpty || languageCodesMatch(trimmed, 'General');
}

/// Unique language codes, excluding buckets such as General, sorted by name.
List<String> languageFilterCodesFromPhrases(
  Iterable<String> languageCodes,
) {
  final seen = <String>{};
  final codes = <String>[];
  for (final raw in languageCodes) {
    final code = raw.trim();
    if (isCollectionOnlyLanguage(code)) continue;
    if (seen.add(code.toUpperCase())) {
      codes.add(code);
    }
  }
  codes.sort(
    (a, b) => languageDisplayName(a).toLowerCase().compareTo(
          languageDisplayName(b).toLowerCase(),
        ),
  );
  return codes;
}

/// Keep detected phrase languages and add empty, active collections. Removed
/// collections still contribute words to All, but no longer appear as choices.
List<String> dictionaryFilterCodes({
  required Iterable<String> collectionCodes,
  required Iterable<String> phraseCodes,
  required Set<String> removedCodes,
}) =>
    languageFilterCodesFromPhrases([
      ...collectionCodes,
      ...phraseCodes,
    ]
        .map(LanguageCollectionStore.normalizeCode)
        .whereType<String>()
        .where((code) => !removedCodes.contains(code)));

bool matchesDictionaryFilter({
  required String filter,
  required String language,
  required String collection,
}) =>
    languageCodesMatch(filter, language) ||
    languageCodesMatch(filter, collection);

/// Display names and speech locales for saved language codes.
///
/// Filters on Home use the user's real collections; these labels only
/// pretty-print codes that already exist in vocabulary data.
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

/// Unique language codes taken from saved phrases, excluding collection-only
/// buckets such as General. Order follows first appearance, then display name.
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

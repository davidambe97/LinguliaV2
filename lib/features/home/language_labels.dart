import 'package:LingoMate/features/home/iso_language_names.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech_voice.dart';
import 'package:LingoMate/shared/language/phrase_language_detect.dart';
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
  final normalized = trimmed.toUpperCase().replaceAll('_', '-');
  final exact =
      kLanguageDisplayNames[normalized] ?? isoLanguageNames[normalized];
  if (exact != null) return exact;
  final separator = normalized.indexOf('-');
  if (separator > 0) {
    final base = normalized.substring(0, separator);
    final name = kLanguageDisplayNames[base] ?? isoLanguageNames[base];
    if (name != null) return '$name (${normalized.substring(separator + 1)})';
  }
  return trimmed;
}

/// Fallback when a saved card has no language and the text is uncertain.
const String kFallbackSpeechLocale = 'en-US';

/// Use the phrase's saved language (already inferred by the legacy adapter
/// when possible). A General entry has no language unless its text tells us.
/// Uncertain cards such as Sol still get a speakable fallback locale.
String speechLocaleFor(String code, {String? text}) {
  final saved = code.trim().toUpperCase();
  final locale = kSpeechLocales[saved] ?? normalizeSpeechLocale(saved);
  if (locale.isNotEmpty) return locale;

  // Some older/preview sessions store the language's display name.
  for (final names in [kLanguageDisplayNames, isoLanguageNames]) {
    for (final entry in names.entries) {
      if (entry.key != 'GENERAL' && entry.value.toUpperCase() == saved) {
        return kSpeechLocales[entry.key] ?? normalizeSpeechLocale(entry.key);
      }
    }
  }
  final detected = text == null ? null : detectPhraseLanguage(text);
  if (detected == null) return kFallbackSpeechLocale;
  return speechLocaleFor(detected);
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

/// Combine languages inferred from General with active collections. Removed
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

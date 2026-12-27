/// Confident language detection for saved phrase text.
///
/// Returns a language code such as `ES` or `EN` only when the text has a clear
/// signal. Uncertain or mixed phrases return null so callers can keep an
/// honest fallback instead of guessing.
String? detectPhraseLanguage(String phrase) {
  final raw = phrase.trim();
  if (raw.isEmpty) return null;

  if (_spanishMarks.hasMatch(raw)) return 'ES';

  final tokens = _tokens(raw);
  if (tokens.isEmpty) return null;

  final scores = <String, int>{};
  for (final token in tokens) {
    for (final entry in _distinctive.entries) {
      if (entry.value.contains(token)) {
        scores[entry.key] = (scores[entry.key] ?? 0) + 2;
      }
    }
    for (final entry in _supporting.entries) {
      if (entry.value.contains(token)) {
        scores[entry.key] = (scores[entry.key] ?? 0) + 1;
      }
    }
  }

  if (scores.isEmpty) return null;

  final ranked = scores.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final best = ranked.first;
  final runnerUp = ranked.length > 1 ? ranked[1].value : 0;

  // Need a distinctive hit, or two supporting hits, and a clear lead.
  final distinctiveHits = tokens.where((token) {
    return _distinctive[best.key]?.contains(token) ?? false;
  }).length;
  final confident = distinctiveHits >= 1 || best.value >= 2;
  if (!confident) return null;
  if (best.value <= runnerUp) return null;
  if (best.value - runnerUp < 2 && distinctiveHits == 0) return null;

  // Very short single tokens that are only supporting words stay uncertain.
  if (tokens.length == 1 && tokens.first.length <= 3 && distinctiveHits == 0) {
    return null;
  }

  return best.key;
}

final RegExp _spanishMarks = RegExp(r'[ñÑ¿¡]');
final RegExp _tokenSplit = RegExp(
    r"[^a-zA-ZàáâãäåèéêëìíîïñòóôõöùúûüýÿçœÀÁÂÃÄÅÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝŸÇŒ']+");

List<String> _tokens(String phrase) {
  return phrase
      .toLowerCase()
      .split(_tokenSplit)
      .map((token) => token.trim())
      .where((token) => token.isNotEmpty)
      .toList();
}

/// Words that strongly identify a language on their own.
const Map<String, Set<String>> _distinctive = {
  'ES': {
    'perro',
    'vino',
    'cuenta',
    'quiero',
    'queiro',
    'quieres',
    'perdon',
    'perdón',
    'cuanto',
    'cuánto',
    'puedo',
    'muchos',
    'muchas',
    'alquiler',
    'hola',
    'tres',
    'gracias',
    'favor',
    'buenos',
    'buenas',
    'días',
    'dias',
    'dónde',
    'donde',
    'cómo',
    'también',
    'tambien',
    'aquí',
    'aqui',
    'pollo',
    'botella',
    'cerveza',
    'comida',
    'coche',
    'semana',
    'nosotros',
    'ustedes',
    'ellos',
    'ellas',
    'señor',
    'senor',
    'señora',
    'senora',
    'está',
    'estoy',
    'tengo',
    'tienes',
    'hay',
    'porque',
    'cuando',
    'cuándo',
    'quién',
    'quien',
    'messa',
    'mesa',
    'eso',
  },
  'EN': {
    'welcome',
    'hello',
    'thanks',
    'thank',
    'please',
    'goodmorning',
    'goodbye',
    'what',
    'where',
    'which',
    'would',
    'could',
    'should',
    'have',
    'this',
    'that',
    'with',
    'from',
    'your',
    'you',
    'the',
  },
  'FR': {
    'bonjour',
    'merci',
    'voudrais',
    'bonsoir',
    'avec',
    'vous',
    'nous',
    'oui',
  },
  'DE': {
    'bitte',
    'danke',
    'guten',
    'tschuss',
    'tschüss',
    'ich',
    'nicht',
    'und',
  },
  'IT': {
    'ciao',
    'grazie',
    'prego',
    'buongiorno',
    'sono',
  },
  'PT': {
    'obrigado',
    'obrigada',
    'você',
    'voce',
    'não',
    'nao',
    'olá',
  },
};

/// Common function words. Alone they are not enough to name a language.
const Map<String, Set<String>> _supporting = {
  'ES': {
    'de',
    'el',
    'la',
    'los',
    'las',
    'un',
    'una',
    'y',
    'que',
    'es',
    'por',
    'para',
    'con',
    'mi',
    'tu',
    'su',
    'del',
    'al',
    'en',
    'muy',
    'pero',
  },
  'EN': {
    'a',
    'an',
    'and',
    'is',
    'are',
    'my',
    'me',
    'i',
    'to',
    'of',
    'in',
    'on',
    'for',
  },
  'FR': {
    'le',
    'la',
    'les',
    'un',
    'une',
    'de',
    'des',
    'et',
    'je',
    'est',
  },
  'DE': {
    'der',
    'die',
    'das',
    'ein',
    'eine',
    'und',
    'ist',
  },
  'IT': {
    'il',
    'lo',
    'la',
    'gli',
    'di',
    'che',
    'per',
    'una',
  },
  'PT': {
    'o',
    'a',
    'os',
    'as',
    'de',
    'do',
    'da',
    'um',
    'uma',
    'e',
  },
};

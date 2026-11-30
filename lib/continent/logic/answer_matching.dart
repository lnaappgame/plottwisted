// Saisie tolérante des titres, mêmes règles que le prototype web du
// Continent. Depuis le 26/11/2026, les Storyboards sont un QCM (plus de
// saisie) : ces règles servent encore à comparer des titres (bonus « nom
// rouge », contrôle des pièges de pieges.json).
// - minuscules, sans accents (œ → oe, æ → ae, ß → ss) ;
// - toute ponctuation devient une espace ;
// - UN article initial est ignoré (le, la, les, l, un, une, des, the, a, an) ;
// - les espaces sont retirées ;
// - titre français OU anglais accepté, « & » valant « et », « and » ou rien ;
// - réponse exacte, ou à une faute près (distance de Levenshtein 1) si le
//   titre normalisé fait au moins 6 caractères.

const Map<String, String> _folding = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a',
  'ç': 'c', 'ć': 'c', 'č': 'c',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ę': 'e', 'ě': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i',
  'ñ': 'n', 'ń': 'n', 'ň': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u',
  'ý': 'y', 'ÿ': 'y',
  'š': 's', 'ś': 's', 'ž': 'z', 'ź': 'z', 'ż': 'z', 'ł': 'l', 'ř': 'r', 'ď': 'd', 'ť': 't',
  'œ': 'oe', 'æ': 'ae', 'ß': 'ss',
};

final RegExp _nonAlnum = RegExp(r'[^a-z0-9]+');
final RegExp _leadingArticle = RegExp(r'^(le|la|les|l|un|une|des|the|a|an) ');

/// Forme normalisée d'un titre ou d'une réponse (voir les règles en tête de fichier).
String normalizeAnswer(String input) {
  final lower = input.toLowerCase();
  final b = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    b.write(_folding[ch] ?? ch);
  }
  var s = b.toString().replaceAll(_nonAlnum, ' ').trim();
  s = s.replaceFirst(_leadingArticle, '');
  return s.replaceAll(' ', '');
}

/// Toutes les formes acceptées pour un film : titres FR et US, avec « & »
/// lu comme « et », « and » ou rien.
Set<String> answerVariants(Iterable<String> titles) {
  final out = <String>{};
  for (final t in titles) {
    if (t.trim().isEmpty) continue;
    for (final rep in const [' et ', ' and ', ' ']) {
      out.add(normalizeAnswer(t.replaceAll('&', rep)));
    }
  }
  out.remove('');
  return out;
}

/// Distance de Levenshtein, bornée : renvoie 2 dès que les longueurs
/// diffèrent de plus de 1 (seule une faute est tolérée).
int boundedLevenshtein(String a, String b) {
  if ((a.length - b.length).abs() > 1) return 2;
  var prev = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final del = prev[j] + 1, ins = cur[j - 1] + 1, sub = prev[j - 1] + cost;
      cur[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Vrai si [input] est une bonne réponse pour un film de titres [titles].
bool isAcceptedAnswer(String input, Iterable<String> titles) {
  final r = normalizeAnswer(input);
  if (r.isEmpty) return false;
  for (final v in answerVariants(titles)) {
    if (v == r) return true;
    if (v.length >= 6 && boundedLevenshtein(v, r) <= 1) return true;
  }
  return false;
}

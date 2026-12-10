import 'dart:math' as math;

/// Règles chiffrées du mode Soirée : points, durées, nombre de questions,
/// rotation du lecteur, lettres d'avance de la finale aux dés et
/// tolérance de saisie. Fonctions pures, testées une à une.
class PartyRules {
  PartyRules._();

  // ─── Durées ───
  /// Manche 1 : un mot du pitch de plus toutes les [pitchWordMs].
  static const int pitchWordMs = 700;

  /// Manche 3 : temps de parole de chaque équipe.
  static const int pingPongTurnMs = 10000;

  /// Finale aux dés : une lettre de plus pour tout le monde chaque seconde.
  static const int diceRevealEveryMs = 1000;

  /// Finale aux dés : compte à rebours entre le dernier lancer et la course.
  static const int diceCountdownMs = 3000;

  /// Finale aux dés : une mauvaise proposition bloque l'équipe 3 s.
  static const int wrongGuessBlockMs = 3000;

  /// Finale aux dés : une lettre du titre toutes les 3 s une fois le pitch
  /// entièrement affiché (dernier indice).
  static const int diceTitleLetterEveryMs = 3000;

  /// Finale aux dés : les caractères d'avance ne dépassent jamais cette part
  /// du pitch.
  static const double dicePitchCapRatio = 0.7;

  /// Finale aux dés : durée de la « PAUSE 10 s » (une par équipe).
  static const int dicePauseMs = 10000;

  // ─── Points ───
  static const int pitchBonusPoints = 1;
  static const int choicePoints = 2;
  static const int themePoints = 3;
  static const int twistTitlePoints = 5;
  static const int twistNamePoints = 5;

  // ─── Nombre de questions : plus d'équipes, plus de questions ───
  /// Manche 1 : 6, 8 ou 10 pitchs pour 2, 3 ou 4 équipes.
  static int pitchCount(int teams) => 2 * teams + 2;

  /// Manche 2 : trois questions par équipe.
  static const int choicesPerTeam = 3;

  /// Manche 3 : trois thèmes par équipe (l'équipe qui commence change à chaque thème).
  static const int themesPerTeam = 3;

  /// Pubs de la manche 2 : au plus 3 par téléphone pendant la manche, et le
  /// MJ n'attend jamais plus de 45 s les joueurs qui regardent une pub.
  static const int partyAdsPerPhone = 3;
  static const int partyAdTimeoutMs = 45000;

  /// Manche 2 : trois questions par équipe.
  static int choiceCount(int teams) => choicesPerTeam * teams;

  /// Manche 3 : trois thèmes par équipe.
  static int themeCount(int teams) => themesPerTeam * teams;

  /// Finale « Double twist ».
  static const int twistCount = 3;

  /// Manche 1 : 3 points si l'équipe buzze dans le premier tiers du pitch,
  /// 2 dans le deuxième, 1 dans le dernier (ou une fois le pitch complet).
  static int pitchPoints(int wordsShown, int totalWords) {
    if (totalWords <= 0) return 1;
    if (wordsShown * 3 <= totalWords) return 3;
    if (wordsShown * 3 <= totalWords * 2) return 2;
    return 1;
  }

  /// Manche 2 : équipe interrogée par la question [question] (les équipes
  /// à tour de rôle).
  static int targetTeam(int question, int teams) => question % teams;

  /// Manche 2, MJ tournant : équipe du lecteur de la question [question].
  /// Jamais l'équipe interrogée ; à 3 ou 4 équipes, le lecteur change aussi
  /// d'un tour à l'autre, pour que chaque équipe lise autant que les autres.
  static int readerTeam(int question, int teams) {
    final target = targetTeam(question, teams);
    final shift = 1 + (question ~/ teams) % (teams - 1);
    return (target + shift) % teams;
  }

  // ─── Finale aux dés ───
  /// Valeurs possibles d'un dé.
  static bool isDieValue(int v) => v >= 1 && v <= 6;

  /// Lance 2 dés de 1 à 6.
  static (int, int) rollDice(math.Random rng) => (1 + rng.nextInt(6), 1 + rng.nextInt(6));

  /// Caractères du pitch montrés d'avance à une équipe = son score × le
  /// total du lancer commun (2 à 12), plafonnés à [dicePitchCapRatio] du
  /// pitch. Une équipe à 0 point part de 0.
  static int headStartChars({required int score, required int diceTotal, required int charCount}) {
    final cap = (charCount * dicePitchCapRatio).floor();
    return math.max(0, math.min(score * diceTotal, cap));
  }

  /// Nombre de caractères d'un texte (points de code).
  static int charCount(String text) => text.runes.length;

  /// Les [n] premiers caractères de [text].
  static String prefix(String text, int n) => String.fromCharCodes(text.runes.take(n));

  static final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

  static bool isLetterOrDigit(String ch) => _letterOrDigit.hasMatch(ch);

  /// Lettres (et chiffres) à trouver dans un titre.
  static int letterCount(String title) => title.split('').where(isLetterOrDigit).length;

  /// Ordre de révélation des lettres d'un titre : une permutation des
  /// positions des lettres, la même pour toutes les équipes (et tous les
  /// téléphones) puisqu'elle ne dépend que de la graine de la partie.
  static List<int> revealOrder(String title, int seed) {
    final chars = title.split('');
    final positions = [for (var i = 0; i < chars.length; i++) if (isLetterOrDigit(chars[i])) i];
    positions.shuffle(math.Random(seed));
    return positions;
  }

  /// Le titre tel qu'une équipe le voit : les [revealed] premières lettres
  /// de [order] visibles, les autres remplacées par « _ ». Espaces et
  /// ponctuation visibles d'office.
  static String mask(String title, List<int> order, int revealed) {
    final shown = order.take(revealed).toSet();
    final chars = title.split('');
    return [
      for (var i = 0; i < chars.length; i++) !isLetterOrDigit(chars[i]) || shown.contains(i) ? chars[i] : '_',
    ].join();
  }

  /// Le titre caché pendant la pause d'une autre équipe : chaque lettre
  /// devient « ? », espaces et ponctuation restent.
  static String hiddenMask(String title) => title.split('').map((c) => isLetterOrDigit(c) ? '?' : c).join();

  // ─── Tolérance de saisie ───
  static const Map<String, String> _accents = {
    'À': 'A', 'Á': 'A', 'Â': 'A', 'Ã': 'A', 'Ä': 'A', 'Å': 'A', 'Æ': 'AE',
    'Ç': 'C',
    'È': 'E', 'É': 'E', 'Ê': 'E', 'Ë': 'E',
    'Ì': 'I', 'Í': 'I', 'Î': 'I', 'Ï': 'I',
    'Ñ': 'N',
    'Ò': 'O', 'Ó': 'O', 'Ô': 'O', 'Õ': 'O', 'Ö': 'O', 'Ø': 'O', 'Œ': 'OE',
    'Ù': 'U', 'Ú': 'U', 'Û': 'U', 'Ü': 'U',
    'Ý': 'Y', 'Ÿ': 'Y',
  };

  /// Majuscules sans accents : « Élémentaire » → « ELEMENTAIRE ».
  static String stripAccents(String input) =>
      input.toUpperCase().split('').map((ch) => _accents[ch] ?? ch).join();

  /// Articles tolérés en tête de titre (« Le Roi lion » = « Roi lion »,
  /// « The Matrix » = « Matrix »). « L' » devient le mot « L ».
  static const Set<String> _articles = {'LE', 'LA', 'LES', 'L', 'UN', 'UNE', 'DES', 'THE', 'A', 'AN'};

  static List<String> _words(String s) =>
      stripAccents(s).replaceAll('&', ' & ').split(RegExp(r'[^A-Z0-9&]+')).where((w) => w.isNotEmpty).toList();

  /// Les formes comparables d'un titre : avec et sans article de tête, avec
  /// « & » ignoré, ou avec « & », « ET » et « AND » confondus.
  static Set<String> _forms(String s) {
    final words = _words(s);
    final variants = [
      words,
      if (words.length > 1 && _articles.contains(words.first)) words.sublist(1),
    ];
    return {
      for (final v in variants) ...[
        v.where((w) => w != '&').join(),
        v.map((w) => w == 'ET' || w == 'AND' ? '&' : w).join(),
      ],
    }..remove('');
  }

  /// Vrai si [guess] désigne [answer], aux accents, à la casse, à la
  /// ponctuation, aux espaces et à l'article de tête près.
  static bool answerMatches(String guess, String answer) => _forms(guess).intersection(_forms(answer)).isNotEmpty;
}

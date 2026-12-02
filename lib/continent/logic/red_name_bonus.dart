import 'dart:math';

import '../../data/puzzles_data.dart';
import '../../models/puzzle.dart';
import 'answer_matching.dart';

/// Bonus « nom rouge » : après une énigme trouvée dont un nom est montré en
/// rouge (un leurre : le rôle du même acteur dans un AUTRE film) et dont ce
/// film d'origine est connu (`PersonRef.decoyFilm`), on demande « De quel film
/// vient le nom rouge « X » ? » — 4 titres, 1 seul essai.
///
/// 339 leurres sur 394 ont ce film renseigné au 26/11/2026 ; les autres
/// (incertains, ou film d'une énigme en réserve) restent sans bonus. Depuis
/// le 02/12, pas de bonus non plus quand le nom rouge contient déjà sa
/// réponse ([answerInName]).
class RedNameBonus {
  final String decoyName;
  final String answer;

  /// Les 4 titres proposés, dans un ordre mélangé mais stable pour l'énigme.
  final List<String> choices;

  const RedNameBonus({required this.decoyName, required this.answer, required this.choices});

  int get answerIndex => choices.indexOf(answer);

  /// Bonus de l'énigme [puzzle] (clé [key], qui fixe le tirage), ou null si
  /// aucun nom rouge n'a de film d'origine connu.
  static RedNameBonus? forPuzzle(Puzzle puzzle, String key, String locale, {List<String>? pool}) {
    PersonRef? person;
    if (puzzle.p1InitialColor == NameColor.red && _eligible(puzzle.p1, locale)) {
      person = puzzle.p1;
    } else if (puzzle.hasP2 && puzzle.p2InitialColor == NameColor.red && _eligible(puzzle.p2, locale)) {
      person = puzzle.p2;
    }
    if (person == null) return null;
    final answer = person.decoyFilmFor(locale).trim();
    final decoy = person.decoyFor(locale).trim();
    final rng = Random(_stableHash('$key|$locale'));
    final avoid = {answer, puzzle.titleFor(locale)};
    // Une mauvaise réponse ne doit jamais pouvoir être juste : ni le même film
    // sous un autre libellé, ni un film de la même saga (suite, épisode,
    // univers partagé), où le même acteur reprend souvent le même rôle.
    final candidates = <String, String>{
      for (final t in pool ?? filmPool(locale))
        if (!avoid.any((a) => sameFranchise(t, a))) titleKey(t): t
    }.values.toList()
      ..sort();
    candidates.shuffle(rng);
    final picked = <String>[];
    for (final c in candidates) {
      if (picked.length == 3) break;
      if (picked.any((p) => sameFranchise(p, c))) continue; // deux fois la même saga : trop facile
      picked.add(c);
    }
    final choices = [answer, ...picked]..shuffle(rng);
    if (choices.length < 2) return null;
    return RedNameBonus(decoyName: decoy, answer: answer, choices: choices);
  }

  static bool _eligible(PersonRef p, String locale) {
    final decoy = p.decoyFor(locale).trim(), film = p.decoyFilmFor(locale).trim();
    return decoy.isNotEmpty && film.isNotEmpty && !answerInName(decoy, film);
  }

  /// Le nom rouge [decoy] trahit-il déjà son film [film] ? Alors la question
  /// serait ridicule (« La méchante dans Divergente » → Divergente, « John
  /// Wick » → John Wick, « Jim West » → Wild Wild West) : pas de bonus.
  /// Vrai si l'un des deux titres normalisés contient l'autre (un titre de
  /// moins de 4 lettres doit être un mot entier de l'autre : « V », mais pas
  /// « Ed » dans Shaun of the Dead), ou s'ils ont un mot commun d'au moins
  /// 4 lettres, hors mots vides (« dans », « with »...). Langue par langue.
  static bool answerInName(String decoy, String film) {
    final kd = titleKey(decoy), kf = titleKey(film);
    if (kd.isEmpty || kf.isEmpty) return false;
    final wd = _words(decoy), wf = _words(film);
    bool inside(String part, String whole, Set<String> wholeWords) =>
        part.length >= 4 ? whole.contains(part) : wholeWords.contains(part);
    if (inside(kf, kd, wd) || inside(kd, kf, wf)) return true;
    return wd.any((w) => w.length >= 4 && !_stopWords.contains(w) && wf.contains(w));
  }

  /// Mots d'un texte, en minuscules et sans accents.
  static Set<String> _words(String text) => {
        for (final w in text.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)))
          if (normalizeAnswer(w) case final n when n.isNotEmpty) n,
      };

  /// Mots vides d'au moins 4 lettres, fréquents dans les descriptions des
  /// noms rouges (« Le gentil dans le film où... ») comme dans les titres.
  static const Set<String> _stopWords = {
    'dans', 'avec', 'pour', 'sans', 'sous', 'chez', 'vers', 'entre', 'contre', 'plus', 'tout', 'tous', 'toute',
    'toutes', 'celui', 'celle', 'ceux', 'celles', 'elle', 'elles', 'leur', 'leurs', 'notre', 'votre', 'cette',
    'dont', 'quand', 'comme', 'mais', 'aussi', 'apres', 'avant', 'depuis', 'encore', 'tres', 'trop', 'film', 'films',
    'role', 'personnage', 'with', 'from', 'into', 'that', 'this', 'their', 'there', 'these', 'those', 'what', 'when',
    'where', 'which', 'over', 'under', 'about', 'after', 'before', 'movie', 'character', 'part',
  };

  /// Clé d'un titre : même film sous deux libellés (« Mission : Impossible »,
  /// « MISSION IMPOSSIBLE », « The Matrix » / « Matrix ») = même clé.
  static String titleKey(String title) => normalizeAnswer(title);

  /// Sagas et univers partagés où un même acteur reprend le même rôle d'un
  /// film à l'autre, en fragments de titres normalisés (voir titleKey).
  static const Map<String, List<String>> kSagas = {
    // Univers Marvel, y compris Spider-Man (Strange, Peter Parker, Osborn
    // passent d'une série de films à l'autre).
    'marvel': [
      'avengers', 'thor', 'ironman', 'captainamerica', 'gardiensdelagalaxie', 'guardiansofthegalaxy',
      'blackpanther', 'doctorstrange', 'spiderman', 'antman', 'captainmarvel', 'hulk', 'blackwidow',
      'wakanda', 'shangchi', 'eternals', 'lesgardiens',
    ],
    'xmen': ['xmen', 'wolverine', 'deadpool', 'logan', 'fantastiques', 'fantasticfour', 'quatrefantastiques'],
    'dc': [
      'batman', 'darkknight', 'chevaliernoir', 'manofsteel', 'justiceleague', 'superman', 'wonderwoman',
      'aquaman', 'suicidesquad',
    ],
    'bond': [
      'jamesbond', '007', 'casinoroyale', 'skyfall', 'spectre', 'goldeneye', 'demainnemeurtjamais',
      'tomorrowneverdies', 'mondenesuffitpas', 'worldisnotenough', 'meursunautrejour', 'dieanotherday',
      'quantumofsolace', 'mourirpeutattendre', 'notimetodie', 'goldfinger', 'drno', 'bonbaisersderussie',
      'fromrussiawithlove', 'permisdetuer', 'licencetokill', 'moonraker', 'octopussy', 'tuerneststpasjouer',
    ],
    'terredumilieu': ['seigneurdesanneaux', 'lordoftherings', 'hobbit'],
    'starwars': [
      'starwars', 'guerredesetoiles', 'empirecontreattaque', 'empirestrikesback', 'retourdujedi',
      'returnofthejedi', 'reveildelaforce', 'forceawakens', 'rogueone', 'menacefantome', 'phantommenace',
      'attaquedesclones', 'attackoftheclones', 'revanchedessith', 'revengeofthesith', 'derniersjedi', 'lastjedi',
    ],
    'harrypotter': ['harrypotter', 'animauxfantastiques', 'fantasticbeasts'],
    'parrain': ['parrain', 'godfather'],
    'rocky': ['rocky', 'creed'],
    'rambo': ['rambo', 'firstblood'],
    'missionimpossible': ['missionimpossible'],
    'topgun': ['topgun'],
    'meninblack': ['meninblack'],
    'asterix': ['asterix'],
    'avatar': ['avatar'],
    'jurassic': ['jurassic'],
    'pirates': ['piratesdescaraibes', 'piratesofthecaribbean'],
    'fastfurious': ['fastandfurious', 'fastfurious', 'furious'],
    'indianajones': [
      'indianajones', 'aventuriersdelarche', 'raidersofthelostark', 'templemaudit', 'templeofdoom',
      'dernierecroisade', 'lastcrusade',
    ],
    'matrix': ['matrix'],
    'terminator': ['terminator'],
    'alien': ['alien', 'prometheus'],
    'toystory': ['toystory'],
    'shrek': ['shrek'],
    'hungergames': ['hungergames'],
    'retourverslefutur': ['retourverslefutur', 'backtothefuture'],
    'madmax': ['madmax'],
    'transformers': ['transformers'],
    'twilight': ['twilight', 'fascination'],
    'johnwick': ['johnwick'],
    'jumanji': ['jumanji'],
    'ghostbusters': ['ghostbusters', 'sosfantomes'],
    'kingsman': ['kingsman'],
    'poirot': ['poirot'],
    'sherlock': ['sherlock'],
    'bourne': ['bourne'],
    'diehard': ['diehard', 'piegedecristal', '58minutespourvivre', 'unejourneeenenfer'],
    'armefatale': ['armefatale', 'lethalweapon'],
    'ocean': ['oceans'],
    'expendables': ['expendables'],
    'taxi': ['taxi'],
    'visiteurs': ['visiteurs'],
    'bondieu': ['bondieu'],
    'gendarme': ['gendarme'],
    'oss117': ['oss117'],
  };

  /// Saga d'un titre : celle de [kSagas] dont un fragment apparaît dans le
  /// titre ; sinon le début du titre (avant « : » ou « , »), sans numéro de
  /// suite (« Top Gun : Maverick » et « Top Gun », « Star Wars 5 », « Le
  /// Parrain, 2e partie »). Null pour un titre trop court pour en juger.
  static String? sagaOf(String title) {
    final key = titleKey(title);
    for (final e in kSagas.entries) {
      if (e.value.any(key.contains)) return e.key;
    }
    final head = title.split(RegExp(r'\s*[:,–—]\s*|\s+-\s+')).first;
    final base = titleKey(head).replaceAll(RegExp(r'(\d+|ii|iii|iv)$'), '');
    return base.length >= 4 ? 'base:$base' : null;
  }

  /// Même film (autre libellé) ou même saga.
  static bool sameFranchise(String a, String b) {
    if (titleKey(a) == titleKey(b)) return true;
    final sa = sagaOf(a);
    return sa != null && sa == sagaOf(b);
  }

  static final Map<String, List<String>> _pools = {};

  /// Les films « de la base » parmi lesquels on pioche les mauvaises
  /// réponses : les films d'origine des noms rouges et orange, puis les
  /// titres des énigmes (sans doublons).
  static List<String> filmPool(String locale) =>
      _pools.putIfAbsent(locale, () => filmPoolFrom([for (final w in kWorlds) ...w.puzzles], locale));

  /// Même chose, limitée à [puzzles] (le Continent : seulement les énigmes
  /// présentes sur la carte, jamais celles gardées en réserve).
  static List<String> filmPoolFrom(Iterable<Puzzle> puzzles, String locale) {
    // Sans doublon à la casse près (« Le Parrain » / « LE PARRAIN »).
    final out = <String, String>{};
    for (final p in puzzles) {
      for (final person in [p.p1, p.p2]) {
        final f = person.decoyFilmFor(locale).trim();
        if (f.isNotEmpty) out.putIfAbsent(f.toLowerCase(), () => f);
        final o = person.sameRoleFilmFor(locale).trim();
        if (o.isNotEmpty) out.putIfAbsent(o.toLowerCase(), () => o);
      }
    }
    for (final p in puzzles) {
      final t = p.titleFor(locale).trim();
      // Titres de la base en capitales (« GLADIATOR ») : remis en forme de
      // titre pour ne pas trahir la bonne réponse par la casse.
      if (t.isNotEmpty) out.putIfAbsent(t.toLowerCase(), () => _titleCase(t));
    }
    return out.values.toList();
  }

  static String _titleCase(String t) {
    if (t != t.toUpperCase()) return t;
    final lower = t.toLowerCase();
    return lower.isEmpty ? lower : lower[0].toUpperCase() + lower.substring(1);
  }

  /// Hachage stable d'une chaîne (le hashCode de Dart n'est pas garanti
  /// identique d'un lancement à l'autre).
  static int _stableHash(String s) {
    var h = 0x811C9DC5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0x7FFFFFFF;
    }
    return h;
  }
}

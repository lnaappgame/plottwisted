import 'dart:math' as math;

import '../data/enigmes_data.dart';
import '../data/puzzles_data.dart';
import '../data/soiree_fake_ads_data.dart';
import '../models/puzzle.dart';
import 'party_config.dart';
import 'party_rules.dart';

// ─────────────────────────────────────────────────────────────────────────
// Contenu d'une soirée, tel qu'il est écrit dans lib/data/soiree_data.dart.
// Chaque question porte une étiquette « famille » (dessin animé ou film
// récent, tous publics) : en mode Famille, ces questions passent en premier.
// ─────────────────────────────────────────────────────────────────────────

/// Renvoi vers une énigme de la base de PT (lib/data/puzzles_data.dart), par
/// numéro de monde et titre français : le pitch, les noms et le film du nom
/// rouge (`decoyFilm`) viennent de la base, rien n'est recopié.
class PitchRef {
  final int world;
  final String title;
  final bool family;

  /// Pitch écrit à part (pack de Noël), sans passer par la base de PT.
  final CustomPitch? custom;
  const PitchRef(this.world, this.title, {required this.family}) : custom = null;
  const PitchRef.custom(CustomPitch this.custom)
      : world = 0,
        title = '',
        family = false;

  /// Convient à ce public ? (Un pitch propre « Amis » porte un nom rouge
  /// sans vrai nom connu : jamais proposé en mode Famille.)
  bool get isFamily => custom?.family ?? family;
  String get label => custom?.answer ?? title;
}

/// Pitch écrit et sourcé à part (Cowork). Le nom rouge est entouré de `**`
/// dans [text] ; [redFilm] est le film d'où il vient, [redActor] l'acteur.
class CustomPitch {
  final String id;
  final String answer;
  final String year;
  final String text;
  final bool family;
  final String redActor;
  final String redFilm;
  final String source;
  const CustomPitch({
    required this.id,
    required this.answer,
    required this.year,
    required this.text,
    required this.family,
    this.redActor = '',
    this.redFilm = '',
    required this.source,
  });
}

/// Fausse pub humoristique entre deux manches : produit inventé, slogan et
/// « spot » lu à voix haute par le maître du jeu. Ce n'est PAS une pub AdMob.
class FakeAd {
  final String id;
  final String product;
  final String slogan;
  final String spot;
  final bool family;
  const FakeAd({required this.id, required this.product, required this.slogan, required this.spot, required this.family});

  /// Les lignes du spot (une par phrase), pour la lecture à voix haute.
  List<String> get lines => spot.split(RegExp(r'(?<=[.!?…])\s+')).where((l) => l.isNotEmpty).toList();
}

/// Manche 2, « Choix absurde » : une question, 4 réponses, une seule juste.
class ChoiceQuestion {
  final String id;
  final String question;
  final String questionUs;
  final List<String> answers;
  final List<String> answersUs;

  /// Index de la bonne réponse : 0 = A … 3 = D.
  final int correct;
  final bool family;

  /// Film (ou licence) dont parle la question : deux questions sur le même
  /// film ne tombent jamais le même soir.
  final String film;

  /// Question provisoire, à remplacer par le contenu écrit et sourcé à part
  /// (titres québécois, traductions étrangères, faits incongrus).
  final bool aRemplacer;

  /// D'où vient la question (source vérifiable), pour la relecture.
  final String source;

  /// « Le saviez-vous ? » : explication ou note déjà écrite (et sourcée) dans
  /// le contenu de Cowork, montrée après la réponse. Vide : pas de carte.
  final String anecdote;
  final String anecdoteUs;

  const ChoiceQuestion({
    required this.id,
    required this.question,
    required this.questionUs,
    required this.answers,
    required this.answersUs,
    required this.correct,
    required this.family,
    required this.source,
    this.film = '',
    this.aRemplacer = false,
    this.anecdote = '',
    this.anecdoteUs = '',
  });
}

/// Un film d'une liste de référence du ping-pong.
class RefFilm {
  final String fr;
  final String us;
  final int year;
  const RefFilm(this.fr, this.us, this.year);

  /// Entrée de liste sans année ni titre anglais (listes de Cowork : le
  /// texte est affiché tel quel, notes entre parenthèses comprises).
  const RefFilm.fr(this.fr)
      : us = '',
        year = 0;
}

/// Manche 3, « Ping-pong » : un thème et sa liste de référence, montrée à la
/// fin du thème.
class PingPongTheme {
  final String id;
  final String title;
  final String titleUs;
  final bool family;
  final List<RefFilm> reference;

  /// Thème sans liste de référence sûre pour l'instant : jouable, mais sa
  /// liste reste à écrire et à sourcer.
  final bool aCompleter;
  final String source;

  /// Thème qui révèle une fin (« le héros meurt », « le méchant gagne ») :
  /// jamais proposé en mode Famille, même pour compléter une manche.
  final bool adultsOnly;

  /// Les réponses sont des noms d'acteurs, pas des titres de films.
  final bool byActor;

  const PingPongTheme({
    required this.id,
    required this.title,
    required this.titleUs,
    required this.family,
    required this.reference,
    required this.source,
    this.aCompleter = false,
    this.adultsOnly = false,
    this.byActor = false,
  });
}

/// Énigme de la finale aux dés : un texte de type « énigme de la semaine »,
/// dont la réponse est révélée lettre à lettre. Soit tirée de la base de PT
/// ([FinalEnigma.base], par sujet, dans lib/data/enigmes_data.dart), soit
/// écrite et sourcée à part ([FinalEnigma.text], pack de Noël).
class FinalEnigma {
  final String id;

  /// Sujet de l'énigme de la base de PT (vide pour un texte propre).
  final String baseSubject;
  final String answer;
  final String text;
  final String year;
  final bool family;
  final String source;

  /// Autres réponses que le MJ peut accepter (« Sonic » pour Sonic, le film).
  /// La réponse se donne à voix haute et le MJ valide : c'est une aide, elle
  /// n'agit sur aucune saisie.
  final List<String> alsoAccepted;

  /// Note de relecture (jamais affichée) : voix française, film de référence…
  final String note;

  /// Le nom piégé : nom → film d'où il vient (acteur), pour la relecture.
  final String trap;

  const FinalEnigma.base(this.baseSubject, {required this.family})
      : id = 'base:$baseSubject',
        answer = '',
        text = '',
        year = '',
        alsoAccepted = const [],
        note = '',
        trap = '',
        source = 'Base PT : énigme de la semaine';

  const FinalEnigma.text({
    required this.id,
    required this.answer,
    required this.text,
    required this.source,
    this.year = '',
    this.family = true,
    this.alsoAccepted = const [],
    this.note = '',
    this.trap = '',
  }) : baseSubject = '';
}

/// Une soirée complète.
class SoireeContent {
  final String id;

  /// Nom de la soirée, affiché au choix de la soirée.
  final String title;
  final String titleUs;

  /// Une phrase pour la présenter.
  final String blurb;
  final String blurbUs;

  /// Soirée verrouillée jusqu'à cette date locale (le jour même, dès minuit),
  /// et le texte affiché tant qu'elle l'est (« le 18 décembre »).
  final DateTime? unlockAt;
  final String unlockLabel;
  final String unlockLabelUs;

  /// Manche 1 (« Le Pitch »).
  final List<PitchRef> pitches;

  /// Pitchs de complément (base de PT, tous publics) quand ceux de la soirée
  /// ne suffisent pas à 2 × équipes + 2 (Noël : 5 pitchs Famille propres).
  final List<PitchRef> extraPitches;

  /// Manche 2 (« Choix absurde »).
  final List<ChoiceQuestion> choices;

  /// Manche 3 (« Ping-pong »).
  final List<PingPongTheme> themes;

  /// Fonds commun de thèmes pour compléter la manche 3 quand ceux de la
  /// soirée ne suffisent pas (3 thèmes par équipe).
  final List<PingPongTheme> extraThemes;

  /// Finale « Double twist » (un seul téléphone) : pitchs piégés (nom rouge
  /// et film d'où il vient).
  final List<PitchRef> finals;

  /// Finale aux dés (mode connecté) : une énigme de type « énigme de la
  /// semaine ». Vide : la finale aux dés reprend le premier pitch piégé.
  final List<FinalEnigma> finalEnigmas;

  const SoireeContent({
    required this.id,
    required this.pitches,
    this.extraPitches = const [],
    required this.choices,
    required this.themes,
    this.extraThemes = const [],
    required this.finals,
    this.finalEnigmas = const [],
    this.title = '',
    this.titleUs = '',
    this.blurb = '',
    this.blurbUs = '',
    this.unlockAt,
    this.unlockLabel = '',
    this.unlockLabelUs = '',
  });

  String titleFor(String locale) => locale == 'en' && titleUs.isNotEmpty ? titleUs : title;
  String blurbFor(String locale) => locale == 'en' && blurbUs.isNotEmpty ? blurbUs : blurb;
  String unlockLabelFor(String locale) => locale == 'en' && unlockLabelUs.isNotEmpty ? unlockLabelUs : unlockLabel;

  /// Verrouillée à la date locale [now] ? ([unlockAt] est une date locale.)
  bool isLocked(DateTime now) => unlockAt != null && now.isBefore(unlockAt!);
}

// ─────────────────────────────────────────────────────────────────────────
// Contenu résolu pour une partie : la langue et le public sont appliqués.
// ─────────────────────────────────────────────────────────────────────────

/// Un « mot » du pitch affiché mot à mot. Un nom de personnage compte pour
/// un seul mot, avec sa couleur ; [prefix] et [suffix] gardent la
/// ponctuation collée (« {p1}, » → « Woody » + « , »).
class PitchToken {
  final String text;
  final NameColor? color;
  final String prefix;
  final String suffix;
  const PitchToken(this.text, {this.color, this.prefix = '', this.suffix = ''});

  bool get isName => color != null;
  String get display => '$prefix$text$suffix';
}

/// Un pitch prêt à jouer (manche 1 ou finale).
class PitchQuestion {
  final String id;
  final List<PitchToken> tokens;

  /// Le titre à trouver.
  final String answer;
  final String year;
  final bool family;

  /// Autres réponses acceptées, montrées au MJ à côté du titre.
  final List<String> alsoAccepted;

  /// Le nom rouge affiché, l'acteur qui se cache derrière et le film d'où
  /// vient ce nom : null quand le pitch n'affiche pas de nom rouge
  /// accompagné de son film (vrais noms du mode Famille, par exemple).
  final String? redName;
  final String? redActor;
  final String? redFilm;

  const PitchQuestion({
    required this.id,
    required this.tokens,
    required this.answer,
    required this.year,
    required this.family,
    this.alsoAccepted = const [],
    this.redName,
    this.redActor,
    this.redFilm,
    this.redIsTitle = false,
  });

  /// Le nom rouge est aussi un titre de film (Joker, Beetlejuice…) : demander
  /// « de quel film vient ce nom » n'a aucun sens, le bonus devient « quel
  /// acteur a joué ce rôle ? » (l'acteur est [redActor], le même que celui
  /// du nom bleu : le rôle rouge vient d'un autre film du même acteur).
  final bool redIsTitle;

  /// Bonus « acteur » à la place du bonus « film ».
  bool get bonusIsActor => redFilm != null && redIsTitle && (redActor ?? '').isNotEmpty;

  /// Manche 1 : bonus possible (+1) si l'équipe donne le film du nom rouge
  /// (ou l'acteur du rôle, voir [bonusIsActor]).
  bool get hasBonus => redFilm != null;

  String get text => tokens.map((t) => t.display).join(' ');

  /// « Titre (année) », ou le titre seul quand il n'y a pas d'année (énigme
  /// de la finale sur un acteur ou un personnage).
  String get answerLine => year.isEmpty ? answer : '$answer ($year)';
}

class ChoiceItem {
  final String id;
  final String question;
  final List<String> answers;
  final int correct;
  final bool family;
  final bool aRemplacer;

  /// « Le saviez-vous ? » (vide : pas de carte).
  final String anecdote;
  final String film;
  const ChoiceItem({
    required this.id,
    required this.question,
    required this.answers,
    required this.correct,
    required this.family,
    required this.aRemplacer,
    this.anecdote = '',
    this.film = '',
  });
}

class ThemeItem {
  final String id;
  final String title;

  /// Liste de référence, déjà mise en forme (« Top Gun (1986) »).
  final List<String> reference;
  final bool family;
  final bool aCompleter;
  final bool byActor;
  const ThemeItem({
    required this.id,
    required this.title,
    required this.reference,
    required this.family,
    required this.aCompleter,
    this.byActor = false,
  });
}

/// Toutes les questions d'une partie, tirées du contenu selon la
/// configuration (public, nombre d'équipes, langue, graine).
class PartyPlan {
  final List<PitchQuestion> pitches;
  final List<ChoiceItem> choices;
  final List<ThemeItem> themes;
  final List<PitchQuestion> finals;

  /// Fausses pubs humoristiques : une par transition entre deux manches (3),
  /// sans répétition. Vide : pas de page de pub (langue sans pubs écrites).
  final List<FakeAd> fakeAds;

  const PartyPlan(
      {required this.pitches, required this.choices, required this.themes, required this.finals, this.fakeAds = const []});

  /// Tirage déterministe : la même graine donne la même partie, sur tous
  /// les téléphones d'un salon (phase 2).
  factory PartyPlan.build(SoireeContent content, PartyConfig config) {
    final locale = config.locale;
    final teams = config.teamCount;
    // Une graine par manche : changer le contenu d'une manche ne change pas
    // le tirage des autres.
    math.Random rng(int salt) => math.Random(config.seed * 31 + salt);
    bool preferred(bool family) => family == config.family;

    // Un pitch écrit à part avec un nom rouge (Amis) n'a pas de vrai nom : en
    // Famille on ne le propose pas.
    bool allowedPitch(PitchRef r) => !(config.family && r.custom != null && !r.custom!.family);
    final pitchCount = PartyRules.pitchCount(teams);
    final ownPitches =
        _pick([for (final r in content.pitches) if (allowedPitch(r)) r], (p) => preferred(p.isFamily), pitchCount, rng(1));
    final pitchRefs = ownPitches.length >= pitchCount
        ? ownPitches
        : [
            ...ownPitches,
            ..._pick([for (final r in content.extraPitches) if (allowedPitch(r)) r], (p) => preferred(p.isFamily),
                pitchCount - ownPitches.length, rng(11)),
          ];
    final pitches = pitchRefs.map((r) => resolvePitch(r, locale: locale, realNames: config.family)).toList();
    // Manche 2 : 3 questions par équipe, sans répétition dans la soirée. En
    // Amis, les questions Amis d'abord, complétées par des questions Famille ;
    // en Famille, jamais de question Amis (la manche est alors plus courte si
    // le stock manque, arrondie à un nombre rond de questions par équipe).
    final choicePool = config.family ? content.choices.where((c) => c.family).toList() : content.choices;
    var chosen = _pickDistinctFilms(choicePool, (c) => preferred(c.family), PartyRules.choiceCount(teams), rng(2));
    final even = chosen.length - chosen.length % teams;
    if (even > 0) chosen = chosen.take(even).toList();
    final choices = chosen.map((c) => resolveChoice(c, locale, seed: config.seed)).toList();
    // Manche 3 : 3 thèmes par équipe, sans répétition dans la soirée. Les
    // thèmes du public d'abord (ceux de la soirée, puis le fonds commun : un
    // thème peut alors revenir d'une soirée à l'autre), puis, en Amis
    // seulement, les thèmes Famille. En Famille : jamais un thème Amis ni un
    // thème qui révèle une fin. Les thèmes dont la liste de référence est sûre
    // passent avant ceux qui restent à compléter.
    final themeCount = PartyRules.themeCount(teams);
    final ownIds = {for (final t in content.themes) t.id};
    final themePool = [
      for (final t in [...content.themes, ...content.extraThemes.where((t) => !ownIds.contains(t.id))])
        if (!(config.family && (t.adultsOnly || !t.family))) t,
    ];
    final pickedThemes = <PingPongTheme>[];
    void takeThemes(List<PingPongTheme> source, int salt) {
      final room = themeCount - pickedThemes.length;
      if (room <= 0) return;
      final complete = source.where((t) => !t.aCompleter).toList();
      final toComplete = source.where((t) => t.aCompleter).toList();
      pickedThemes.addAll([
        ..._pick(complete, (t) => preferred(t.family), room, rng(salt)),
        ..._pick(toComplete, (t) => preferred(t.family), math.max(0, room - complete.length), rng(salt + 1)),
      ].take(room));
    }

    bool isOwn(PingPongTheme t) => ownIds.contains(t.id);
    for (final wanted in [true, false]) {
      // « true » : le public choisi ; « false » : l'autre (Amis seulement).
      final group = [for (final t in themePool) if (preferred(t.family) == wanted) t];
      if (!wanted && config.family) break;
      takeThemes([for (final t in group) if (isOwn(t)) t], wanted ? 3 : 4);
      takeThemes([for (final t in group) if (!isOwn(t)) t], wanted ? 8 : 9);
    }
    final themes = (pickedThemes..shuffle(rng(10))).map((t) => resolveTheme(t, locale)).toList();
    // Finale aux dés (mode connecté) : le MJ choisit parmi 4 énigmes de la
    // semaine propres à la soirée et au public (Noël : NF-1 et NF-2) ; sans
    // énigme écrite pour la soirée, le premier pitch piégé.
    // Finale « Double twist » (un seul téléphone) : trois pitchs piégés.
    final dice = config.finale == FinaleKind.dice && content.finalEnigmas.isNotEmpty;
    final finals = dice
        ? ((content.finalEnigmas.any((e) => e.family == config.family)
                    ? content.finalEnigmas.where((e) => e.family == config.family).toList()
                    : List.of(content.finalEnigmas))
                  ..shuffle(rng(6)))
            .take(4)
            .map((e) => resolveFinalEnigma(e, locale))
            .toList()
        : _pick(content.finals, (p) => preferred(p.family), PartyRules.twistCount, rng(5))
            // Le twist reste pour la finale, même en famille : noms piégés.
            .map((r) => resolvePitch(r, locale: locale, realNames: false))
            .toList();
    // Fausses pubs : une par transition (3 entre les 4 manches), tirées avec
    // la graine, jamais deux fois la même ; en Famille, jamais une pub Amis.
    // Écrites en français : pas de page de pub pour les autres langues.
    final fakeAds = locale == 'fr' ? pickFakeAds(config.seed, family: config.family) : const <FakeAd>[];
    return PartyPlan(pitches: pitches, choices: choices, themes: themes, finals: finals, fakeAds: fakeAds);
  }

  /// Comme [_pick], mais deux questions sur le même film ne sont retenues
  /// ensemble que si le stock ne permet pas de faire autrement.
  static List<ChoiceQuestion> _pickDistinctFilms(
      List<ChoiceQuestion> pool, bool Function(ChoiceQuestion) isPreferred, int count, math.Random rng) {
    final first = pool.where(isPreferred).toList()..shuffle(rng);
    final rest = pool.where((e) => !isPreferred(e)).toList()..shuffle(rng);
    final ordered = [...first, ...rest];
    final picked = <ChoiceQuestion>[];
    final films = <String>{};
    for (final c in ordered) {
      if (picked.length >= count) break;
      if (c.film.isNotEmpty && films.contains(c.film)) continue;
      picked.add(c);
      films.add(c.film);
    }
    for (final c in ordered) {
      if (picked.length >= count) break;
      if (!picked.contains(c)) picked.add(c);
    }
    return picked..shuffle(rng);
  }

  /// [count] éléments : d'abord ceux qui conviennent au public choisi,
  /// puis les autres ; mélangés dans chaque groupe, puis dans la manche.
  static List<T> _pick<T>(List<T> pool, bool Function(T) isPreferred, int count, math.Random rng) {
    final first = pool.where(isPreferred).toList()..shuffle(rng);
    final rest = pool.where((e) => !isPreferred(e)).toList()..shuffle(rng);
    return [...first, ...rest].take(count).toList()..shuffle(rng);
  }
}

/// Les fausses pubs d'une partie : 3, déterministes (graine), sans
/// répétition, jamais une pub Amis en mode Famille ; en Amis, les pubs Amis
/// d'abord puis les pubs Famille (comme pour les questions).
List<FakeAd> pickFakeAds(int seed, {required bool family, List<FakeAd>? bank, int count = 3}) {
  final all = bank ?? kFakeAds;
  final pool = family ? all.where((a) => a.family).toList() : all;
  return PartyPlan._pick(pool, (a) => a.family == family, count, math.Random(seed * 31 + 21));
}

// ─── Résolution ───

/// L'énigme de la base désignée par [ref], ou null si elle n'existe plus
/// (un test vérifie que tout le contenu se résout).
Puzzle? findPuzzle(PitchRef ref) {
  for (final w in kWorlds) {
    if (w.number != ref.world) continue;
    for (final p in w.puzzles) {
      if (p.title == ref.title) return p;
    }
  }
  return null;
}

String _loc(String locale, String fr, String us) => locale == 'en' && us.isNotEmpty ? us : fr;

/// Pitch prêt à jouer. [realNames] : vrais noms (mode Famille, manches 1 à
/// 3) ; sinon les noms piégés de l'énigme, avec leur couleur.
PitchQuestion resolvePitch(PitchRef ref, {required String locale, required bool realNames}) {
  if (ref.custom != null) return _resolveCustomPitch(ref.custom!);
  final p = findPuzzle(ref);
  if (p == null) throw StateError('Énigme introuvable : monde ${ref.world}, ${ref.title}');
  final template = _loc(locale, p.pitchTemplate, p.pitchTemplateUs);
  final persons = {'p1': (p.p1, p.p1InitialColor), if (p.hasP2) 'p2': (p.p2, p.p2InitialColor)};

  String? redName, redActor, redFilm;
  final tokens = <PitchToken>[];
  final placeholder = RegExp(r'^(.*?)\{(p[12])\}(.*)$');
  for (final chunk in template.split(RegExp(r'\s+')).where((c) => c.isNotEmpty)) {
    final m = placeholder.firstMatch(chunk);
    final person = m == null ? null : persons[m.group(2)];
    if (m == null || person == null) {
      tokens.add(PitchToken(chunk));
      continue;
    }
    final (ref0, initial) = person;
    final color = realNames ? NameColor.green : initial;
    final name = realNames
        ? _loc(locale, ref0.real, ref0.realUs)
        : _loc(locale, ref0.displayFor(initial), ref0.displayFor(initial, 'en'));
    tokens.add(PitchToken(name, color: color, prefix: m.group(1)!, suffix: m.group(3)!));
    final film = _loc(locale, ref0.decoyFilm, ref0.decoyFilmUs);
    if (color == NameColor.red && redName == null && film.isNotEmpty) {
      redName = name;
      redActor = _loc(locale, ref0.actor, ref0.actorUs);
      redFilm = film;
    } else if (color == NameColor.violet && redName == null) {
      // Règle de la spec : rouge ou violet, c'est le nom de l'acteur qu'on
      // demande ; un nom violet n'a pas de film d'origine (pas de bonus).
      redName = name;
      redActor = _loc(locale, ref0.actor, ref0.actorUs);
    }
  }
  return PitchQuestion(
    id: 'W${ref.world}:${ref.title}',
    tokens: tokens,
    answer: _loc(locale, p.title, p.titleUs),
    year: p.year,
    family: ref.family,
    redName: redName,
    redActor: redActor,
    redFilm: redFilm,
    redIsTitle: redFilm != null && namesOverlap(redName ?? '', redFilm),
  );
}

/// Pitch écrit à part : le nom rouge (`**Max**`) devient un nom rouge avec
/// son film et son acteur pour le bonus ; sans `**`, un pitch sans nom
/// coloré (vrais noms).
PitchQuestion _resolveCustomPitch(CustomPitch c) {
  final tokens = <PitchToken>[];
  String? redName;
  final marked = RegExp(r'^(.*?)\*\*(.+?)\*\*(.*)$');
  for (final chunk in c.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) {
    final m = marked.firstMatch(chunk);
    if (m == null) {
      tokens.add(PitchToken(chunk));
    } else {
      redName ??= m.group(2)!;
      tokens.add(PitchToken(m.group(2)!, color: NameColor.red, prefix: m.group(1)!, suffix: m.group(3)!));
    }
  }
  final name = redName;
  final hasRed = name != null && c.redFilm.isNotEmpty;
  return PitchQuestion(
    id: 'C:${c.id}',
    tokens: tokens,
    answer: c.answer,
    year: c.year,
    family: c.family,
    redName: hasRed ? name : null,
    redActor: hasRed ? c.redActor : null,
    redFilm: hasRed ? c.redFilm : null,
    redIsTitle: hasRed && namesOverlap(name, c.redFilm),
  );
}

/// Ordre d'affichage des réponses d'une question : une permutation de
/// 0..n-1 qui ne dépend que de la graine de la partie et de l'id de la
/// question, avec un petit générateur maison (xorshift32 sur un hachage FNV
/// de l'id), identique sur tous les téléphones d'un salon, quelle que soit
/// la plateforme. Jamais un hasard local.
List<int> answerOrder(int seed, String id, int n) {
  var h = 0x811c9dc5 ^ (seed & 0xffffffff);
  for (final unit in id.codeUnits) {
    // h × 16777619 modulo 2^32, sans dépasser 2^53 (compatible web).
    h ^= unit;
    h = (((h & 0xff) << 24) + h * 0x193) & 0xffffffff;
  }
  var x = h == 0 ? 0x9e3779b9 : h;
  int next() {
    x ^= (x << 13) & 0xffffffff;
    x ^= x >> 17;
    x ^= (x << 5) & 0xffffffff;
    return x;
  }

  final order = List<int>.generate(n, (i) => i);
  for (var i = n - 1; i > 0; i--) {
    final j = next() % (i + 1);
    final tmp = order[i];
    order[i] = order[j];
    order[j] = tmp;
  }
  return order;
}

/// Question de la manche 2 prête à jouer. Les données donnent la bonne
/// réponse en premier (index [ChoiceQuestion.correct]) ; l'ordre affiché est
/// mélangé par [answerOrder], donc le même partout. [seed] absent : ordre
/// des données.
ChoiceItem resolveChoice(ChoiceQuestion c, String locale, {int? seed}) {
  final en = locale == 'en' && c.questionUs.isNotEmpty;
  final source = en ? c.answersUs : c.answers;
  final order = seed == null ? List<int>.generate(source.length, (i) => i) : answerOrder(seed, c.id, source.length);
  return ChoiceItem(
    id: c.id,
    question: en ? c.questionUs : c.question,
    answers: [for (final i in order) source[i]],
    correct: order.indexOf(c.correct),
    family: c.family,
    aRemplacer: c.aRemplacer,
    film: c.film,
    anecdote: en && c.anecdoteUs.isNotEmpty ? c.anecdoteUs : c.anecdote,
  );
}

ThemeItem resolveTheme(PingPongTheme t, String locale) => ThemeItem(
      id: t.id,
      title: _loc(locale, t.title, t.titleUs),
      reference: [
        for (final f in t.reference) f.year > 0 ? '${_loc(locale, f.fr, f.us)} (${f.year})' : _loc(locale, f.fr, f.us),
      ],
      family: t.family,
      aCompleter: t.aCompleter,
      byActor: t.byActor,
    );

/// Énigme de la finale aux dés, mise en forme comme un pitch (texte mot à
/// mot, sans nom coloré). Énigme de la base de PT : texte et réponse selon
/// la langue ; énigme écrite à part : texte français pour toutes les langues.
PitchQuestion resolveFinalEnigma(FinalEnigma e, String locale) {
  var id = e.id, answer = e.answer, text = e.text, year = e.year;
  if (e.baseSubject.isNotEmpty) {
    final base = kEnigmes.firstWhere((b) => b.sujet == e.baseSubject,
        orElse: () => throw StateError('Énigme introuvable : ${e.baseSubject}'));
    final en = locale == 'en' && base.sujetUs.isNotEmpty && base.texteUs.isNotEmpty;
    answer = en ? base.sujetUs : base.sujet;
    text = en ? base.texteUs : base.texte;
    year = base.anneeSortie ?? '';
  }
  return PitchQuestion(
    id: id,
    tokens: [for (final w in text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) PitchToken(w)],
    answer: answer,
    year: year,
    family: e.family,
    alsoAccepted: e.alsoAccepted,
  );
}

// ─── Suggestion de lecture (manche 2) ───

/// Façons de lire une question à voix haute : une SUGGESTION discrète, jamais
/// une obligation. (français, anglais)
const List<(String, String)> kReadingTips = [
  ('comme une bande-annonce de film catastrophe', 'like a disaster-movie trailer'),
  ('en chuchotant, comme un secret', 'in a whisper, like a secret'),
  ('comme un commentateur sportif en pleine finale', 'like a sports commentator in the middle of a final'),
  ('comme le présentateur du journal de 20 h', 'like the evening news anchor'),
  ('très lentement, avec beaucoup de suspense', 'very slowly, with lots of suspense'),
  ('le plus vite possible', 'as fast as you can'),
  ('avec une voix de robot', 'in a robot voice'),
  ('comme si tu annonçais un mariage', 'as if you were announcing a wedding'),
  ('comme un guide de musée', 'like a museum guide'),
  ('avec une voix de méchant de film', 'in a movie villain voice'),
  ('comme une publicité de parfum', 'like a perfume ad'),
  ('comme un professeur très sévère', 'like a very strict teacher'),
];

const (String, String) kQuebecReadingTip = ('avec l\'accent québécois (si tu oses)', 'with a Québécois accent (if you dare)');

/// Titre québécois : question qui parle du Québec.
bool isQuebecQuestion(String question) => question.contains('Québec') || question.contains('québécois');

/// Suggestion de lecture de la question [id] : toujours l'accent québécois
/// pour un titre québécois, sinon tirée de [kReadingTips] à partir de la
/// graine et de l'id (donc identique sur tous les téléphones).
String readingTip({required int seed, required String id, required String question, required String locale}) {
  final tip = isQuebecQuestion(question)
      ? kQuebecReadingTip
      : kReadingTips[answerOrder(seed, 'tip:$id', kReadingTips.length).first];
  return locale == 'en' ? tip.$2 : tip.$1;
}

// ─── Bonus du nom rouge ───

const Set<String> _bonusArticles = {'LE', 'LA', 'LES', 'L', 'UN', 'UNE', 'DES', 'THE', 'A', 'AN'};

String _normTitle(String s) => PartyRules.stripAccents(s)
    .split(RegExp(r'[^A-Z0-9]+'))
    .where((w) => w.isNotEmpty && !_bonusArticles.contains(w))
    .join(' ');

/// Le titre normalisé de [a] contient celui de [b], ou l'inverse (accents,
/// articles et casse ignorés) : « Joker » et « Joker », « Sherlock Holmes »
/// et « Sherlock Holmes : Jeu d'ombres », mais pas « Max » et « Maximum ».
bool namesOverlap(String a, String b) {
  final x = _normTitle(a), y = _normTitle(b);
  if (x.isEmpty || y.isEmpty) return false;
  return ' $x '.contains(' $y ') || ' $y '.contains(' $x ');
}

import 'dart:math' as math;

import '../data/puzzles_data.dart';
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
  const PitchRef(this.world, this.title, {required this.family});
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

  /// Question provisoire, à remplacer par le contenu écrit et sourcé à part
  /// (titres québécois, traductions étrangères, faits incongrus).
  final bool aRemplacer;

  /// D'où vient la question (source vérifiable), pour la relecture.
  final String source;

  const ChoiceQuestion({
    required this.id,
    required this.question,
    required this.questionUs,
    required this.answers,
    required this.answersUs,
    required this.correct,
    required this.family,
    required this.source,
    this.aRemplacer = false,
  });
}

/// Un film d'une liste de référence du ping-pong.
class RefFilm {
  final String fr;
  final String us;
  final int year;
  const RefFilm(this.fr, this.us, this.year);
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

  const PingPongTheme({
    required this.id,
    required this.title,
    required this.titleUs,
    required this.family,
    required this.reference,
    required this.source,
    this.aCompleter = false,
  });
}

/// Une soirée complète.
class SoireeContent {
  final String id;

  /// Manche 1 (« Le Pitch »).
  final List<PitchRef> pitches;

  /// Manche 2 (« Choix absurde »).
  final List<ChoiceQuestion> choices;

  /// Manche 3 (« Ping-pong »).
  final List<PingPongTheme> themes;

  /// Finale : pitchs piégés (nom rouge et film d'où il vient).
  final List<PitchRef> finals;

  const SoireeContent({
    required this.id,
    required this.pitches,
    required this.choices,
    required this.themes,
    required this.finals,
  });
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
    this.redName,
    this.redActor,
    this.redFilm,
  });

  /// Manche 1 : bonus possible (+1) si l'équipe donne le film du nom rouge.
  bool get hasBonus => redFilm != null;

  String get text => tokens.map((t) => t.display).join(' ');
}

class ChoiceItem {
  final String id;
  final String question;
  final List<String> answers;
  final int correct;
  final bool family;
  final bool aRemplacer;
  const ChoiceItem({
    required this.id,
    required this.question,
    required this.answers,
    required this.correct,
    required this.family,
    required this.aRemplacer,
  });
}

class ThemeItem {
  final String id;
  final String title;

  /// Liste de référence, déjà mise en forme (« Top Gun (1986) »).
  final List<String> reference;
  final bool family;
  final bool aCompleter;
  const ThemeItem({
    required this.id,
    required this.title,
    required this.reference,
    required this.family,
    required this.aCompleter,
  });
}

/// Toutes les questions d'une partie, tirées du contenu selon la
/// configuration (public, nombre d'équipes, langue, graine).
class PartyPlan {
  final List<PitchQuestion> pitches;
  final List<ChoiceItem> choices;
  final List<ThemeItem> themes;
  final List<PitchQuestion> finals;

  const PartyPlan({required this.pitches, required this.choices, required this.themes, required this.finals});

  /// Tirage déterministe : la même graine donne la même partie, sur tous
  /// les téléphones d'un salon (phase 2).
  factory PartyPlan.build(SoireeContent content, PartyConfig config) {
    final locale = config.locale;
    final teams = config.teamCount;
    // Une graine par manche : changer le contenu d'une manche ne change pas
    // le tirage des autres.
    math.Random rng(int salt) => math.Random(config.seed * 31 + salt);
    bool preferred(bool family) => family == config.family;

    final pitches = _pick(content.pitches, (p) => preferred(p.family), PartyRules.pitchCount(teams), rng(1))
        .map((r) => resolvePitch(r, locale: locale, realNames: config.family))
        .toList();
    final choices = _pick(content.choices, (c) => preferred(c.family), PartyRules.choiceCount(teams), rng(2))
        .map((c) => resolveChoice(c, locale))
        .toList();
    // Les thèmes dont la liste de référence est sûre passent avant ceux
    // qui restent à compléter.
    final complete = content.themes.where((t) => !t.aCompleter).toList();
    final toComplete = content.themes.where((t) => t.aCompleter).toList();
    final themeCount = PartyRules.themeCount(teams);
    final themes = [
      ..._pick(complete, (t) => preferred(t.family), themeCount, rng(3)),
      ..._pick(toComplete, (t) => preferred(t.family), math.max(0, themeCount - complete.length), rng(4)),
    ].take(themeCount).map((t) => resolveTheme(t, locale)).toList();
    final finals = _pick(content.finals, (p) => preferred(p.family), PartyRules.twistCount, rng(5))
        // Le twist reste pour la finale, même en famille : noms piégés.
        .map((r) => resolvePitch(r, locale: locale, realNames: false))
        .toList();
    return PartyPlan(pitches: pitches, choices: choices, themes: themes, finals: finals);
  }

  /// [count] éléments : d'abord ceux qui conviennent au public choisi,
  /// puis les autres ; mélangés dans chaque groupe, puis dans la manche.
  static List<T> _pick<T>(List<T> pool, bool Function(T) isPreferred, int count, math.Random rng) {
    final first = pool.where(isPreferred).toList()..shuffle(rng);
    final rest = pool.where((e) => !isPreferred(e)).toList()..shuffle(rng);
    return [...first, ...rest].take(count).toList()..shuffle(rng);
  }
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
  );
}

ChoiceItem resolveChoice(ChoiceQuestion c, String locale) {
  final en = locale == 'en' && c.questionUs.isNotEmpty;
  return ChoiceItem(
    id: c.id,
    question: en ? c.questionUs : c.question,
    answers: en ? c.answersUs : c.answers,
    correct: c.correct,
    family: c.family,
    aRemplacer: c.aRemplacer,
  );
}

ThemeItem resolveTheme(PingPongTheme t, String locale) => ThemeItem(
      id: t.id,
      title: _loc(locale, t.title, t.titleUs),
      reference: [for (final f in t.reference) '${_loc(locale, f.fr, f.us)} (${f.year})'],
      family: t.family,
      aCompleter: t.aCompleter,
    );

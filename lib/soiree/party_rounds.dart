import 'dart:math' as math;

import 'party_actions.dart';
import 'party_content.dart';
import 'party_rules.dart';

/// Ajoute [points] au score de l'équipe [team].
typedef PartyAward = void Function(int team, int points);

/// Une manche du mode Soirée. Elle ne change d'état qu'en appliquant des
/// actions (horodatées sur l'horloge commune), jamais d'elle-même : son
/// état se recalcule à l'identique sur tous les téléphones.
abstract class PartyRound {
  PartyRound(this.teamCount);

  final int teamCount;

  /// 1, 2, 3, ou 4 pour la finale.
  int get number;

  int? startedAtMs;
  int? finishedAtMs;
  bool get finished => finishedAtMs != null;

  /// Nombre de questions (ou de thèmes) de la manche, et la question en
  /// cours (de 0 à [length] - 1).
  int get length;
  int index = 0;

  void start(int atMs) {
    startedAtMs = atMs;
    index = 0;
    if (length == 0) {
      finishedAtMs = atMs;
    } else {
      startQuestion(atMs);
    }
  }

  void startQuestion(int atMs);

  /// La question en cours est résolue : on peut passer à la suivante.
  bool get resolved;

  /// Applique [action] ; renvoie vrai si l'état a changé.
  bool apply(PartyAction action, PartyAward award) {
    if (finished || startedAtMs == null) return false;
    if (action is NextAction) {
      if (!resolved) return false;
      if (index + 1 >= length) {
        finishedAtMs = action.atMs;
      } else {
        index++;
        startQuestion(action.atMs);
      }
      return true;
    }
    return applyInQuestion(action, award);
  }

  bool applyInQuestion(PartyAction action, PartyAward award);

  bool validTeam(int team) => team >= 0 && team < teamCount;

  /// Pause du MJ : décale tous les repères de temps de [d] ms à la reprise.
  void shift(int d) {}
}

// ─────────────────────────────────────────────────────────────────────────
// Manche 1 : Le Pitch
// ─────────────────────────────────────────────────────────────────────────

class PitchResult {
  /// Équipe qui a trouvé, ou null si personne.
  final int? team;
  final int points;
  final bool bonus;
  const PitchResult({required this.team, required this.points, required this.bonus});
  const PitchResult.nobody()
      : team = null,
        points = 0,
        bonus = false;
}

/// Le pitch s'affiche mot à mot ; la première équipe qui buzze répond, puis
/// on valide. 3, 2 ou 1 point selon le moment du buzz, +1 si l'équipe donne
/// aussi le film du nom rouge. En cas d'erreur, l'équipe est bloquée sur
/// cette question et la main passe : le pitch reprend là où il s'était
/// arrêté.
class PitchRound extends PartyRound {
  PitchRound(super.teamCount, this.questions, {this.wordMs = PartyRules.pitchWordMs, this.requireResume = false});

  final List<PitchQuestion> questions;
  final int wordMs;

  /// Mode connecté : après un « Faux », le pitch reste arrêté jusqu'à ce que
  /// le MJ (ou celui qui valide) appuie sur « Reprendre ». Aucun chrono de
  /// réponse : c'est le MJ qui dit Juste ou Faux.
  final bool requireResume;

  @override
  int get number => 1;
  @override
  int get length => questions.length;

  PitchQuestion get current => questions[index];
  int get totalWords => current.tokens.length;

  int _revealStartMs = 0;
  int? _buzzWords;
  int _frozenWords = 1;

  /// Équipe qui a buzzé et doit répondre, en attente de validation.
  int? buzzTeam;

  /// Après un Faux : le pitch attend « Reprendre ».
  bool awaitingResume = false;

  /// Dernière équipe qui s'est trompée (elle ne peut pas relancer la
  /// reprise toute seule).
  int? lastWrongTeam;

  /// Équipes qui se sont trompées sur ce pitch.
  final Set<int> locked = {};
  PitchResult? result;

  @override
  bool get resolved => result != null;

  @override
  void shift(int d) => _revealStartMs += d;

  @override
  void startQuestion(int atMs) {
    _revealStartMs = atMs;
    _buzzWords = null;
    buzzTeam = null;
    awaitingResume = false;
    lastWrongTeam = null;
    locked.clear();
    result = null;
  }

  /// Mots visibles à l'instant [ms] de l'horloge commune.
  int wordsShownAt(int ms) {
    if (result != null) return totalWords;
    if (_buzzWords != null) return _buzzWords!;
    if (awaitingResume) return _frozenWords;
    return (1 + (ms - _revealStartMs) ~/ wordMs).clamp(1, totalWords);
  }

  /// Points en jeu si une équipe buzzait à l'instant [ms].
  int pointsAt(int ms) => PartyRules.pitchPoints(wordsShownAt(ms), totalWords);

  /// Points de l'équipe qui a buzzé, si elle a juste (hors bonus).
  int? get pointsAtBuzz => _buzzWords == null ? null : PartyRules.pitchPoints(_buzzWords!, totalWords);

  bool canBuzz(int team) =>
      result == null && buzzTeam == null && !awaitingResume && validTeam(team) && !locked.contains(team);

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    switch (action) {
      case BuzzAction(:final team, :final atMs):
        if (!canBuzz(team)) return false;
        _buzzWords = wordsShownAt(atMs);
        buzzTeam = team;
        return true;
      case JudgeAction(:final correct, :final bonus, :final atMs):
        final team = buzzTeam;
        if (team == null || result != null) return false;
        if (correct) {
          final base = PartyRules.pitchPoints(_buzzWords!, totalWords);
          final extra = bonus && current.hasBonus ? PartyRules.pitchBonusPoints : 0;
          award(team, base + extra);
          result = PitchResult(team: team, points: base + extra, bonus: extra > 0);
        } else {
          locked.add(team);
          lastWrongTeam = team;
          final shown = _buzzWords!;
          buzzTeam = null;
          _buzzWords = null;
          if (locked.length >= teamCount) {
            result = const PitchResult.nobody();
          } else if (requireResume) {
            // Le pitch reste arrêté jusqu'à « Reprendre ».
            _frozenWords = shown;
            awaitingResume = true;
          } else {
            // Le pitch reprend là où il s'était arrêté.
            _revealStartMs = atMs - (shown - 1) * wordMs;
          }
        }
        return true;
      case GmReadyAction(:final atMs):
        // « Reprendre » après un Faux.
        if (!awaitingResume || result != null) return false;
        awaitingResume = false;
        _revealStartMs = atMs - (_frozenWords - 1) * wordMs;
        return true;
      case SkipAction():
        if (result != null) return false;
        buzzTeam = null;
        _buzzWords = null;
        awaitingResume = false;
        result = const PitchResult.nobody();
        return true;
      default:
        return false;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Manche 2 : Choix absurde
// ─────────────────────────────────────────────────────────────────────────

enum ChoiceStep { reading, answering, revealed }

/// Une question par équipe à tour de rôle. Le lecteur (MJ dédié, ou un
/// joueur d'une autre équipe) voit la question, les réponses et la bonne
/// réponse ; l'équipe interrogée ne voit que A, B, C et D. 2 points par
/// bonne réponse.
class ChoiceRound extends PartyRound {
  ChoiceRound(super.teamCount, this.questions, {required this.dedicatedGm, this.adTeamSizes = const []});

  final List<ChoiceItem> questions;
  final bool dedicatedGm;

  /// Joueurs par équipe quand les pubs de la manche 2 sont actives (vide :
  /// pas de pub, comme à un seul téléphone). À chaque question, les joueurs
  /// des équipes NON interrogées voient une pub ; le MJ ne peut lire la
  /// question qu'une fois qu'ils ont tous signalé « pub terminée » (action
  /// `adDone`), ou après 45 s.
  final List<int> adTeamSizes;
  bool get adsEnabled => adTeamSizes.isNotEmpty;
  final Set<String> adDoneBy = {};
  int adStartMs = 0;

  /// Joueurs qui doivent voir (et fermer) une pub pour la question en cours.
  int get adExpected => adsEnabled ? [for (var t = 0; t < teamCount; t++) if (t != targetTeam) adTeamSizes[t]].fold(0, (a, b) => a + b) : 0;

  /// Joueurs dont la pub n'est pas encore terminée.
  int get adPending => math.max(0, adExpected - adDoneBy.length);

  /// Le MJ attend-il encore des pubs à [now] ? (jamais plus de 45 s)
  bool adBlocking(int now) =>
      adsEnabled && step == ChoiceStep.reading && adPending > 0 && now < adStartMs + PartyRules.partyAdTimeoutMs;

  @override
  void shift(int d) => adStartMs += d;

  @override
  int get number => 2;
  @override
  int get length => questions.length;

  ChoiceItem get current => questions[index];
  ChoiceStep step = ChoiceStep.reading;

  /// Réponse choisie (0 = A … 3 = D), null si la question a été passée.
  int? chosen;

  int get targetTeam => PartyRules.targetTeam(index, teamCount);

  /// Équipe du lecteur, ou null quand c'est le MJ dédié.
  int? get readerTeam => dedicatedGm ? null : PartyRules.readerTeam(index, teamCount);

  bool get answeredRight => chosen != null && chosen == current.correct;

  @override
  bool get resolved => step == ChoiceStep.revealed;

  @override
  void startQuestion(int atMs) {
    step = ChoiceStep.reading;
    chosen = null;
    adDoneBy.clear();
    adStartMs = atMs;
  }

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    switch (action) {
      case AdDoneAction(:final team, :final by):
        if (!adsEnabled || step != ChoiceStep.reading || team == targetTeam || !validTeam(team)) return false;
        return adDoneBy.add(by);
      case GmReadyAction():
        if (step != ChoiceStep.reading) return false;
        step = ChoiceStep.answering;
        return true;
      case ChooseAction(:final team, :final choice):
        if (step == ChoiceStep.revealed || team != targetTeam) return false;
        if (choice < 0 || choice >= current.answers.length) return false;
        chosen = choice;
        step = ChoiceStep.revealed;
        if (answeredRight) award(team, PartyRules.choicePoints);
        return true;
      case SkipAction():
        if (step == ChoiceStep.revealed) return false;
        chosen = null;
        step = ChoiceStep.revealed;
        return true;
      default:
        return false;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Manche 3 : Ping-pong
// ─────────────────────────────────────────────────────────────────────────

/// Un thème ; chaque équipe a 10 s à son tour pour citer un film, sans
/// répétition, validé ✓ ou ✗. Une équipe qui sèche (✗ ou temps écoulé)
/// sort du thème. Quand il ne reste qu'une équipe en jeu, le thème
/// s'arrête et le point (3) va à la DERNIÈRE équipe qui a bien répondu.
/// Si personne n'a encore bien répondu, la dernière équipe en jeu tente sa
/// chance. Le MJ peut aussi arrêter le thème (liste épuisée) : même règle.
class PingPongRound extends PartyRound {
  PingPongRound(super.teamCount, this.themes, {this.turnMs = PartyRules.pingPongTurnMs, this.announce = false});

  final List<ThemeItem> themes;
  final int turnMs;

  /// Mode connecté : chaque thème s'ouvre sur un écran d'annonce, et le
  /// premier chrono ne part qu'au « Commencer » du MJ (ou de l'hôte).
  final bool announce;

  /// Écran d'annonce du thème en cours : rien ne tourne encore.
  bool awaitingStart = false;


  @override
  int get number => 3;
  @override
  int get length => themes.length;

  ThemeItem get current => themes[index];

  /// Équipe dont c'est le tour.
  int currentTeam = 0;
  int turnStartMs = 0;

  /// Équipes sorties du thème.
  final Set<int> out = {};
  int? lastCorrect;

  /// Bonnes réponses données sur ce thème.
  int answers = 0;
  bool themeOver = false;
  int? winner;

  /// Chaque thème est ouvert par une équipe différente.
  int get starter => index % teamCount;
  int get activeCount => teamCount - out.length;
  bool isIn(int team) => !out.contains(team);

  int remainingMs(int now) => awaitingStart ? turnMs : math.max(0, turnStartMs + turnMs - now);

  @override
  void shift(int d) => turnStartMs += d;

  @override
  bool get resolved => themeOver;

  @override
  void startQuestion(int atMs) {
    out.clear();
    eliminated.clear();
    themeScores = const [];
    themeRanking = const [];
    currentTeam = starter;
    turnStartMs = atMs;
    lastCorrect = null;
    answers = 0;
    themeOver = false;
    winner = null;
    awaitingStart = announce;

  }

  int _nextActive(int from) {
    for (var i = 1; i <= teamCount; i++) {
      final t = (from + i) % teamCount;
      if (!out.contains(t)) return t;
    }
    return from;
  }

  /// Équipes éliminées du thème, dans l'ordre (temps écoulé, film répété ou
  /// jugé faux par le MJ).
  final List<int> eliminated = [];

  /// Points de chaque équipe sur ce thème, une fois le thème fini : la
  /// dernière équipe en jeu gagne 3 points ; parmi les éliminées, la 1re
  /// éliminée gagne 0, la 2e 1, la 3e 2 (À 3 équipes : 0, 1 et 3 ; à 4 : 0, 1,
  /// 2 et 3 ; à 2 : 0 et 3).
  List<int> themeScores = const [];

  /// Classement du thème : la gagnante, puis les éliminées de la dernière
  /// à la première.
  List<int> themeRanking = const [];

  void _endTheme(PartyAward award) {
    themeOver = true;
    winner = lastCorrect;
    final scores = List.filled(teamCount, 0);
    if (winner != null) scores[winner!] = PartyRules.themePoints;
    // Un thème arrêté par le MJ : les équipes encore en jeu ne marquent rien.
    final stillIn = [for (var t = 0; t < teamCount; t++) if (!out.contains(t) && t != winner) t];
    final order = [...eliminated];
    var rank = 0;
    for (final t in order) {
      if (t == winner) continue;
      scores[t] = rank;
      rank++;
    }
    themeScores = scores;
    themeRanking = [if (winner != null) winner!, ...stillIn, ...order.reversed.where((t) => t != winner)];
    for (var t = 0; t < teamCount; t++) {
      if (scores[t] > 0) award(t, scores[t]);
    }
  }

  void _fail(int atMs, PartyAward award) {
    if (out.add(currentTeam)) eliminated.add(currentTeam);
    if (activeCount == 0 || (activeCount == 1 && lastCorrect != null)) {
      _endTheme(award);
    } else {
      currentTeam = _nextActive(currentTeam);
      turnStartMs = atMs;
    }
  }

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    if (themeOver) return false;
    if (awaitingStart) {
      // Écran d'annonce : seul « Commencer » lance le premier chrono.
      if (action is GmReadyAction) {
        awaitingStart = false;
        turnStartMs = action.atMs;
        return true;
      }
      return false;
    }
    switch (action) {
      case JudgeAction(:final correct, :final atMs):
        if (correct) {
          lastCorrect = currentTeam;
          answers++;
          if (activeCount <= 1) {
            _endTheme(award);
          } else {
            currentTeam = _nextActive(currentTeam);
            turnStartMs = atMs;
          }
        } else {
          _fail(atMs, award);
        }
        return true;
      case TurnTimeoutAction(:final team, :final atMs):
        if (team != currentTeam || atMs < turnStartMs + turnMs) return false;
        _fail(atMs, award);
        return true;
      case SkipAction():
        _endTheme(award);
        return true;
      default:
        return false;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Finale « Double twist » (un seul téléphone)
// ─────────────────────────────────────────────────────────────────────────

enum TwistStep { title, twist, done }

/// Pitchs piégés et plus durs, affichés en entier. Les équipes buzzent pour
/// le titre (5 points). L'équipe qui l'a trouvé tente ensuite le twist :
/// l'acteur caché derrière le nom rouge, ou le film d'où vient ce nom
/// (5 points). Mauvaise réponse : l'équipe est bloquée et la main passe.
class TwistFinal extends PartyRound {
  TwistFinal(super.teamCount, this.questions);

  final List<PitchQuestion> questions;

  @override
  int get number => 4;
  @override
  int get length => questions.length;

  PitchQuestion get current => questions[index];
  TwistStep step = TwistStep.title;
  int? buzzTeam;
  final Set<int> locked = {};
  int? titleTeam;
  int? twistTeam;

  @override
  bool get resolved => step == TwistStep.done;

  bool canBuzz(int team) => step != TwistStep.done && buzzTeam == null && validTeam(team) && !locked.contains(team);

  @override
  void startQuestion(int atMs) {
    step = TwistStep.title;
    buzzTeam = null;
    locked.clear();
    titleTeam = null;
    twistTeam = null;
  }

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    switch (action) {
      case BuzzAction(:final team):
        if (!canBuzz(team)) return false;
        buzzTeam = team;
        return true;
      case JudgeAction(:final correct):
        final team = buzzTeam;
        if (team == null || step == TwistStep.done) return false;
        if (correct && step == TwistStep.title) {
          award(team, PartyRules.twistTitlePoints);
          titleTeam = team;
          step = TwistStep.twist;
          locked.clear();
          // L'équipe qui a trouvé le titre a la main pour le twist.
          buzzTeam = team;
        } else if (correct) {
          award(team, PartyRules.twistNamePoints);
          twistTeam = team;
          step = TwistStep.done;
          buzzTeam = null;
        } else {
          locked.add(team);
          buzzTeam = null;
          if (locked.length >= teamCount) step = TwistStep.done;
        }
        return true;
      case SkipAction():
        if (step == TwistStep.done) return false;
        buzzTeam = null;
        step = TwistStep.done;
        return true;
      default:
        return false;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Finale aux dés (mode connecté)
// ─────────────────────────────────────────────────────────────────────────

enum DiceStep { picking, rolling, racing, won }

/// Un seul lancer de 2 dés pour toute la table (le MJ, ou l'hôte) : le total
/// (2 à 12) vaut pour toutes les équipes. Ce qui se révèle, c'est le PITCH
/// (une énigme de la semaine), caractère par caractère, jamais le titre.
/// Au départ, chaque équipe voit déjà « son score × le total » caractères
/// (plafonné à PartyRules.dicePitchCapRatio du pitch), puis un caractère de
/// plus par seconde pour tout le monde. Quand tout le pitch est affiché
/// pour toutes les équipes sans que personne ait trouvé, les lettres du
/// titre se révèlent une par une, toutes les 3 s, pour tous (dernier
/// indice ; espaces et ponctuation montrés d'office).
///
/// La réponse se donne À VOIX HAUTE : une équipe qui a trouvé appuie sur
/// « On a trouvé ! » (un buzz). La révélation s'arrête pour tous ; le MJ (ou
/// celui qui valide) dit Juste (l'équipe gagne la partie, quel que soit son
/// score) ou Faux (la révélation reprend). Chacun son tour : une équipe qui
/// vient de se tromper ne peut plus buzzer tant qu'une autre équipe n'a pas
/// proposé.
///
/// « PAUSE 10 s » (décision de Damien, 21/11) : une fois dans la finale,
/// chaque équipe peut arrêter la révélation pendant 10 s, pour tout le
/// monde. L'équipe qui la met garde son écran figé tel quel ; les autres
/// voient la page drôle. Jamais deux pauses en même temps, ni pendant un
/// buzz. Tout se calcule sur l'horodatage (horloge commune).
class DiceFinal extends PartyRound {
  /// [candidates] : les énigmes proposées au MJ (4 ; Noël : 2). Avec une seule
  /// énigme, elle est choisie d'office ; sinon le MJ choisit avant le lancer
  /// (action `choose`, passée par le journal).
  DiceFinal(super.teamCount, {required this.candidates, required this.seed, required this.scores});

  final List<PitchQuestion> candidates;
  final int seed;

  /// Énigme choisie (index dans [candidates]), null tant que le MJ n'a pas
  /// choisi.
  int? picked;

  /// Titre à trouver (vide tant que le film n'est pas choisi).
  String answer = '';

  /// Pitch de l'énigme, révélé caractère par caractère.
  String clue = '';
  int clueLength = 0;
  List<int> revealOrder = const [];
  int letterCount = 0;

  void _pick(int i) {
    picked = i;
    final q = candidates[i];
    answer = q.answer;
    clue = q.text;
    clueLength = PartyRules.charCount(clue);
    revealOrder = PartyRules.revealOrder(answer, seed);
    letterCount = PartyRules.letterCount(answer);
    step = DiceStep.rolling;
  }

  /// Scores de la partie au moment du lancer.
  final List<int> Function() scores;

  @override
  int get number => 4;
  @override
  int get length => 1;

  DiceStep step = DiceStep.picking;

  /// Le lancer commun, null tant que personne n'a lancé.
  (int, int)? roll;
  int get diceTotal => roll == null ? 0 : roll!.$1 + roll!.$2;
  List<int> headStarts = const [];
  int raceStartMs = 0;
  int? winner;

  /// Équipe qui a buzzé et répond à voix haute, en attente du Juste / Faux.
  int? buzzTeam;

  /// Dernière équipe qui s'est trompée : elle ne buzze plus tant qu'une
  /// autre équipe n'a pas proposé.
  int? lastWrongTeam;

  /// Nombre de réponses fausses (change la clé du buzzer).
  int wrongCount = 0;

  /// Arrêts de la révélation pendant un buzz : début et fin (null : en cours).
  final List<({int start, int? end})> holds = [];

  /// Pauses de la finale, dans l'ordre : une par équipe au plus.
  final List<({int team, int startMs})> pauses = [];

  @override
  bool get resolved => step == DiceStep.won;

  @override
  void startQuestion(int atMs) {
    step = DiceStep.picking;
    picked = null;
    answer = '';
    clue = '';
    clueLength = 0;
    letterCount = 0;
    revealOrder = const [];
    if (candidates.length == 1) _pick(0);
    roll = null;
    headStarts = const [];
    winner = null;
    buzzTeam = null;
    lastWrongTeam = null;
    wrongCount = 0;
    holds.clear();
    pauses.clear();
  }

  @override
  void shift(int d) {
    raceStartMs += d;
    for (var i = 0; i < pauses.length; i++) {
      pauses[i] = (team: pauses[i].team, startMs: pauses[i].startMs + d);
    }
    for (var i = 0; i < holds.length; i++) {
      holds[i] = (start: holds[i].start + d, end: holds[i].end == null ? null : holds[i].end! + d);
    }
  }

  /// Temps de course écoulé à [now], pauses et buzz déduits.
  int raceElapsedMs(int now) {
    var elapsed = math.max(0, now - raceStartMs);
    void cut(int from, int to) {
      final start = math.max(from, raceStartMs);
      final end = math.min(to, now);
      if (end > start) elapsed -= end - start;
    }

    for (final p in pauses) {
      cut(p.startMs, p.startMs + PartyRules.dicePauseMs);
    }
    for (final h in holds) {
      cut(h.start, h.end ?? now);
    }
    return math.max(0, elapsed);
  }

  /// Caractères du pitch révélés à l'équipe [team] à l'instant [now]
  /// (avance + un par seconde de course, hors pauses et buzz).
  int revealedFor(int team, int now) {
    if (step == DiceStep.rolling || headStarts.isEmpty) return 0;
    if (step == DiceStep.won) return clueLength;
    final elapsed = raceElapsedMs(now) ~/ PartyRules.diceRevealEveryMs;
    return math.min(clueLength, headStarts[team] + elapsed);
  }

  /// Le pitch tel que l'équipe [team] le voit : ses premiers caractères.
  String pitchFor(int team, int now) => PartyRules.prefix(clue, revealedFor(team, now));

  /// Temps de course (hors pauses) à partir duquel le pitch est entièrement
  /// affiché à toutes les équipes : la moins avancée l'atteint en dernier.
  int get pitchCompleteAfterMs {
    if (headStarts.isEmpty) return 0;
    final slowest = headStarts.reduce(math.min);
    return math.max(0, clueLength - slowest) * PartyRules.diceRevealEveryMs;
  }

  /// Lettres du titre révélées (pour tous) : aucune tant que le pitch n'est
  /// pas affiché en entier pour toutes les équipes, puis une toutes les 3 s.
  int titleLettersAt(int now) {
    if (step == DiceStep.rolling || headStarts.isEmpty) return 0;
    if (step == DiceStep.won) return letterCount;
    final since = raceElapsedMs(now) - pitchCompleteAfterMs;
    if (since < 0) return 0;
    return math.min(letterCount, since ~/ PartyRules.diceTitleLetterEveryMs);
  }

  /// Le titre à trouver tel que les équipes le voient : des « _ » (jamais de
  /// lettre avant le dernier indice).
  String titleMask(int now) => PartyRules.mask(answer, revealOrder, titleLettersAt(now));

  /// L'équipe [team] peut-elle buzzer à [now] ? Course commencée, personne
  /// ne répond, pas de pause en cours, et pas deux fois de suite.
  bool canBuzz(int team, int now) =>
      step == DiceStep.racing &&
      validTeam(team) &&
      now >= raceStartMs &&
      buzzTeam == null &&
      team != lastWrongTeam &&
      pauseAt(now) == null;

  /// La pause en cours à l'instant [now], ou null.
  ({int team, int startMs})? pauseAt(int now) {
    if (step != DiceStep.racing) return null;
    for (final p in pauses) {
      if (now >= p.startMs && now < p.startMs + PartyRules.dicePauseMs) return p;
    }
    return null;
  }

  /// Millisecondes de pause restantes à [now] (0 sans pause).
  int pauseRemainingMs(int now) {
    final p = pauseAt(now);
    return p == null ? 0 : p.startMs + PartyRules.dicePauseMs - now;
  }

  bool hasPaused(int team) => pauses.any((p) => p.team == team);

  /// Une pause qui commencerait à [atMs] chevaucherait-elle une autre ?
  bool _overlapsPause(int atMs) => pauses.any((p) => (atMs - p.startMs).abs() < PartyRules.dicePauseMs);

  /// L'équipe [team] peut-elle mettre pause à [now] ? Pendant la course
  /// (après le compte à rebours), une seule fois, jamais pendant la pause
  /// d'une autre équipe ni pendant un buzz.
  bool canPause(int team, int now) =>
      step == DiceStep.racing &&
      validTeam(team) &&
      now >= raceStartMs &&
      buzzTeam == null &&
      !hasPaused(team) &&
      !_overlapsPause(now);

  /// La page drôle (plein écran) pour l'équipe [team] : une autre équipe a
  /// mis pause. L'équipe qui a mis pause garde son écran figé.
  bool hiddenFor(int team, int now) {
    final p = pauseAt(now);
    return p != null && p.team != team;
  }

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    switch (action) {
      case ChooseAction(:final choice):
        // Le MJ choisit le film avant le lancer.
        if (step != DiceStep.picking || choice < 0 || choice >= candidates.length) return false;
        _pick(choice);
        return true;
      case RollDiceAction(:final d1, :final d2, :final atMs):
        if (step != DiceStep.rolling || roll != null) return false;
        if (!PartyRules.isDieValue(d1) || !PartyRules.isDieValue(d2)) return false;
        roll = (d1, d2);
        final s = scores();
        headStarts = [
          for (var t = 0; t < teamCount; t++)
            PartyRules.headStartChars(score: s[t], diceTotal: d1 + d2, charCount: clueLength),
        ];
        raceStartMs = atMs + PartyRules.diceCountdownMs;
        step = DiceStep.racing;
        return true;
      case BuzzAction(:final team, :final atMs):
        if (!canBuzz(team, atMs)) return false;
        buzzTeam = team;
        holds.add((start: atMs, end: null));
        return true;
      case JudgeAction(:final correct, :final atMs):
        final team = buzzTeam;
        if (team == null || step != DiceStep.racing) return false;
        holds[holds.length - 1] = (start: holds.last.start, end: atMs);
        buzzTeam = null;
        if (correct) {
          winner = team;
          step = DiceStep.won;
        } else {
          lastWrongTeam = team;
          wrongCount++;
        }
        return true;
      case PauseAction(:final team, :final atMs):
        if (!canPause(team, atMs)) return false;
        pauses.add((team: team, startMs: atMs));
        return true;
      case SkipAction(:final atMs):
        if (step == DiceStep.won) return false;
        if (buzzTeam != null) holds[holds.length - 1] = (start: holds.last.start, end: atMs);
        buzzTeam = null;
        step = DiceStep.won;
        return true;
      default:
        return false;
    }
  }
}

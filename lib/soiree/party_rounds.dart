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
  PitchRound(super.teamCount, this.questions,
      {this.wordMs = PartyRules.pitchWordMs, this.answerMs = PartyRules.pitchAnswerMs});

  final List<PitchQuestion> questions;
  final int wordMs;

  /// Temps de réponse après un buzz (10 s) ; la main passe ensuite.
  final int answerMs;

  @override
  int get number => 1;
  @override
  int get length => questions.length;

  PitchQuestion get current => questions[index];
  int get totalWords => current.tokens.length;

  int _revealStartMs = 0;
  int? _buzzWords;

  /// Équipe qui a buzzé et doit répondre, en attente de validation.
  int? buzzTeam;

  /// Équipes qui se sont trompées sur ce pitch.
  final Set<int> locked = {};
  PitchResult? result;

  @override
  bool get resolved => result != null;

  @override
  void startQuestion(int atMs) {
    _revealStartMs = atMs;
    _buzzWords = null;
    buzzAtMs = null;
    buzzTeam = null;
    locked.clear();
    result = null;
  }

  /// Mots visibles à l'instant [ms] de l'horloge commune.
  int wordsShownAt(int ms) {
    if (result != null) return totalWords;
    if (_buzzWords != null) return _buzzWords!;
    return (1 + (ms - _revealStartMs) ~/ wordMs).clamp(1, totalWords);
  }

  /// Points en jeu si une équipe buzzait à l'instant [ms].
  int pointsAt(int ms) => PartyRules.pitchPoints(wordsShownAt(ms), totalWords);

  /// Points de l'équipe qui a buzzé, si elle a juste (hors bonus).
  int? get pointsAtBuzz => _buzzWords == null ? null : PartyRules.pitchPoints(_buzzWords!, totalWords);

  bool canBuzz(int team) => result == null && buzzTeam == null && validTeam(team) && !locked.contains(team);

  /// Instant du buzz de l'équipe qui répond.
  int? buzzAtMs;

  /// Millisecondes qu'il reste à l'équipe qui a buzzé (10 s de réponse).
  int answerRemainingMs(int now) =>
      buzzAtMs == null ? answerMs : math.max(0, buzzAtMs! + answerMs - now);

  void _wrongAnswer(int team, int atMs) {
    locked.add(team);
    final shown = _buzzWords!;
    buzzTeam = null;
    buzzAtMs = null;
    _buzzWords = null;
    // Le pitch reprend là où il s'était arrêté.
    _revealStartMs = atMs - (shown - 1) * wordMs;
    if (locked.length >= teamCount) result = const PitchResult.nobody();
  }

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    switch (action) {
      case BuzzAction(:final team, :final atMs):
        if (!canBuzz(team)) return false;
        _buzzWords = wordsShownAt(atMs);
        buzzAtMs = atMs;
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
          _wrongAnswer(team, atMs);
        }
        return true;
      case TurnTimeoutAction(:final team, :final atMs):
        // Les 10 s de réponse sont écoulées : comme une mauvaise réponse.
        if (result != null || team != buzzTeam || buzzAtMs == null || atMs < buzzAtMs! + answerMs) return false;
        _wrongAnswer(team, atMs);
        return true;
      case SkipAction():
        if (result != null) return false;
        buzzTeam = null;
        _buzzWords = null;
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
  ChoiceRound(super.teamCount, this.questions, {required this.dedicatedGm});

  final List<ChoiceItem> questions;
  final bool dedicatedGm;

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
  }

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    switch (action) {
      case GmReadyAction():
        if (step != ChoiceStep.reading) return false;
        step = ChoiceStep.answering;
        return true;
      case ChooseAction(:final team, :final choice):
        if (step != ChoiceStep.answering || team != targetTeam) return false;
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
  bool get resolved => themeOver;

  @override
  void startQuestion(int atMs) {
    out.clear();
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

  void _endTheme(PartyAward award) {
    themeOver = true;
    winner = lastCorrect;
    if (winner != null) award(winner!, PartyRules.themePoints);
  }

  void _fail(int atMs, PartyAward award) {
    out.add(currentTeam);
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

enum DiceStep { rolling, racing, won }

/// Un seul lancer de 2 dés pour toute la table (le MJ, ou l'hôte) : le total
/// (2 à 12) vaut pour toutes les équipes. Ce qui se révèle, c'est le PITCH
/// (une énigme de la semaine), caractère par caractère, jamais le titre.
/// Au départ, chaque équipe voit déjà « son score × le total » caractères
/// (plafonné à PartyRules.dicePitchCapRatio du pitch), puis un caractère de
/// plus par seconde pour tout le monde. Quand tout le pitch est affiché
/// pour toutes les équipes sans que personne ait trouvé, les lettres du
/// titre se révèlent une par une, toutes les 3 s, pour tous (dernier
/// indice ; espaces et ponctuation montrés d'office). La première équipe
/// qui tape le bon titre gagne la partie, quel que soit le score ; une
/// mauvaise proposition la bloque 3 s.
///
/// « PAUSE 10 s » (décision de Damien, 21/11) : une fois dans la finale,
/// chaque équipe peut arrêter la révélation pendant 10 s, pour tout le
/// monde. Pendant ce temps, seule cette équipe voit encore le texte ; les
/// autres voient un message drôle, mais tout le monde peut proposer un
/// titre. Jamais deux pauses en même temps. Tout se calcule sur
/// l'horodatage de la pause (horloge commune), comme la révélation.
class DiceFinal extends PartyRound {
  DiceFinal(super.teamCount, {required this.answer, required this.clue, required int seed, required this.scores})
      : revealOrder = PartyRules.revealOrder(answer, seed),
        letterCount = PartyRules.letterCount(answer),
        clueLength = PartyRules.charCount(clue);

  /// Titre à trouver.
  final String answer;

  /// Pitch de l'énigme, révélé caractère par caractère.
  final String clue;
  final int clueLength;
  final List<int> revealOrder;
  final int letterCount;

  /// Scores de la partie au moment du lancer.
  final List<int> Function() scores;

  @override
  int get number => 4;
  @override
  int get length => 1;

  DiceStep step = DiceStep.rolling;

  /// Le lancer commun, null tant que personne n'a lancé.
  (int, int)? roll;
  int get diceTotal => roll == null ? 0 : roll!.$1 + roll!.$2;
  List<int> headStarts = const [];
  int raceStartMs = 0;
  final Map<int, int> _blockedUntil = {};
  int? winner;

  /// Pauses de la finale, dans l'ordre : une par équipe au plus.
  final List<({int team, int startMs})> pauses = [];

  @override
  bool get resolved => step == DiceStep.won;

  @override
  void startQuestion(int atMs) {
    step = DiceStep.rolling;
    roll = null;
    headStarts = const [];
    _blockedUntil.clear();
    winner = null;
    pauses.clear();
  }

  /// Temps de course écoulé à [now], pauses déduites.
  int raceElapsedMs(int now) {
    var elapsed = math.max(0, now - raceStartMs);
    for (final p in pauses) {
      final start = math.max(p.startMs, raceStartMs);
      final end = math.min(p.startMs + PartyRules.dicePauseMs, now);
      if (end > start) elapsed -= end - start;
    }
    return math.max(0, elapsed);
  }

  /// Caractères du pitch révélés à l'équipe [team] à l'instant [now]
  /// (avance + un par seconde de course, hors pauses).
  int revealedFor(int team, int now) {
    if (step == DiceStep.rolling || headStarts.isEmpty) return 0;
    if (step == DiceStep.won) return clueLength;
    final elapsed = raceElapsedMs(now) ~/ PartyRules.diceRevealEveryMs;
    return math.min(clueLength, headStarts[team] + elapsed);
  }

  /// Le pitch tel que l'équipe [team] le voit : ses premiers caractères, ou
  /// rien pendant la pause d'une autre équipe.
  String pitchFor(int team, int now) => hiddenFor(team, now) ? '' : PartyRules.prefix(clue, revealedFor(team, now));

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

  /// Le titre à trouver tel que l'équipe [team] le voit : des « _ » (jamais
  /// de lettre avant le dernier indice), ou des « ? » pendant la pause d'une
  /// autre équipe.
  String maskFor(int team, int now) => hiddenFor(team, now)
      ? PartyRules.hiddenMask(answer)
      : PartyRules.mask(answer, revealOrder, titleLettersAt(now));

  bool isBlocked(int team, int now) => now < (_blockedUntil[team] ?? 0);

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
  /// (après le compte à rebours), une seule fois, et pas pendant la pause
  /// d'une autre équipe.
  bool canPause(int team, int now) =>
      step == DiceStep.racing && validTeam(team) && now >= raceStartMs && !hasPaused(team) && !_overlapsPause(now);

  /// Texte masqué pour l'équipe [team] : une autre équipe a mis pause.
  bool hiddenFor(int team, int now) {
    final p = pauseAt(now);
    return p != null && p.team != team;
  }

  @override
  bool applyInQuestion(PartyAction action, PartyAward award) {
    switch (action) {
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
      case ProposeTitleAction(:final team, :final text, :final atMs):
        if (step != DiceStep.racing || !validTeam(team)) return false;
        if (atMs < raceStartMs || isBlocked(team, atMs)) return false;
        if (PartyRules.answerMatches(text, answer)) {
          winner = team;
          step = DiceStep.won;
        } else {
          _blockedUntil[team] = atMs + PartyRules.wrongGuessBlockMs;
        }
        return true;
      case PauseAction(:final team, :final atMs):
        if (!canPause(team, atMs)) return false;
        pauses.add((team: team, startMs: atMs));
        return true;
      case SkipAction():
        if (step == DiceStep.won) return false;
        step = DiceStep.won;
        return true;
      default:
        return false;
    }
  }
}

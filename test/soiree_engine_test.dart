import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/soiree_data.dart';
import 'package:cine_devinette/models/puzzle.dart';
import 'package:cine_devinette/soiree/party_actions.dart';
import 'package:cine_devinette/soiree/party_clock.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_rounds.dart';
import 'package:cine_devinette/soiree/party_rules.dart';
import 'package:cine_devinette/soiree/party_transport.dart';

// ─── Outils ───

PitchQuestion _pitch(int words, {bool bonus = false, String answer = 'TITANIC'}) => PitchQuestion(
      id: 'p$words',
      tokens: [for (var i = 0; i < words; i++) PitchToken('mot$i')],
      answer: answer,
      year: '2000',
      family: false,
      redName: bonus ? 'Ethan Hunt' : null,
      redActor: bonus ? 'Tom Cruise' : null,
      redFilm: bonus ? 'Mission : Impossible' : null,
    );

ChoiceItem _choice(int correct) =>
    ChoiceItem(id: 'c', question: 'Q', answers: const ['a', 'b', 'c', 'd'], correct: correct, family: false, aRemplacer: true);

ThemeItem _theme() => const ThemeItem(id: 't', title: 'Thème', reference: ['Film (2000)'], family: false, aCompleter: false);

PartyConfig _config(int teams, {GmMode gm = GmMode.rotating, PartyLink link = PartyLink.single, int seed = 7}) =>
    PartyConfig(
      mode: PartyMode.friends,
      players: teams * 2 + (gm == GmMode.dedicated ? 1 : 0),
      teams: [for (var t = 0; t < teams; t++) PartyTeam('Équipe $t', t)],
      gm: gm,
      seed: seed,
      link: link,
    );

class _Harness {
  _Harness(int teams, {PartyPlan? plan, GmMode gm = GmMode.rotating, PartyLink link = PartyLink.single}) {
    clock = ManualPartyClock(1000000);
    transport = LocalPartyTransport(clock: clock);
    final config = _config(teams, gm: gm, link: link);
    engine = PartyEngine(
      config: config,
      plan: plan ??
          PartyPlan(
            pitches: [for (var i = 0; i < PartyRules.pitchCount(teams); i++) _pitch(9, bonus: i.isEven)],
            choices: [for (var i = 0; i < PartyRules.choiceCount(teams); i++) _choice(i % 4)],
            themes: [for (var i = 0; i < PartyRules.themeCount(teams); i++) _theme()],
            finals: [for (var i = 0; i < PartyRules.twistCount; i++) _pitch(12, bonus: true)],
          ),
      transport: transport,
    );
    engine.onRoundEnd = (round, seconds) => roundEnds.add((round, seconds));
    engine.onPartyEnd = (seconds) => partyEnds.add(seconds);
  }

  late final ManualPartyClock clock;
  late final LocalPartyTransport transport;
  late final PartyEngine engine;
  final List<(int, int)> roundEnds = [];
  final List<int> partyEnds = [];

  void wait(int ms) => clock.advance(ms);

  /// Lance la partie et ouvre la manche en cours.
  void startPartyAndRound() {
    engine.startParty();
    engine.startRound();
  }
}

void main() {
  group('Règles chiffrées', () {
    test('points du pitch selon le moment du buzz : 3, 2, puis 1', () {
      // 9 mots : 1 à 3 → 3 points, 4 à 6 → 2, 7 à 9 → 1.
      expect([for (var w = 1; w <= 9; w++) PartyRules.pitchPoints(w, 9)], [3, 3, 3, 2, 2, 2, 1, 1, 1]);
      expect(PartyRules.pitchPoints(1, 1), 1, reason: 'pitch d\'un seul mot : déjà entier');
    });

    test('plus d\'équipes, plus de questions en manches 1 et 3', () {
      expect([for (var t = 2; t <= 4; t++) PartyRules.pitchCount(t)], [6, 8, 10]);
      expect([for (var t = 2; t <= 4; t++) PartyRules.themeCount(t)], [6, 9, 12]);
      expect([for (var t = 2; t <= 4; t++) PartyRules.choiceCount(t)], [6, 9, 12]);
    });

    test('un MJ dédié est obligatoire : possible dès 3 joueurs', () {
      expect(PartyConfig.offersDedicatedGm(5), isTrue);
      expect(PartyConfig.offersDedicatedGm(6), isTrue, reason: 'MJ toujours obligatoire');
      expect(PartyConfig.offersDedicatedGm(2), isFalse, reason: 'jamais à moins de 3');
    });

    test('configuration : au moins un joueur par équipe, plus le MJ dédié', () {
      expect(_config(3).isValid, isTrue);
      final tooFew = PartyConfig(
          mode: PartyMode.family, players: 3, teams: _config(3).teams, gm: GmMode.dedicated, seed: 1);
      expect(tooFew.error, PartyConfigError.tooFewPlayers);
      final oneTeam = PartyConfig(mode: PartyMode.family, players: 4, teams: _config(2).teams.sublist(0, 1), gm: GmMode.rotating, seed: 1);
      expect(oneTeam.error, PartyConfigError.teamCount);
      const noName = PartyConfig(
          mode: PartyMode.family, players: 4, teams: [PartyTeam(' ', 0), PartyTeam('B', 1)], gm: GmMode.rotating, seed: 1);
      expect(noName.error, PartyConfigError.emptyTeamName);
      expect(PartyConfig.fromJson(_config(4, gm: GmMode.dedicated).toJson()).toJson(), _config(4, gm: GmMode.dedicated).toJson());
    });

    test('les actions voyagent en JSON sans perte (salon en ligne, phase 2)', () {
      final actions = <PartyAction>[
        const StartPartyAction(1),
        const StartRoundAction(2),
        const NextAction(3),
        const BuzzAction(4, 2, by: 'uid-1'),
        const JudgeAction(5, correct: true, bonus: true),
        const SkipAction(6),
        const GmReadyAction(7),
        const ChooseAction(8, 1, 3),
        const TurnTimeoutAction(9, 0),
        const RollDiceAction(10, 1, 6, 2),
        const ProposeTitleAction(11, 3, 'Le Roi lion'),
      ];
      for (final a in actions) {
        final back = PartyAction.fromJson(a.toJson());
        expect(back.runtimeType, a.runtimeType);
        expect(back.toJson(), a.toJson());
      }
    });
  });

  group('Manche 1 : Le Pitch', () {
    test('3, 2 ou 1 point selon le moment du buzz, +1 de bonus (nom rouge)', () {
      final h = _Harness(2)..startPartyAndRound();
      final round = h.engine.pitchRound;
      expect(h.engine.stage, PartyStage.round1);
      // Question 0 (bonus possible) : buzz au 1er mot → 3 + 1.
      h.engine.buzz(0);
      h.engine.judge(correct: true, bonus: true);
      expect(round.result!.points, 4);
      expect(h.engine.scores, [4, 0]);
      h.engine.next();
      // Question 1 (sans nom rouge) : buzz au 5e mot → 2, bonus refusé.
      h.wait(4 * PartyRules.pitchWordMs);
      expect(round.wordsShownAt(h.engine.now), 5);
      h.engine.buzz(1);
      h.engine.judge(correct: true, bonus: true);
      expect(round.result!.points, 2);
      expect(round.result!.bonus, isFalse);
      h.engine.next();
      // Question 2 : pitch entier → 1 point.
      h.wait(60000);
      h.engine.buzz(1);
      h.engine.judge(correct: true);
      expect(h.engine.scores, [4, 3]);
    });

    test('mauvaise réponse : la main passe, le pitch reprend où il s\'était arrêté', () {
      final h = _Harness(3)..startPartyAndRound();
      final round = h.engine.pitchRound;
      h.wait(2 * PartyRules.pitchWordMs); // 3 mots visibles
      h.engine.buzz(0);
      h.wait(5000); // le temps de répondre : le pitch est figé
      expect(round.wordsShownAt(h.engine.now), 3);
      h.engine.buzz(1); // déjà une équipe en train de répondre : ignoré
      expect(round.buzzTeam, 0);
      h.engine.judge(correct: false);
      expect(round.locked, {0});
      expect(round.canBuzz(0), isFalse, reason: 'l\'équipe qui s\'est trompée est bloquée');
      expect(round.wordsShownAt(h.engine.now), 3);
      h.wait(PartyRules.pitchWordMs);
      expect(round.wordsShownAt(h.engine.now), 4, reason: 'le pitch repart');
      h.engine.buzz(0);
      expect(round.buzzTeam, isNull);
      h.engine.buzz(2);
      h.engine.judge(correct: true);
      expect(round.result!.team, 2);
      expect(round.result!.points, 2); // 4 mots sur 9
      expect(h.engine.scores, [0, 0, 2]);
    });

    test('toutes les équipes se trompent : personne ne marque', () {
      final h = _Harness(2)..startPartyAndRound();
      for (final team in [0, 1]) {
        h.engine.buzz(team);
        h.engine.judge(correct: false);
      }
      expect(h.engine.pitchRound.resolved, isTrue);
      expect(h.engine.pitchRound.result!.team, isNull);
      expect(h.engine.scores, [0, 0]);
    });

    test('le buzz compte au moment où il est émis (horloge commune), pas à son arrivée', () {
      final h = _Harness(2)..startPartyAndRound();
      final round = h.engine.pitchRound;
      // Un buzz émis au 2e mot, reçu plus tard (réseau lent en phase 2).
      final sentAt = h.engine.now + PartyRules.pitchWordMs;
      h.wait(10 * PartyRules.pitchWordMs);
      h.transport.send(BuzzAction(sentAt, 1));
      expect(round.pointsAtBuzz, 3);
    });
  });

  group('Manche 2 : Choix absurde et rotation du MJ', () {
    test('le lecteur tournant n\'est jamais dans l\'équipe interrogée, et chaque équipe lit autant', () {
      for (var teams = 2; teams <= 4; teams++) {
        final reads = List.filled(teams, 0);
        final asked = List.filled(teams, 0);
        for (var q = 0; q < PartyRules.choiceCount(teams); q++) {
          final target = PartyRules.targetTeam(q, teams);
          final reader = PartyRules.readerTeam(q, teams);
          expect(reader, isNot(target), reason: '$teams équipes, question $q');
          reads[reader]++;
          asked[target]++;
        }
        expect(reads.toSet(), {PartyRules.choicesPerTeam}, reason: '$teams équipes');
        expect(asked.toSet(), {PartyRules.choicesPerTeam}, reason: '$teams équipes');
      }
      // À 3 ou 4 équipes, le lecteur d'une même équipe interrogée change.
      expect(PartyRules.readerTeam(0, 3), isNot(PartyRules.readerTeam(3, 3)));
      expect(PartyRules.readerTeam(1, 4), isNot(PartyRules.readerTeam(5, 4)));
    });

    test('MJ dédié : il lit toutes les questions', () {
      final h = _Harness(3, gm: GmMode.dedicated);
      expect(h.engine.choiceRound.readerTeam, isNull);
    });

    test('2 points par bonne réponse, seule l\'équipe interrogée répond', () {
      final h = _Harness(2);
      h.engine.startParty();
      // Manche 1 passée d'un bloc.
      h.engine.startRound();
      for (var i = 0; i < PartyRules.pitchCount(2); i++) {
        h.engine.skip();
        h.engine.next();
      }
      expect(h.engine.stage, PartyStage.round2);
      expect(h.engine.intro, isTrue);
      h.engine.startRound();
      final round = h.engine.choiceRound;
      expect(round.step, ChoiceStep.reading);
      h.engine.choose(1, 0); // pas l'équipe interrogée
      expect(round.step, ChoiceStep.reading);
      h.engine.gmReady();
      h.engine.choose(1, 0); // pas l'équipe interrogée
      expect(round.step, ChoiceStep.answering);
      h.engine.choose(0, 0); // question 0 : bonne réponse A
      expect(round.answeredRight, isTrue);
      expect(h.engine.scores, [2, 0]);
      h.engine.next();
      expect(round.targetTeam, 1);
      expect(round.readerTeam, 0);
      h.engine.gmReady();
      h.engine.choose(1, 0); // question 1 : bonne réponse B
      expect(round.answeredRight, isFalse);
      expect(h.engine.scores, [2, 0]);
    });
  });

  group('Manche 3 : Ping-pong', () {
    _Harness pingPong(int teams) {
      final h = _Harness(teams);
      h.engine.startParty();
      h.engine.startRound();
      for (var i = 0; i < PartyRules.pitchCount(teams); i++) {
        h.engine.skip();
        h.engine.next();
      }
      h.engine.startRound();
      for (var i = 0; i < PartyRules.choiceCount(teams); i++) {
        h.engine.skip();
        h.engine.next();
      }
      h.engine.startRound();
      expect(h.engine.stage, PartyStage.round3);
      return h;
    }

    test('le point va à la DERNIÈRE équipe qui a bien répondu', () {
      final h = pingPong(2);
      final round = h.engine.pingPongRound;
      expect(round.currentTeam, 0);
      h.engine.judge(correct: true); // 0
      h.engine.judge(correct: true); // 1
      h.engine.judge(correct: true); // 0
      expect(round.currentTeam, 1);
      h.engine.judge(correct: false); // 1 sèche
      expect(round.themeOver, isTrue);
      expect(round.winner, 0);
      expect(h.engine.scores, [PartyRules.themePoints, 0]);
      // Thème 2 : c'est l'équipe 1 qui ouvre.
      h.engine.next();
      expect(round.currentTeam, 1);
    });

    test('à 3 équipes, une équipe qui sèche sort, les autres continuent', () {
      final h = pingPong(3);
      final round = h.engine.pingPongRound;
      h.engine.judge(correct: true); // 0 juste
      h.engine.judge(correct: false); // 1 sort
      expect(round.currentTeam, 2);
      h.engine.judge(correct: true); // 2 juste
      expect(round.currentTeam, 0, reason: 'l\'équipe 1, sortie, est sautée');
      h.engine.judge(correct: false); // 0 sort : il ne reste que 2
      expect(round.winner, 2);
      expect(h.engine.scores, [1, 0, 3], reason: '0 éliminée en second : 1 point');
    });

    test('10 s écoulées = raté ; un délai annoncé trop tôt est refusé', () {
      final h = pingPong(2);
      final round = h.engine.pingPongRound;
      h.engine.judge(correct: true); // 0
      h.wait(5000);
      h.engine.timeout(1);
      expect(round.themeOver, isFalse, reason: 'les 10 s ne sont pas écoulées');
      expect(round.remainingMs(h.engine.now), 5000);
      h.wait(5000);
      h.engine.timeout(1);
      expect(round.winner, 0);
    });

    test('personne n\'a encore répondu : la dernière équipe en jeu tente sa chance', () {
      final h = pingPong(3);
      final round = h.engine.pingPongRound;
      h.engine.judge(correct: false); // 0 sort
      h.engine.judge(correct: false); // 1 sort
      expect(round.themeOver, isFalse);
      expect(round.currentTeam, 2);
      h.engine.judge(correct: true);
      expect(round.winner, 2);
    });

    test('le MJ arrête le thème : point à la dernière bonne réponse', () {
      final h = pingPong(4);
      h.engine.judge(correct: true); // 0
      h.engine.judge(correct: true); // 1
      h.engine.skip();
      expect(h.engine.pingPongRound.winner, 1);
    });
  });

  group('Finale « Double twist »', () {
    test('titre (5) puis twist (5) ; une erreur sur le twist passe la main', () {
      final h = _Harness(3);
      h.engine.startParty();
      for (var r = 0; r < 3; r++) {
        h.engine.startRound();
        while (h.engine.round!.number == r + 1 && !h.engine.intro) {
          h.engine.skip();
          h.engine.next();
        }
      }
      expect(h.engine.stage, PartyStage.finale);
      h.engine.startRound();
      final f = h.engine.finaleRound as TwistFinal;
      h.engine.buzz(1);
      h.engine.judge(correct: true);
      expect(f.step, TwistStep.twist);
      expect(f.buzzTeam, 1, reason: 'l\'équipe qui a trouvé le titre tente le twist');
      h.engine.judge(correct: false);
      h.engine.buzz(1);
      expect(f.buzzTeam, isNull, reason: 'bloquée sur le twist');
      h.engine.buzz(2);
      h.engine.judge(correct: true);
      expect(f.step, TwistStep.done);
      expect(h.engine.scores, [0, 5, 5]);
    });
  });

  group('Enchaînement des manches', () {
    for (var teams = 2; teams <= 4; teams++) {
      test('$teams équipes : configuration → manches 1, 2, 3 → finale → fin', () {
        final h = _Harness(teams);
        final stages = <PartyStage>[h.engine.stage];
        h.engine.addListener(() {
          if (stages.last != h.engine.stage) stages.add(h.engine.stage);
        });
        h.engine.startParty();
        final questions = <int>[];
        while (h.engine.stage != PartyStage.end) {
          expect(h.engine.intro, isTrue);
          h.engine.startRound();
          final round = h.engine.round!;
          questions.add(round.length);
          var guard = 0;
          while (h.engine.round == round && !round.finished && guard++ < 100) {
            h.wait(3000);
            if (round is ChoiceRound) h.engine.gmReady();
            if (round is ChoiceRound) {
              h.engine.choose(round.targetTeam, round.current.correct);
            } else if (round is PingPongRound) {
              h.engine.skip();
            } else {
              h.engine.buzz(guard % teams);
              h.engine.judge(correct: true);
              if (round is TwistFinal) h.engine.judge(correct: true);
            }
            h.engine.next();
          }
        }
        expect(stages, [
          PartyStage.setup,
          PartyStage.round1,
          PartyStage.round2,
          PartyStage.round3,
          PartyStage.finale,
          PartyStage.end,
        ]);
        expect(questions,
            [PartyRules.pitchCount(teams), PartyRules.choiceCount(teams), PartyRules.themeCount(teams), PartyRules.twistCount]);
        expect([for (final e in h.roundEnds) e.$1], [1, 2, 3, 4]);
        expect(h.roundEnds.every((e) => e.$2 > 0), isTrue);
        expect(h.partyEnds, hasLength(1));
        // Manche 2 : chaque équipe a eu ses 3 questions justes.
        expect(h.engine.roundPoints[1], List.filled(teams, PartyRules.choicesPerTeam * PartyRules.choicePoints));
        expect(h.engine.scores.reduce((a, b) => a + b), greaterThan(0));
        // Plus aucune action n'a d'effet une fois la partie finie.
        final before = List.of(h.engine.scores);
        h.engine.buzz(0);
        h.engine.judge(correct: true);
        expect(h.engine.scores, before);
      });
    }

    test('classement : égalités au même rang', () {
      final h = _Harness(3)..startPartyAndRound();
      h.engine.buzz(0);
      h.engine.judge(correct: true);
      h.engine.next();
      h.engine.buzz(2);
      h.engine.judge(correct: true);
      expect(h.engine.scores, [3, 0, 3]);
      expect(h.engine.ranks, [1, 3, 1]);
      expect(h.engine.winners, [0, 2]);
      expect(h.engine.standings, [0, 2, 1]);
    });
  });

  group('Finale aux dés (mode connecté)', () {
    test('caractères d\'avance = score × total des dés, plafonnés à 70 % du pitch', () {
      expect(PartyRules.dicePitchCapRatio, 0.7);
      expect(PartyRules.headStartChars(score: 3, diceTotal: 2, charCount: 200), 6);
      expect(PartyRules.headStartChars(score: 5, diceTotal: 7, charCount: 200), 35);
      expect(PartyRules.headStartChars(score: 0, diceTotal: 12, charCount: 200), 0, reason: 'zéro point : zéro caractère');
      expect(PartyRules.headStartChars(score: 30, diceTotal: 12, charCount: 200), 140);
      expect(PartyRules.headStartChars(score: 12, diceTotal: 12, charCount: 100), 70);
      expect(PartyRules.letterCount('LE ROI LION'), 9);
      expect(PartyRules.letterCount('E.T.'), 2);
      expect(PartyRules.prefix('Élémentaire', 3), 'Élé');
    });

    test('2 dés de 1 à 6', () {
      final rng = math.Random(3);
      for (var i = 0; i < 500; i++) {
        final (a, b) = PartyRules.rollDice(rng);
        expect(PartyRules.isDieValue(a) && PartyRules.isDieValue(b), isTrue);
      }
    });

    /// Finale à 2 équipes : pitch de 10 mots « mot0 … mot9 » (49 caractères),
    /// titre « LE ROI LION » (9 lettres).
    (_Harness, DiceFinal) finale({int a = 10, int b = 2, int teams = 2}) {
      final plan = PartyPlan(
        pitches: const [],
        choices: const [],
        themes: const [],
        finals: [_pitch(10, bonus: true, answer: 'LE ROI LION')],
      );
      final h = _Harness(teams, plan: plan, link: PartyLink.connected);
      h.engine.startParty();
      for (var r = 0; r < 3; r++) {
        h.engine.startRound(); // manches vides : la transition s'enchaîne
        h.engine.next();
        h.engine.next();
      }
      expect(h.engine.stage, PartyStage.finale);
      h.engine.scores[0] = a;
      h.engine.scores[1] = b;
      h.engine.startRound();
      return (h, h.engine.finaleRound as DiceFinal);
    }

    test('un seul lancer pour toute la table : le total vaut pour toutes les équipes', () {
      final (h, f) = finale();
      expect(f.step, DiceStep.rolling);
      h.transport.send(RollDiceAction(h.engine.now, 0, 7, 1)); // dé invalide : refusé
      expect(f.roll, isNull);
      h.transport.send(RollDiceAction(h.engine.now, 0, 2, 1)); // total 3
      expect(f.roll, (2, 1));
      expect(f.diceTotal, 3);
      expect(f.step, DiceStep.racing);
      h.transport.send(RollDiceAction(h.engine.now, 1, 6, 6)); // second lancer : refusé
      expect(f.roll, (2, 1));
      // 49 caractères : plafond 70 % = 34. Équipe 0 : 10 × 3 = 30 ; équipe 1 : 2 × 3 = 6.
      expect(f.headStarts, [30, 6]);
    });

    test('plafond à 70 % et zéro point = zéro caractère', () {
      final (h, f) = finale(a: 10, b: 0);
      h.transport.send(RollDiceAction(h.engine.now, 0, 6, 6));
      expect(f.headStarts, [34, 0]);
      expect(f.revealedFor(1, h.engine.now), 0);
      expect(f.pitchFor(1, h.engine.now), '');
    });

    test('le pitch se révèle caractère par caractère, jamais la réponse ; titre en dernier indice', () {
      final (h, f) = finale();
      h.transport.send(RollDiceAction(h.engine.now, 0, 2, 1)); // avances 30 et 6
      final pitch = _pitch(10).text;
      expect(pitch.length, 49);
      expect(f.pitchFor(0, h.engine.now), pitch.substring(0, 30));
      expect(f.pitchFor(1, h.engine.now), pitch.substring(0, 6));
      h.wait(PartyRules.diceCountdownMs - 1);
      expect(f.revealedFor(1, h.engine.now), 6);
      expect(f.titleMask(h.engine.now), '__ ___ ____');
      h.wait(1 + 5000);
      expect(f.revealedFor(1, h.engine.now), 11, reason: '6 d\'avance + 5 s');
      expect(f.revealedFor(0, h.engine.now), 35);
      h.wait(37000);
      expect(f.revealedFor(1, h.engine.now), 48);
      expect(f.revealedFor(0, h.engine.now), 49);
      expect(f.titleLettersAt(h.engine.now), 0, reason: 'le pitch n\'est pas encore complet pour tous');
      h.wait(1000);
      expect(f.titleLettersAt(h.engine.now), 0);
      h.wait(2999);
      expect(f.titleLettersAt(h.engine.now), 0);
      h.wait(1);
      expect(f.titleLettersAt(h.engine.now), 1, reason: 'une lettre toutes les 3 s');
      h.wait(3000);
      final mask = f.titleMask(h.engine.now);
      expect(mask.replaceAll(RegExp('[^_]'), '').length, 7, reason: '2 lettres sur 9, espaces montrés d\'office');
    });

    test('plus de saisie : « On a trouvé ! » (buzz), la révélation s\'arrête, le MJ dit Faux puis elle reprend', () {
      final (h, f) = finale();
      h.transport.send(RollDiceAction(h.engine.now, 0, 2, 1));
      h.engine.buzz(1); // pendant le compte à rebours : refusé
      expect(f.buzzTeam, isNull);
      h.wait(PartyRules.diceCountdownMs + 4000);
      final before = f.revealedFor(1, h.engine.now);
      expect(before, 10);
      h.engine.buzz(1);
      expect(f.buzzTeam, 1);
      h.wait(8000);
      expect(f.revealedFor(1, h.engine.now), before, reason: 'figé pendant que l\'équipe répond');
      expect(f.revealedFor(0, h.engine.now), 34);
      h.engine.buzz(0); // quelqu\'un répond déjà : refusé
      expect(f.buzzTeam, 1);
      h.engine.judge(correct: false);
      expect(f.buzzTeam, isNull);
      expect(f.lastWrongTeam, 1);
      expect(f.revealedFor(1, h.engine.now), before);
      h.wait(2000);
      expect(f.revealedFor(1, h.engine.now), before + 2, reason: 'la révélation reprend');
      expect(f.step, DiceStep.racing);
    });

    test('chacun son tour : une équipe qui vient de se tromper ne buzze plus avant qu\'une autre ait proposé', () {
      final (h, f) = finale();
      h.transport.send(RollDiceAction(h.engine.now, 0, 2, 1));
      h.wait(PartyRules.diceCountdownMs + 1000);
      h.engine.buzz(0);
      h.engine.judge(correct: false);
      expect(f.canBuzz(0, h.engine.now), isFalse);
      expect(f.canBuzz(1, h.engine.now), isTrue);
      h.engine.buzz(0);
      expect(f.buzzTeam, isNull, reason: 'même équipe deux fois de suite : refusé');
      h.engine.buzz(1);
      h.engine.judge(correct: false);
      expect(f.canBuzz(1, h.engine.now), isFalse, reason: 'stricte alternance à 2 équipes');
      expect(f.canBuzz(0, h.engine.now), isTrue);
    });

    test('à 3 équipes, la précédente fautive peut rebuzzer après qu\'une autre a proposé', () {
      final (h, f) = finale(teams: 3);
      h.transport.send(RollDiceAction(h.engine.now, 0, 2, 1));
      h.wait(PartyRules.diceCountdownMs + 1000);
      h.engine.buzz(0);
      h.engine.judge(correct: false);
      h.engine.buzz(1);
      h.engine.judge(correct: false);
      expect(f.canBuzz(0, h.engine.now), isTrue);
      expect(f.canBuzz(1, h.engine.now), isFalse);
      expect(f.canBuzz(2, h.engine.now), isTrue);
    });

    test('Juste : l\'équipe gagne la partie, quel que soit son score', () {
      final (h, f) = finale();
      h.transport.send(RollDiceAction(h.engine.now, 0, 2, 1));
      h.wait(PartyRules.diceCountdownMs + 2000);
      h.engine.buzz(1);
      h.engine.judge(correct: true);
      expect(f.step, DiceStep.won);
      expect(f.winner, 1);
      expect(f.titleLettersAt(h.engine.now), 9);
      h.engine.next();
      expect(h.engine.stage, PartyStage.end);
      expect(h.engine.diceWinner, 1);
      expect(h.engine.ranks, [2, 1]);
    });

    group('PAUSE 10 s', () {
      /// Finale à 3 équipes, scores à 0 (aucune avance), un seul lancer :
      /// la course commence après le compte à rebours.
      (_Harness, DiceFinal) racing() {
        final plan = PartyPlan(
          pitches: const [],
          choices: const [],
          themes: const [],
          finals: [_pitch(10, bonus: true, answer: 'MISSION : IMPOSSIBLE')],
        );
        final h = _Harness(3, plan: plan, link: PartyLink.connected);
        h.engine.startParty();
        for (var r = 0; r < 4; r++) {
          h.engine.startRound();
          if (r < 3) {
            h.engine.next();
            h.engine.next();
          }
        }
        final f = h.engine.finaleRound as DiceFinal;
        h.transport.send(RollDiceAction(h.engine.now, 0, 1, 1));
        expect(f.step, DiceStep.racing);
        return (h, f);
      }

      test('pas de pause pendant le compte à rebours', () {
        final (h, f) = racing();
        expect(f.canPause(0, h.engine.now), isFalse);
        h.engine.pause(0);
        expect(f.pauses, isEmpty);
        h.wait(PartyRules.diceCountdownMs);
        expect(f.canPause(0, h.engine.now), isTrue);
      });

      test('la révélation s\'arrête 10 s pour tout le monde, puis reprend', () {
        final (h, f) = racing();
        h.wait(PartyRules.diceCountdownMs + 2500);
        expect(f.revealedFor(1, h.engine.now), 2);
        h.engine.pause(0);
        expect(f.pauseAt(h.engine.now)?.team, 0);
        h.wait(6000);
        expect(f.revealedFor(0, h.engine.now), 2, reason: 'figé pendant la pause');
        expect(f.revealedFor(1, h.engine.now), 2);
        expect(f.pauseRemainingMs(h.engine.now), 4000);
        h.wait(4000);
        expect(f.pauseAt(h.engine.now), isNull);
        h.wait(1000);
        expect(f.revealedFor(1, h.engine.now), 3, reason: 'la révélation reprend');
      });

      test('l\'équipe en pause garde son écran figé ; les autres ont la page drôle', () {
        final (h, f) = racing();
        h.wait(PartyRules.diceCountdownMs + 4200);
        final pitchBefore = f.pitchFor(2, h.engine.now);
        final maskBefore = f.titleMask(h.engine.now);
        h.engine.pause(2);
        expect(f.hiddenFor(2, h.engine.now), isFalse, reason: 'écran figé tel quel, rien ne change');
        h.wait(7000);
        expect(f.pitchFor(2, h.engine.now), pitchBefore);
        expect(f.titleMask(h.engine.now), maskBefore);
        for (final other in [0, 1]) {
          expect(f.hiddenFor(other, h.engine.now), isTrue, reason: 'page drôle en plein écran');
        }
        h.wait(PartyRules.dicePauseMs);
        expect(f.hiddenFor(0, h.engine.now), isFalse);
      });

      test('une pause par équipe, jamais deux en même temps, ni pendant un buzz', () {
        final (h, f) = racing();
        h.wait(PartyRules.diceCountdownMs);
        h.engine.pause(0);
        h.wait(3000);
        expect(f.canPause(1, h.engine.now), isFalse);
        h.engine.buzz(1);
        expect(f.buzzTeam, isNull, reason: 'pas de buzz pendant une pause');
        h.wait(PartyRules.dicePauseMs);
        h.engine.pause(0);
        expect(f.pauses, hasLength(1), reason: 'déjà utilisée');
        h.engine.buzz(1);
        expect(f.buzzTeam, 1);
        expect(f.canPause(2, h.engine.now), isFalse, reason: 'pas de pause pendant un buzz');
        h.engine.judge(correct: false);
        h.engine.pause(1);
        expect(f.pauses.map((p) => p.team), [0, 1]);
      });

      test('l\'action voyage en JSON', () {
        final a = PartyAction.fromJson(const PauseAction(1234, 2, by: 'uid').toJson());
        expect(a, isA<PauseAction>());
        expect((a as PauseAction).team, 2);
        expect(a.atMs, 1234);
        expect(a.by, 'uid');
      });
    });

    test('ordre des lettres : le même pour tous (graine), toutes les lettres une seule fois', () {
      final a = PartyRules.revealOrder('MISSION : IMPOSSIBLE', 42);
      expect(a, PartyRules.revealOrder('MISSION : IMPOSSIBLE', 42));
      expect(a.toSet().length, PartyRules.letterCount('MISSION : IMPOSSIBLE'));
      expect(PartyRules.mask('MISSION : IMPOSSIBLE', a, 0), '_______ : __________');
      expect(PartyRules.mask('MISSION : IMPOSSIBLE', a, a.length), 'MISSION : IMPOSSIBLE');
    });
  });

  group('Tolérance de saisie', () {
    test('accents, casse, ponctuation et espaces', () {
      expect(PartyRules.answerMatches('elementaire', 'ÉLÉMENTAIRE'), isTrue);
      expect(PartyRules.answerMatches('mission impossible', 'MISSION : IMPOSSIBLE'), isTrue);
      expect(PartyRules.answerMatches('Wall-E', 'WALL-E'), isTrue);
      expect(PartyRules.answerMatches('wall e', 'WALL-E'), isTrue);
      expect(PartyRules.answerMatches('et', 'E.T.'), isTrue);
      expect(PartyRules.answerMatches('le cinquieme element', 'LE CINQUIÈME ÉLÉMENT'), isTrue);
      expect(PartyRules.answerMatches('coeur', 'CŒUR'), isTrue);
    });

    test('articles de tête (le, la, les, l\', the)', () {
      expect(PartyRules.answerMatches('roi lion', 'LE ROI LION'), isTrue);
      expect(PartyRules.answerMatches('la momie', 'MOMIE'), isTrue);
      expect(PartyRules.answerMatches('empire du soleil', 'L\'EMPIRE DU SOLEIL'), isTrue);
      expect(PartyRules.answerMatches('Matrix', 'THE MATRIX'), isTrue);
      expect(PartyRules.answerMatches('the lion king', 'LION KING'), isTrue);
      expect(PartyRules.answerMatches('indestructibles', 'LES INDESTRUCTIBLES'), isTrue);
    });

    test('« & », « et » et « and » se valent', () {
      expect(PartyRules.answerMatches('Deadpool et Wolverine', 'DEADPOOL & WOLVERINE'), isTrue);
      expect(PartyRules.answerMatches('deadpool and wolverine', 'DEADPOOL & WOLVERINE'), isTrue);
      expect(PartyRules.answerMatches('starsky hutch', 'STARSKY & HUTCH'), isTrue);
    });

    test('un autre titre reste faux', () {
      expect(PartyRules.answerMatches('Le Roi Scorpion', 'LE ROI LION'), isFalse);
      expect(PartyRules.answerMatches('Toy Story 2', 'TOY STORY'), isFalse);
      expect(PartyRules.answerMatches('', 'TOY STORY'), isFalse);
      expect(PartyRules.answerMatches('le', 'LE ROI LION'), isFalse);
    });
  });

  group('Contenu d\'essai', () {
    test('chaque énigme citée existe dans la base de PT', () {
      for (final ref in [...kSoireeEssai.pitches, ...kSoireeEssai.finals]) {
        expect(findPuzzle(ref), isNotNull, reason: 'monde ${ref.world}, ${ref.title}');
      }
    });

    test('assez de questions pour 4 équipes, en famille comme entre amis', () {
      for (final mode in PartyMode.values) {
        final config = PartyConfig(
            mode: mode, players: 8, teams: _config(4).teams, gm: GmMode.rotating, seed: 1, locale: 'fr');
        final plan = PartyPlan.build(kSoireeEssai, config);
        expect(plan.pitches, hasLength(PartyRules.pitchCount(4)));
        // 3 questions et 3 thèmes par équipe quand le stock suffit ; sinon ce qui existe, par équipes entières.
        expect(plan.choices.length, lessThanOrEqualTo(PartyRules.choiceCount(4)));
        expect(plan.choices.length % 4, 0);
        expect(plan.themes.length, lessThanOrEqualTo(PartyRules.themeCount(4)));
        expect(plan.themes, isNotEmpty);
        expect(plan.finals, hasLength(PartyRules.twistCount));
      }
    });

    test('famille : vrais noms en manche 1, étiquette famille d\'abord ; le twist reste en finale', () {
      for (final locale in ['fr', 'en']) {
        final config = PartyConfig(
            mode: PartyMode.family, players: 4, teams: _config(2).teams, gm: GmMode.rotating, seed: 3, locale: locale);
        final plan = PartyPlan.build(kSoireeEssai, config);
        for (final p in plan.pitches) {
          expect(p.family, isTrue, reason: p.id);
          expect(p.tokens.where((t) => t.isName).every((t) => t.color == NameColor.green), isTrue, reason: p.id);
          expect(p.hasBonus, isFalse);
          expect(p.text.contains('{p'), isFalse);
        }
        expect(plan.choices.every((c) => c.family), isTrue);
        for (final f in plan.finals) {
          expect(f.family, isTrue);
          expect(f.redName, isNotNull, reason: f.id);
          expect(f.redActor, isNotEmpty);
          expect(f.redFilm, isNotEmpty);
          expect(f.tokens.any((t) => t.color == NameColor.red && t.text == f.redName), isTrue);
        }
      }
    });

    test('amis : noms piégés et bonus du nom rouge possible', () {
      final config = PartyConfig(mode: PartyMode.friends, players: 4, teams: _config(2).teams, gm: GmMode.rotating, seed: 5);
      final plan = PartyPlan.build(kSoireeEssai, config);
      expect(plan.pitches.every((p) => !p.family && p.hasBonus), isTrue);
      expect(plan.themes.map((t) => t.id), containsAll(['tom-cruise']));
      final top = resolvePitch(const PitchRef(35, 'TOP GUN : MAVERICK', family: false), locale: 'fr', realNames: false);
      expect(top.redName, 'Ethan Hunt');
      expect(top.redFilm, 'Mission : Impossible');
      expect(top.text, startsWith('Ethan Hunt, pilote'));
      expect(top.tokens.first.suffix, ',');
    });

    test('manche 2 : tout est marqué à remplacer ; 4 réponses, une seule juste', () {
      for (final c in kSoireeEssai.choices) {
        expect(c.aRemplacer, isTrue, reason: c.id);
        expect(c.answers, hasLength(4));
        expect(c.answersUs, hasLength(4));
        expect(c.answers.toSet(), hasLength(4));
        expect(c.correct, inInclusiveRange(0, 3));
        expect(c.source, isNotEmpty);
      }
      // La bonne réponse n'est pas toujours à la même place.
      expect(kSoireeEssai.choices.map((c) => c.correct).toSet().length, 4);
    });

    test('manche 3 : la filmographie de Tom Cruise est complète, les thèmes sans liste sont marqués', () {
      final themes = {for (final t in kSoireeEssai.themes) t.id: t};
      expect(themes['tom-cruise']!.aCompleter, isFalse);
      expect(themes['tom-cruise']!.reference.map((f) => f.us), containsAll(['Top Gun', 'Jerry Maguire', 'Rain Man']));
      expect(kSoireeEssai.themes.where((t) => !t.aCompleter), hasLength(3));
      for (final t in kSoireeEssai.themes) {
        expect(t.aCompleter, t.reference.isEmpty, reason: t.id);
        final titles = t.reference.map((f) => f.fr).toList();
        expect(titles.toSet(), hasLength(titles.length), reason: 'doublon dans ${t.id}');
      }
    });

    test('même graine, même partie ; autre graine, autre ordre', () {
      final a = PartyPlan.build(kSoireeEssai, _config(3, seed: 11));
      final b = PartyPlan.build(kSoireeEssai, _config(3, seed: 11));
      final c = PartyPlan.build(kSoireeEssai, _config(3, seed: 12));
      String ids(PartyPlan p) => [...p.pitches.map((e) => e.id), ...p.choices.map((e) => e.id)].join('|');
      expect(ids(a), ids(b));
      expect(ids(a), isNot(ids(c)));
    });
  });
}

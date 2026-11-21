import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/soiree_end_quotes.dart';
import 'package:cine_devinette/soiree/party_actions.dart';
import 'package:cine_devinette/soiree/party_clock.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_rounds.dart';
import 'package:cine_devinette/soiree/party_rules.dart';
import 'package:cine_devinette/soiree/party_transport.dart';

// Phase 5 : 2e test du 21/11 (moteur : pause générale, transitions, reprise).

PitchQuestion _pitch(int words) => PitchQuestion(
      id: 'p$words',
      tokens: [for (var i = 0; i < words; i++) PitchToken('mot$i')],
      answer: 'TITANIC',
      year: '1997',
      family: false,
    );

class _H {
  _H({PartyLink link = PartyLink.connected, int pitches = 2}) {
    clock = ManualPartyClock(1000000);
    transport = LocalPartyTransport(clock: clock);
    engine = PartyEngine(
      config: PartyConfig(
        mode: PartyMode.friends,
        players: 3,
        teams: const [PartyTeam('A', 0), PartyTeam('B', 1)],
        gm: GmMode.dedicated,
        seed: 7,
        link: link,
      ),
      plan: PartyPlan(
        pitches: [for (var i = 0; i < pitches; i++) _pitch(9)],
        choices: const [],
        themes: const [ThemeItem(id: 't', title: 'Thème', reference: ['Film'], family: false, aCompleter: false)],
        finals: [_pitch(12)],
      ),
      transport: transport,
    );
  }
  late final ManualPartyClock clock;
  late final LocalPartyTransport transport;
  late final PartyEngine engine;
  void wait(int ms) => clock.advance(ms);
}

void main() {
  group('manche 1 : pas de chrono, « Reprendre » après un Faux', () {
    test('aucun chrono après un buzz ; Faux : le pitch reste arrêté jusqu\'à Reprendre', () {
      final h = _H();
      h.engine.startParty();
      h.engine.startRound();
      final r = h.engine.pitchRound;
      h.wait(1500);
      h.engine.buzz(0);
      h.wait(60000);
      expect(r.buzzTeam, 0, reason: 'plus de chrono de 10 s');
      h.engine.timeout(0); // l'action n'a plus d'effet en manche 1
      expect(r.buzzTeam, 0);
      final words = r.wordsShownAt(h.engine.now);
      h.engine.judge(correct: false);
      expect(r.awaitingResume, isTrue);
      expect(r.lastWrongTeam, 0);
      h.wait(20000);
      expect(r.wordsShownAt(h.engine.now), words, reason: 'arrêté');
      expect(r.canBuzz(1), isFalse, reason: 'personne ne buzze pendant l\'arrêt');
      h.engine.buzz(1);
      expect(r.buzzTeam, isNull);
      h.engine.gmReady(); // Reprendre
      expect(r.awaitingResume, isFalse);
      expect(r.wordsShownAt(h.engine.now), words, reason: 'reprend là où il s\'était arrêté');
      h.wait(700);
      expect(r.wordsShownAt(h.engine.now), words + 1);
      expect(r.canBuzz(1), isTrue);
      expect(r.canBuzz(0), isFalse);
    });

    test('à un seul téléphone, la reprise est automatique (inchangé)', () {
      final h = _H(link: PartyLink.single);
      h.engine.startParty();
      h.engine.startRound();
      h.engine.buzz(0);
      h.engine.judge(correct: false);
      expect(h.engine.pitchRound.awaitingResume, isFalse);
    });
  });

  group('panneau du MJ', () {
    test('pause générale : tout est figé, la durée n\'est pas décomptée ; le ping-pong aussi', () {
      final h = _H(pitches: 0);
      h.engine.startParty();
      for (var i = 0; i < 2; i++) {
        h.engine.startRound();
        h.engine.next();
        h.engine.next();
      }
      h.engine.startRound();
      final r = h.engine.pingPongRound;
      h.engine.gmReady(); // Commencer
      h.wait(4000);
      expect(r.remainingMs(h.engine.now), 6000);
      h.engine.hold(true);
      expect(h.engine.held, isTrue);
      final frozen = h.engine.now;
      h.wait(30000);
      expect(h.engine.now, frozen, reason: 'l\'heure de la partie est figée');
      expect(r.remainingMs(h.engine.now), 6000, reason: 'chrono arrêté pendant la pause');
      h.engine.judge(correct: true); // rien ne passe pendant la pause
      expect(r.answers, 0);
      h.engine.hold(false);
      expect(h.engine.held, isFalse);
      expect(r.remainingMs(h.engine.now), 6000, reason: 'reprend où il s\'était arrêté');
      h.wait(2000);
      expect(r.remainingMs(h.engine.now), 4000);
    });

    test('correction de score : ±1, jamais sous zéro, enregistrée', () {
      final h = _H();
      h.engine.startParty();
      h.engine.adjustScore(0, 1);
      h.engine.adjustScore(0, 1);
      h.engine.adjustScore(1, -1);
      expect(h.engine.scores, [2, 0]);
      expect(h.engine.corrections.map((c) => (c.team, c.delta)), [(0, 1), (0, 1), (1, -1)]);
      expect(PartyAction.fromJson(const AdjustAction(5, 1, -1).toJson()), isA<AdjustAction>());
      expect(PartyAction.fromJson(const HoldAction(5, on: true).toJson()), isA<HoldAction>());
      expect(PartyAction.fromJson(const EndRoundAction(5).toJson()), isA<EndRoundAction>());
    });

    test('fin de manche immédiate, puis les 3 écrans de transition dans l\'ordre', () {
      final h = _H();
      h.engine.startParty();
      h.engine.startRound();
      h.engine.endRound();
      expect(h.engine.outro, 1, reason: 'Fin de la manche 1');
      expect(h.engine.finishedRoundNumber, 1);
      h.engine.startRound(); // pas pendant la transition
      expect(h.engine.round?.startedAtMs, isNull);
      h.engine.next();
      expect(h.engine.outro, 2, reason: 'récapitulatif des scores');
      h.engine.next();
      expect(h.engine.outro, 0);
      expect(h.engine.intro, isTrue, reason: 'annonce de la manche 2');
      h.engine.startRound();
      expect(h.engine.outro, 1, reason: 'manche 2 vide : elle finit aussitôt, nouvelle transition');
      expect(h.engine.finishedRoundNumber, 2);
    });

    test('à un seul téléphone, pas d\'écrans de transition (inchangé)', () {
      final h = _H(link: PartyLink.single);
      h.engine.startParty();
      h.engine.startRound();
      h.engine.endRound();
      expect(h.engine.outro, 0);
      expect(h.engine.intro, isTrue);
    });
  });

  group('manche 3 : points dégressifs selon l\'ordre d\'élimination', () {
    /// Un thème à [teams] équipes (un seul téléphone : le chrono part tout de suite).
    (PartyEngine, PingPongRound, ManualPartyClock) theme(int teams) {
      final clock = ManualPartyClock(1000000);
      final engine = PartyEngine(
        config: PartyConfig(
          mode: PartyMode.friends,
          players: teams + 1,
          teams: [for (var t = 0; t < teams; t++) PartyTeam('E$t', t)],
          gm: GmMode.dedicated,
          seed: 7,
        ),
        plan: PartyPlan(
          pitches: const [],
          choices: const [],
          themes: const [ThemeItem(id: 't', title: 'Thème', reference: ['Film'], family: false, aCompleter: false)],
          finals: [_pitch(12)],
        ),
        transport: LocalPartyTransport(clock: clock),
      );
      engine.startParty();
      engine.startRound();
      engine.next();
      engine.startRound();
      engine.next();
      engine.startRound();
      return (engine, engine.pingPongRound, clock);
    }

    test('2 équipes : rien ne change (0 et 3)', () {
      final (e, r, _) = theme(2);
      e.judge(correct: false); // E0 éliminée
      e.judge(correct: true); // E1 reste seule et répond juste
      expect(r.themeOver, isTrue);
      expect(r.themeScores, [0, 3]);
      expect(e.scores, [0, 3]);
      expect(r.themeRanking, [1, 0]);
    });

    test('3 équipes : 0, 1 et 3 (la dernière en jeu gagne 3)', () {
      final (e, r, _) = theme(3);
      e.judge(correct: false); // E0 : 1re éliminée
      e.judge(correct: false); // E1 : 2e éliminée
      expect(r.themeOver, isFalse, reason: 'E2 reste seule en jeu : elle tente sa chance');
      e.judge(correct: true);
      expect(r.themeOver, isTrue);
      expect(r.themeScores, [0, 1, 3]);
      expect(e.scores, [0, 1, 3]);
      expect(r.themeRanking, [2, 1, 0]);
    });

    test('4 équipes : 0, 1, 2 et 3 ; temps écoulé, film répété ou Faux du MJ éliminent pareil', () {
      final (e, r, clock) = theme(4);
      clock.advance(PartyRules.pingPongTurnMs + 100);
      e.timeout(0); // E0 : temps écoulé
      e.judge(correct: false); // E1 : film répété, jugé faux
      e.judge(correct: false); // E2 : faux
      expect(r.eliminated, [0, 1, 2]);
      e.judge(correct: true);
      expect(r.themeScores, [0, 1, 2, 3]);
      expect(e.scores, [0, 1, 2, 3]);
      expect(r.themeRanking, [3, 2, 1, 0]);
    });

    test('à 3 équipes, une bonne réponse puis deux éliminations : le survivant gagne 3', () {
      final (e, r, _) = theme(3);
      e.judge(correct: true); // E0 juste
      e.judge(correct: false); // E1 éliminée en premier
      e.judge(correct: false); // E2 éliminée en second : E0 reste seule
      expect(r.themeOver, isTrue);
      expect(r.winner, 0);
      expect(r.themeScores, [3, 0, 1]);
    });
  });

  group('écran de fin : répliques', () {
    test('chaque réplique exige film, année, source ; 11 de victoire et 11 de défaite (Cowork)', () {
      expect(kSoireeWinQuotes, hasLength(11));
      expect(kSoireeLoseQuotes, hasLength(11));
      for (final q in [...kSoireeWinQuotes, ...kSoireeLoseQuotes]) {
        expect(q.text, isNotEmpty);
        expect(q.film, isNotEmpty, reason: q.text);
        expect(q.year, greaterThan(1890), reason: q.text);
        expect(q.source, isNotEmpty, reason: q.text);
        expect(['fr', 'en'], contains(q.lang), reason: q.text);
      }
      expect(pickEndQuote(const [], seed: 1, team: 0, family: true, locale: 'fr'), isNull, reason: 'liste vide : seulement le titre');
    });

    test('tirage déterministe (graine + équipe), langue et public respectés', () {
      const quotes = [
        PartyEndQuote(text: 'a', film: 'F1', year: 2000, source: 's', lang: 'fr', family: true),
        PartyEndQuote(text: 'b', film: 'F2', year: 2001, source: 's', lang: 'fr', family: true),
        PartyEndQuote(text: 'c', film: 'F3', year: 2002, source: 's', lang: 'fr', family: false),
        PartyEndQuote(text: 'd', film: 'F4', year: 2003, source: 's', lang: 'en', family: true),
      ];
      for (var seed = 0; seed < 20; seed++) {
        final a = pickEndQuote(quotes, seed: seed, team: 1, family: true, locale: 'fr')!;
        expect(a, same(pickEndQuote(quotes, seed: seed, team: 1, family: true, locale: 'fr')!));
        expect(a.family, isTrue, reason: 'jamais de réplique « amis » en famille');
        expect(a.lang, 'fr');
      }
      expect(pickEndQuote(quotes, seed: 3, team: 0, family: true, locale: 'en')!.text, 'd');
    });
  });
}

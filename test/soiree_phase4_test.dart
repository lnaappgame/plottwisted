import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/enigmes_data.dart';
import 'package:cine_devinette/data/soiree_banks_data.dart';
import 'package:cine_devinette/data/soirees_data.dart';
import 'package:cine_devinette/soiree/party_actions.dart';
import 'package:cine_devinette/soiree/party_clock.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_rules.dart';
import 'package:cine_devinette/soiree/party_transport.dart';

// Retours du test du 21/11 (phase 4), côté moteur et contenu.

PitchQuestion _pitch(int words) => PitchQuestion(
      id: 'p$words',
      tokens: [for (var i = 0; i < words; i++) PitchToken('mot$i')],
      answer: 'TITANIC',
      year: '1997',
      family: false,
    );

PartyConfig _config(int teams, {PartyLink link = PartyLink.connected, GmMode gm = GmMode.rotating, int? players}) =>
    PartyConfig(
      mode: PartyMode.friends,
      players: players ?? teams * 2 + (gm == GmMode.dedicated ? 1 : 0),
      teams: [for (var t = 0; t < teams; t++) PartyTeam('Équipe $t', t)],
      gm: gm,
      seed: 7,
      link: link,
    );

class _H {
  _H({PartyLink link = PartyLink.connected, int pitches = 2, int themes = 1}) {
    clock = ManualPartyClock(1000000);
    transport = LocalPartyTransport(clock: clock);
    engine = PartyEngine(
      config: _config(2, link: link),
      plan: PartyPlan(
        pitches: [for (var i = 0; i < pitches; i++) _pitch(9)],
        choices: const [],
        themes: [
          for (var i = 0; i < themes; i++)
            const ThemeItem(id: 't', title: 'Thème', reference: ['Film'], family: false, aCompleter: false),
        ],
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
  group('configuration à peu de joueurs', () {
    test('un MJ dédié n\'est possible qu\'à partir de 3 joueurs, avec au moins une équipe de 1 joueur par équipe', () {
      expect(PartyConfig.offersDedicatedGm(1), isFalse);
      expect(PartyConfig.offersDedicatedGm(2), isFalse);
      expect(PartyConfig.offersDedicatedGm(3), isTrue);
      expect(PartyConfig.offersDedicatedGm(4), isFalse, reason: 'nombre pair : le rôle tourne');
      // 3 équipes : il faut au moins 4 joueurs (5 pour rester impair).
      expect(PartyConfig.offersDedicatedGm(3, teamCount: 3), isFalse);
      expect(PartyConfig.offersDedicatedGm(5, teamCount: 3), isTrue);
    });

    test('à 2 joueurs : 2 équipes d\'un joueur, jamais de MJ dédié', () {
      expect(_config(2, players: 2).isValid, isTrue);
      final withGm = _config(2, gm: GmMode.dedicated, players: 2);
      expect(withGm.error, PartyConfigError.tooFewPlayers);
      expect(_config(2, gm: GmMode.dedicated, players: 3).isValid, isTrue);
      expect(PartyConfig.minPlayersFor(2, GmMode.dedicated), 3);
    });
  });

  group('manche 1 : chrono de réponse de 10 s', () {
    test('à 0, la main passe comme pour une mauvaise réponse', () {
      final h = _H();
      h.engine.startParty();
      h.engine.startRound();
      final r = h.engine.pitchRound;
      h.wait(1000);
      h.engine.buzz(0);
      expect(r.buzzTeam, 0);
      expect(r.answerRemainingMs(h.engine.now), 10000);
      h.wait(4000);
      expect(r.answerRemainingMs(h.engine.now), 6000);
      h.engine.timeout(0); // trop tôt : ignoré
      expect(r.buzzTeam, 0);
      h.wait(6000);
      expect(r.answerRemainingMs(h.engine.now), 0);
      h.engine.timeout(1); // ce n'est pas l'équipe qui répond : ignoré
      expect(r.buzzTeam, 0);
      h.engine.timeout(0);
      expect(r.buzzTeam, isNull);
      expect(r.locked, {0});
      expect(r.canBuzz(0), isFalse);
      expect(r.canBuzz(1), isTrue, reason: 'la main passe à l\'autre équipe');
      expect(h.engine.scores, [0, 0]);
    });

    test('le maître du jeu (ou l\'équipe qui valide) peut trancher avant la fin', () {
      final h = _H();
      h.engine.startParty();
      h.engine.startRound();
      h.engine.buzz(1);
      h.wait(8000);
      h.engine.judge(correct: true);
      expect(h.engine.scores[1], greaterThan(0));
      h.wait(5000);
      h.engine.timeout(1); // trop tard : la question est déjà résolue
      expect(h.engine.scores[1], greaterThan(0));
    });

    test('les deux autres équipes bloquées : personne ne gagne', () {
      final h = _H();
      h.engine.startParty();
      h.engine.startRound();
      for (final t in [0, 1]) {
        h.engine.buzz(t);
        h.wait(PartyRules.pitchAnswerMs);
        h.engine.timeout(t);
      }
      expect(h.engine.pitchRound.result?.team, isNull);
      expect(h.engine.pitchRound.resolved, isTrue);
    });
  });

  group('manche 3 : annonce du thème', () {
    test('en connecté, rien ne démarre avant « Commencer »', () {
      final h = _H();
      h.engine.startParty();
      for (var i = 0; i < 3; i++) {
        h.engine.startRound();
        if (i < 2) {
          h.engine.skip();
          h.engine.next();
          h.engine.skip();
          h.engine.next();
        }
      }
      expect(h.engine.stage, PartyStage.round3);
      final r = h.engine.pingPongRound;
      expect(r.awaitingStart, isTrue);
      expect(r.remainingMs(h.engine.now), PartyRules.pingPongTurnMs, reason: 'chrono à l\'arrêt');
      h.wait(60000);
      expect(r.remainingMs(h.engine.now), PartyRules.pingPongTurnMs);
      h.engine.timeout(r.currentTeam);
      h.engine.judge(correct: true);
      h.engine.skip();
      expect(r.awaitingStart, isTrue);
      expect(r.answers, 0);
      expect(r.themeOver, isFalse);
      h.engine.gmReady(); // « Commencer »
      expect(r.awaitingStart, isFalse);
      expect(r.remainingMs(h.engine.now), PartyRules.pingPongTurnMs, reason: 'le premier chrono part maintenant');
      h.wait(3000);
      expect(r.remainingMs(h.engine.now), 7000);
    });

    test('sur un seul téléphone, la manche 3 démarre tout de suite, comme avant', () {
      final h = _H(link: PartyLink.single);
      h.engine.startParty();
      for (var i = 0; i < 3; i++) {
        h.engine.startRound();
        if (i < 2) {
          h.engine.skip();
          h.engine.next();
          h.engine.skip();
          h.engine.next();
        }
      }
      expect(h.engine.pingPongRound.awaitingStart, isFalse);
    });
  });

  group('manche 2 : anecdote et suggestion de lecture', () {
    test('l\'anecdote vient du contenu de Cowork ; sans anecdote, pas de carte', () {
      final withNote = kChoiceBank.where((c) => c.anecdote.isNotEmpty).toList();
      expect(withNote, isNotEmpty);
      expect(kChoiceBank.firstWhere((c) => c.id == 'm2-01').anecdote, isEmpty);
      final item = resolveChoice(kChoiceBank.firstWhere((c) => c.id == 'm2-07'), 'fr', seed: 3);
      expect(item.anecdote, contains('Stirb'));
      expect(resolveChoice(kChoiceBank.firstWhere((c) => c.id == 'm2-01'), 'fr', seed: 3).anecdote, isEmpty);
    });

    test('suggestion : accent québécois pour un titre québécois, sinon tirée de la graine, la même partout', () {
      for (final c in kChoiceBank.where((c) => isQuebecQuestion(c.question))) {
        expect(readingTip(seed: 5, id: c.id, question: c.question, locale: 'fr'), 'avec l\'accent québécois (si tu oses)');
      }
      expect(kReadingTips, hasLength(12));
      final tips = <String>{};
      for (var seed = 0; seed < 40; seed++) {
        final a = readingTip(seed: seed, id: 'm2-07', question: 'Q', locale: 'fr');
        expect(a, readingTip(seed: seed, id: 'm2-07', question: 'Q', locale: 'fr'));
        expect(kReadingTips.map((t) => t.$1), contains(a));
        tips.add(a);
      }
      expect(tips.length, greaterThan(3));
      expect(readingTip(seed: 1, id: 'x', question: 'Au Québec, …', locale: 'en'), contains('Québécois'));
    });
  });

  group('finale : pitchs des énigmes de la semaine', () {
    test('de 160 à 200 caractères, un par public et par soirée, tous différents', () {
      final answers = <String>[];
      for (final s in kSoirees.where((s) => s.id != 'noel')) {
        expect(s.finalEnigmas, hasLength(2), reason: '${s.id} : un famille, un amis');
        expect(s.finalEnigmas.where((e) => e.family), hasLength(1), reason: s.id);
        for (final e in s.finalEnigmas) {
          final base = kEnigmes.firstWhere((b) => b.sujet == e.baseSubject);
          expect(base.texte.length, inInclusiveRange(160, 200), reason: '${s.id} ${e.baseSubject}');
          answers.add(base.sujet);
        }
      }
      expect(answers.toSet().length, answers.length, reason: 'jamais la même énigme d\'une soirée à l\'autre');
    });

    test('Noël : NF-1 et NF-2 gardées (longueur signalée à Cowork)', () {
      final noel = kSoirees.last;
      final lengths = {for (final e in noel.finalEnigmas) e.id: e.text.length};
      // ignore: avoid_print
      print('Longueurs NF : $lengths');
      expect(lengths.keys, ['nf-1', 'nf-2']);
    });
  });

  group('actions : mêmes types et champs qu\'avant (règles Firestore inchangées)', () {
    test('le lancer commun, « Commencer » et le chrono de la manche 1 réutilisent roll, gmReady et timeout', () {
      const allowedKeys = {'type', 'at', 'by', 'team', 'correct', 'bonus', 'choice', 'd1', 'd2', 'text'};
      const allowedTypes = {
        'startParty', 'startRound', 'next', 'buzz', 'judge', 'skip', 'gmReady', 'choose', 'timeout', 'roll', 'propose', 'pause',
      };
      final h = _H();
      final sent = <PartyAction>[];
      h.transport.actions.listen(sent.add);
      h.engine.startParty();
      h.engine.startRound();
      h.engine.buzz(0);
      h.engine.timeout(0);
      h.engine.gmReady();
      h.engine.rollDice();
      for (final a in sent) {
        expect(allowedTypes, contains(a.type));
        expect(allowedKeys.containsAll(a.toJson().keys), isTrue, reason: a.type);
      }
      expect(sent.whereType<RollDiceAction>().single.team, 0);
    });
  });
}

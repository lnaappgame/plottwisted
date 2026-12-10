import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/soiree_banks_data.dart';
import 'package:cine_devinette/data/soiree_finales_data.dart';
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
  group('configuration : 3 joueurs minimum, maître du jeu obligatoire', () {
    test('MJ dédié possible dès 3 joueurs, avec un joueur par équipe une fois le MJ retiré', () {
      expect(PartyConfig.offersDedicatedGm(2), isFalse);
      expect(PartyConfig.offersDedicatedGm(3), isTrue);
      expect(PartyConfig.offersDedicatedGm(4), isTrue);
      expect(PartyConfig.offersDedicatedGm(3, teamCount: 3), isFalse);
      expect(PartyConfig.offersDedicatedGm(4, teamCount: 3), isTrue);
    });

    test('à 2 joueurs : impossible de lancer (3 minimum, dont un MJ)', () {
      expect(PartyConfig.minPlayers, 3);
      expect(_config(2, gm: GmMode.dedicated, players: 2).error, PartyConfigError.tooFewPlayers);
      expect(_config(2, gm: GmMode.dedicated, players: 3).isValid, isTrue);
      expect(PartyConfig.minPlayersFor(2), 3);
      expect(PartyConfig.minPlayersFor(3), 4);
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
        while (h.engine.outro > 0) {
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
        while (h.engine.outro > 0) {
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
      // Lot 3 bis : chaque question de manche 2 porte son anecdote « Le saviez-vous ? ».
      expect(withNote, hasLength(kChoiceBank.length));
      expect(kChoiceBankNoel.every((c) => c.anecdote.isNotEmpty), isTrue);
      final item = resolveChoice(kChoiceBank.firstWhere((c) => c.id == 'm2-07'), 'fr', seed: 3);
      expect(item.anecdote, contains('Hans'));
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
    test('de 160 à 200 caractères, 5 par public et par soirée (Cowork), tous différents', () {
      final answers = <String>[];
      for (final s in kSoirees.where((s) => s.id != 'noel')) {
        expect(s.finalEnigmas, hasLength(10), reason: '${s.id} : 5 famille, 5 amis');
        expect(s.finalEnigmas.where((e) => e.family), hasLength(5), reason: s.id);
        for (final e in s.finalEnigmas) {
          expect(e.baseSubject, isEmpty, reason: '${e.id} : texte de Cowork, plus l\'énigme de la semaine');
          expect(e.text.length, inInclusiveRange(160, 200), reason: '${s.id} ${e.id}');
          expect(e.trap, isNotEmpty, reason: '${e.id} : un nom piégé');
          answers.add(e.answer);
        }
      }
      expect(answers, hasLength(30));
      expect(answers.toSet().length, answers.length, reason: 'jamais la même énigme d\'une soirée à l\'autre');
    });

    test('le MJ voit 4 énigmes sur 5, selon la graine, pour chaque soirée et chaque public', () {
      for (final s in kSoirees.where((s) => s.id != 'noel')) {
        for (final family in [true, false]) {
          final sets = <String>{};
          for (var seed = 0; seed < 40; seed++) {
            final cfg = PartyConfig(
              mode: family ? PartyMode.family : PartyMode.friends,
              players: 4,
              teams: [PartyTeam('A', 0), PartyTeam('B', 1), PartyTeam('C', 2)],
              gm: GmMode.dedicated,
              seed: seed,
              link: PartyLink.connected,
              locale: 'fr',
            );
            final finals = PartyPlan.build(s, cfg).finals;
            expect(finals, hasLength(4), reason: s.id);
            expect({for (final q in finals) q.answer}, hasLength(4));
            expect(finals.every((q) => q.family == family), isTrue, reason: s.id);
            sets.add(finals.map((q) => q.answer).join('|'));
          }
          expect(sets.length, greaterThan(1), reason: '${s.id} : la graine change le choix');
        }
      }
    });

    test('réponses supplémentaires montrées au MJ : Sonic et Ocean\'s 11 seulement', () {
      final all = [for (final s in kSoirees) ...s.finalEnigmas];
      final withAlso = {for (final e in all) if (e.alsoAccepted.isNotEmpty) e.answer: e.alsoAccepted};
      expect(withAlso, {'SONIC, LE FILM': ['Sonic'], "OCEAN'S ELEVEN": ["Ocean's 11"]});
      final sonic = all.firstWhere((e) => e.answer == 'SONIC, LE FILM');
      expect(resolveFinalEnigma(sonic, 'fr').alsoAccepted, ['Sonic']);
    });

    test('note de Cowork gardée : voix française de Jamel Debbouze (F-02, F-08, F-09)', () {
      final all = [for (final s in kSoirees) ...s.finalEnigmas];
      for (final id in ['sf-f-02', 'sf-f-08', 'sf-f-09']) {
        expect(all.firstWhere((e) => e.id == id).note, contains('voix française'), reason: id);
      }
    });

    test('dernier indice : Apollo 13, les chiffres se révèlent comme des lettres', () {
      final apollo = kFinalesSoiree3.firstWhere((e) => e.answer == 'APOLLO 13');
      expect(PartyRules.letterCount(apollo.answer), 8, reason: '6 lettres + 2 chiffres');
      final order = PartyRules.revealOrder(apollo.answer, 5);
      expect(order, hasLength(8));
      expect(PartyRules.mask(apollo.answer, order, 0), '______ __');
      expect(PartyRules.mask(apollo.answer, order, 8), 'APOLLO 13');
      final digits = [for (var i = 0; i < apollo.answer.length; i++) if (RegExp(r'\d').hasMatch(apollo.answer[i])) i];
      expect(order.toSet().containsAll(digits), isTrue);
      for (var n = 1; n < 8; n++) {
        final m = PartyRules.mask(apollo.answer, order, n);
        expect(m[6], ' ', reason: 'l\'espace est donné d\'office');
        expect('_'.allMatches(m).length, 8 - n);
      }
    });

    test('Noël : NF-1 à NF-5 de Cowork, 160 à 200 caractères', () {
      final noel = kSoirees.last;
      final lengths = {for (final e in noel.finalEnigmas) e.id: e.text.length};
      expect(lengths.keys, ['nf-1', 'nf-2', 'nf-3', 'nf-4', 'nf-5']);
      for (final e in lengths.entries) {
        expect(e.value, inInclusiveRange(160, 200), reason: e.key);
      }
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

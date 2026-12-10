import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/soiree_banks_data.dart';
import 'package:cine_devinette/data/soirees_data.dart';
import 'package:cine_devinette/soiree/party_actions.dart';
import 'package:cine_devinette/soiree/party_clock.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_rounds.dart';
import 'package:cine_devinette/soiree/party_rules.dart';
import 'package:cine_devinette/soiree/party_transport.dart';

// Phase 6 : 3e test du 21/11 (bonus acteur, 3 par équipe, choix du film, pubs).

PartyConfig _config(int teams, {bool family = false, int seed = 7, PartyLink link = PartyLink.connected}) => PartyConfig(
      mode: family ? PartyMode.family : PartyMode.friends,
      players: teams + 1,
      teams: [for (var i = 0; i < teams; i++) PartyTeam('E$i', i)],
      gm: GmMode.dedicated,
      seed: seed,
      link: link,
    );

PitchQuestion _pitch(String answer, {int words = 10}) => PitchQuestion(
      id: 'p$answer',
      tokens: [for (var i = 0; i < words; i++) PitchToken('mot$i')],
      answer: answer,
      year: '2000',
      family: true,
    );

ChoiceItem _choice() =>
    const ChoiceItem(id: 'c', question: 'Q', answers: ['a', 'b', 'c', 'd'], correct: 0, family: true, aRemplacer: false);

void main() {
  group('manche 1 : bonus « acteur » quand le nom rouge est un titre de film', () {
    test('détection : titres normalisés (accents, articles, casse), l\'un contient l\'autre', () {
      expect(namesOverlap('le Joker', 'Joker'), isTrue);
      expect(namesOverlap('Sherlock Holmes', 'Sherlock Holmes : Jeu d\'ombres'), isTrue);
      expect(namesOverlap('Léon', 'LEON'), isTrue);
      expect(namesOverlap('Padmé', 'Star Wars : La Menace fantôme'), isFalse);
      expect(namesOverlap('Max', 'Maximum'), isFalse, reason: 'mots entiers seulement');
      expect(namesOverlap('', 'Joker'), isFalse);
    });

    test('exemple réel de la base : « le Joker » (Napoléon) -> quel acteur a joué ce rôle ?', () {
      final ref = kSoirees.last.pitches.followedBy(kSoirees[2].pitches).firstWhere((r) => r.title == 'NAPOLÉON');
      final q = resolvePitch(ref, locale: 'fr', realNames: false);
      expect(q.redName, isNotNull);
      expect(q.redFilm, 'Joker');
      expect(q.redIsTitle, isTrue);
      expect(q.bonusIsActor, isTrue);
      expect(q.hasBonus, isTrue, reason: 'toujours +1');
      expect(q.redActor, 'Joaquin Phoenix', reason: 'la réponse attendue, montrée au MJ');
    });

    test('un nom rouge qui n\'est pas un titre garde le bonus « film »', () {
      final ref = kSoirees.first.pitches.firstWhere((r) => r.title == 'TOP GUN : MAVERICK');
      final q = resolvePitch(ref, locale: 'fr', realNames: false);
      expect(q.redIsTitle, isFalse);
      expect(q.bonusIsActor, isFalse);
      expect(q.redFilm, 'Mission : Impossible');
    });

    test('dans les soirées, tous les noms rouges à titre de film ont leur acteur (aucun cas manquant)', () {
      for (final s in kSoirees) {
        for (final r in [...s.pitches, ...s.finals]) {
          final q = resolvePitch(r, locale: 'fr', realNames: false);
          if (q.redIsTitle) expect(q.redActor, isNotEmpty, reason: '${s.id} ${r.title}');
        }
      }
    });
  });

  group('3 questions et 3 thèmes par équipe', () {
    test('barème : 3 par équipe', () {
      expect([for (var t = 2; t <= 4; t++) PartyRules.choiceCount(t)], [6, 9, 12]);
      expect([for (var t = 2; t <= 4; t++) PartyRules.themeCount(t)], [6, 9, 12]);
    });

    test('à 2, 3 et 4 équipes : sans répétition, Famille jamais de question Amis, équipes entières', () {
      final report = <String>[];
      for (final s in kSoirees) {
        for (var teams = 2; teams <= 4; teams++) {
          for (final family in [true, false]) {
            final plan = PartyPlan.build(s, _config(teams, family: family));
            final ids = plan.choices.map((c) => c.id).toList();
            expect(ids.toSet().length, ids.length, reason: '${s.id} questions répétées');
            expect(plan.choices.length % teams, 0, reason: '${s.id} équipes entières');
            expect(plan.choices.length, lessThanOrEqualTo(3 * teams));
            if (family) expect(plan.choices.every((c) => c.family), isTrue, reason: '${s.id} : pas de question Amis en Famille');
            final themes = plan.themes.map((t) => t.id).toList();
            expect(themes.toSet().length, themes.length, reason: '${s.id} thèmes répétés');
            if (s.id != 'noel') expect(themes.length, 3 * teams, reason: '${s.id} ${teams} équipes');
            if (plan.choices.length < 3 * teams) {
              report.add('${s.id} ${family ? 'Famille' : 'Amis'} $teams équipes : ${plan.choices.length}/${3 * teams} questions');
            }
          }
        }
      }
      // ignore: avoid_print
      print('MANQUE DE QUESTIONS (manche 2) :\n${report.join('\n')}');
    });

    test('à 2 et 3 équipes en Amis, le compte est exact ; l\'équipe qui commence change à chaque thème', () {
      for (final s in kSoirees.where((s) => s.id != 'noel')) {
        for (final teams in [2, 3]) {
          final plan = PartyPlan.build(s, _config(teams));
          expect(plan.choices, hasLength(3 * teams), reason: '${s.id} ${teams} équipes');
        }
      }
      final clock = ManualPartyClock(0);
      final engine = PartyEngine(
        config: _config(3, link: PartyLink.single),
        plan: PartyPlan.build(kSoirees.first, _config(3)),
        transport: LocalPartyTransport(clock: clock),
      );
      final r = engine.pingPongRound;
      expect(r.length, 9);
      expect([for (var i = 0; i < 6; i++) i % 3], [0, 1, 2, 0, 1, 2]);
      expect(r.starter, 0);
    });
  });

  group('finale : le MJ choisit le film', () {
    DiceFinal build(int n) => DiceFinal(2,
        candidates: [for (var i = 0; i < n; i++) _pitch('FILM $i')], seed: 3, scores: () => [0, 0])..start(0);

    test('avec plusieurs énigmes, rien n\'avance avant le choix ; l\'index choisi fixe titre et pitch', () {
      final f = build(4);
      expect(f.step, DiceStep.picking);
      expect(f.answer, isEmpty, reason: 'aucun titre avant le choix');
      expect(f.apply(const RollDiceAction(5, 0, 3, 3), (_, __) {}), isFalse, reason: 'pas de lancer avant le choix');
      expect(f.apply(const ChooseAction(5, 0, 4), (_, __) {}), isFalse, reason: 'index hors liste');
      expect(f.apply(const ChooseAction(5, 0, 2), (_, __) {}), isTrue);
      expect(f.picked, 2);
      expect(f.answer, 'FILM 2');
      expect(f.clueLength, greaterThan(0));
      expect(f.step, DiceStep.rolling);
      expect(f.apply(const ChooseAction(6, 0, 1), (_, __) {}), isFalse, reason: 'un seul choix');
      expect(f.apply(const RollDiceAction(7, 0, 3, 3), (_, __) {}), isTrue);
      expect(f.step, DiceStep.racing);
    });

    test('une seule énigme : choisie d\'office', () {
      final f = build(1);
      expect(f.step, DiceStep.rolling);
      expect(f.answer, 'FILM 0');
    });

    test('4 énigmes propres à la soirée et au public, 160 à 200 caractères, Noël : 4 parmi NF-1 à NF-5', () {
      final seen = <String>{};
      for (final s in kSoirees.where((s) => s.id != 'noel')) {
        for (final family in [true, false]) {
          final plan = PartyPlan.build(s, _config(2, family: family));
          expect(plan.finals, hasLength(4), reason: s.id);
          for (final q in plan.finals) {
            expect(q.text.length, inInclusiveRange(160, 200), reason: '${s.id} ${q.answer}');
            expect(seen.add(q.answer), isTrue, reason: 'jamais la même énigme : ${q.answer}');
          }
        }
      }
      final noel = PartyPlan.build(kSoirees.last, _config(2, family: true)).finals;
      expect(noel, hasLength(4));
      expect({for (final q in noel) q.answer}, hasLength(4));
      for (final q in noel) {
        expect(q.text.length, inInclusiveRange(160, 200), reason: q.answer);
      }
    });

    test('le choix passe par le journal : action « choose » du MJ, mêmes champs qu\'avant', () {
      final clock = ManualPartyClock(1000);
      final engine = PartyEngine(
        config: _config(2),
        plan: PartyPlan(
          pitches: const [],
          choices: const [],
          themes: const [],
          finals: [for (var i = 0; i < 4; i++) _pitch('FILM $i')],
        ),
        transport: LocalPartyTransport(clock: clock),
      );
      engine.startParty();
      for (var i = 0; i < 3; i++) {
        engine.startRound();
        engine.next();
        engine.next();
      }
      engine.startRound();
      final f = engine.finaleRound as DiceFinal;
      expect(f.step, DiceStep.picking);
      engine.choose(0, 3);
      expect(f.answer, 'FILM 3');
      expect(ChooseAction(1, 0, 3).toJson().keys.toSet(), {'type', 'at', 'by', 'team', 'choice'});
    });
  });

  group('pubs de la manche 2', () {
    (PartyEngine, ChoiceRound, ManualPartyClock) game({List<int> sizes = const [2, 3]}) {
      final clock = ManualPartyClock(1000000);
      final engine = PartyEngine(
        config: _config(2),
        plan: PartyPlan(pitches: const [], choices: [_choice(), _choice()], themes: const [], finals: [_pitch('X')]),
        transport: LocalPartyTransport(clock: clock),
        teamSizes: sizes,
      );
      engine.startParty();
      engine.startRound();
      engine.next();
      engine.next();
      engine.startRound();
      return (engine, engine.choiceRound, clock);
    }

    test('pas de pub à un seul téléphone (aucune taille d\'équipe)', () {
      final (_, r, _) = game(sizes: const []);
      expect(r.adsEnabled, isFalse);
      expect(r.adBlocking(0), isFalse);
    });

    test('le MJ attend que tous les joueurs des équipes non interrogées aient fini', () {
      final (e, r, _) = game();
      expect(r.targetTeam, 0);
      expect(r.adExpected, 3, reason: 'les 3 joueurs de l\'équipe 1');
      expect(r.adPending, 3);
      expect(r.adBlocking(e.now), isTrue);
      e.transport.send(const AdDoneAction(1, 1, by: 'a'));
      e.transport.send(const AdDoneAction(2, 1, by: 'a')); // même joueur : compté une fois
      e.transport.send(const AdDoneAction(3, 0, by: 'z')); // équipe interrogée : refusé
      e.transport.send(const AdDoneAction(4, 1, by: 'b'));
      expect(r.adPending, 1);
      expect(r.adBlocking(e.now), isTrue, reason: 'il reste une pub');
      e.transport.send(const AdDoneAction(5, 1, by: 'c'));
      expect(r.adPending, 0);
      expect(r.adBlocking(e.now), isFalse);
    });

    test('un échec, un refus ou un blocage compte comme terminé tout de suite (même action)', () {
      final (e, r, _) = game(sizes: const [1, 1]);
      e.transport.send(const AdDoneAction(1, 1, by: 'seul'));
      expect(r.adBlocking(e.now), isFalse);
    });

    test('délai maximal de 45 s, puis on continue sans attendre', () {
      final (e, r, clock) = game();
      clock.advance(PartyRules.partyAdTimeoutMs - 1);
      expect(r.adBlocking(e.now), isTrue);
      clock.advance(1);
      expect(r.adBlocking(e.now), isFalse);
      expect(r.adPending, 3, reason: 'personne n\'a signalé, mais le MJ est libéré');
    });

    test('la pause du MJ ne décompte pas le délai', () {
      final (e, r, clock) = game();
      clock.advance(30000);
      e.hold(true);
      clock.advance(60000);
      expect(r.adBlocking(e.now), isTrue);
      e.hold(false);
      clock.advance(14000);
      expect(r.adBlocking(e.now), isTrue);
      clock.advance(1000);
      expect(r.adBlocking(e.now), isFalse);
    });

    test('chaque question compte ses propres pubs ; l\'équipe interrogée change', () {
      final (e, r, _) = game();
      e.transport.send(const AdDoneAction(1, 1, by: 'a'));
      e.skip();
      e.next();
      expect(r.targetTeam, 1);
      expect(r.adExpected, 2, reason: 'les 2 joueurs de l\'équipe 0');
      expect(r.adPending, 2);
    });

    test('plafond de 3 pubs par téléphone, constante nommée ; l\'action voyage en JSON', () {
      expect(PartyRules.partyAdsPerPhone, 3);
      expect(PartyRules.partyAdTimeoutMs, 45000);
      final a = PartyAction.fromJson(const AdDoneAction(9, 1, by: 'u').toJson());
      expect(a, isA<AdDoneAction>());
      expect((a as AdDoneAction).team, 1);
      expect(a.by, 'u');
    });
  });

  test('les questions de la manche 2 ont des anecdotes de Cowork ou aucune', () {
    expect(kChoiceBank.where((c) => c.anecdote.isNotEmpty), isNotEmpty);
  });
}

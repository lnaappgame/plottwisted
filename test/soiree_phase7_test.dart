import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/soiree_banks_data.dart';
import 'package:cine_devinette/data/soiree_end_quotes.dart';
import 'package:cine_devinette/data/soiree_fake_ads_data.dart';
import 'package:cine_devinette/data/soiree_noel_data.dart';
import 'package:cine_devinette/data/soirees_data.dart';
import 'package:cine_devinette/models/puzzle.dart';
import 'package:cine_devinette/soiree/party_clock.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_rules.dart';
import 'package:cine_devinette/soiree/party_transport.dart';
import 'package:cine_devinette/theme/app_theme.dart';
import 'package:cine_devinette/widgets/party_joke_ad.dart';

// Phase 7 : contenu Cowork du 21/11 (stocks, répartition, Noël, répliques) et
// « vraies fausses pubs » entre les manches.

PartyConfig _config(int teams, {bool family = false, int seed = 7, String locale = 'fr', PartyLink link = PartyLink.connected}) =>
    PartyConfig(
      mode: family ? PartyMode.family : PartyMode.friends,
      players: teams + 1,
      teams: [for (var i = 0; i < teams; i++) PartyTeam('E$i', i)],
      gm: GmMode.dedicated,
      seed: seed,
      link: link,
      locale: locale,
    );

final _regular = kSoirees.where((s) => s.id != 'noel').toList();

void main() {
  group('stocks de Cowork', () {
    test('manche 2 : 60 questions (36 Famille, 24 Amis), bonne réponse en A, anecdote et source partout', () {
      expect(kChoiceBank, hasLength(60));
      expect(kChoiceBank.where((c) => c.family), hasLength(36));
      expect(kChoiceBank.where((c) => !c.family), hasLength(24));
      expect({for (final c in kChoiceBank) c.id}, hasLength(60));
      for (final c in [...kChoiceBank, ...kChoiceBankNoel]) {
        expect(c.correct, 0, reason: c.id);
        expect(c.answers, hasLength(4), reason: c.id);
        expect(c.answers.toSet(), hasLength(4), reason: c.id);
        expect(c.anecdote, isNotEmpty, reason: c.id);
        expect(c.source, isNotEmpty, reason: c.id);
        expect(c.film, isNotEmpty, reason: c.id);
        expect(c.answers.join().contains('**'), isFalse, reason: c.id);
      }
    });

    test('M2-06 et M2-17 remplacées par M2-31 et M2-32 ; les fausses réponses sont les versions « folles »', () {
      final ids = {for (final c in kChoiceBank) c.id};
      expect(ids, isNot(contains('m2-06')));
      expect(ids, isNot(contains('m2-17')));
      final m231 = kChoiceBank.firstWhere((c) => c.id == 'm2-31');
      expect(m231.question, contains('Edna Mode'));
      expect(m231.answers.first, 'Brad Bird, le réalisateur du film');
      final m232 = kChoiceBank.firstWhere((c) => c.id == 'm2-32');
      expect(m232.answers.first, '23 millions');
      final m201 = kChoiceBank.firstWhere((c) => c.id == 'm2-01');
      expect(m201.answers, ['Fiction pulpeuse', 'Fiction sans pépins', 'Jus de fiction avec pulpe', 'Fiction à la pulpe d\'orange']);
      expect(m201.anecdote, contains('hamburger'));
    });

    test('ping-pong : 37 thèmes (20 Famille, 17 Amis), il manque 3 thèmes Amis ; Noël : 12 thèmes', () {
      expect(kThemeBank, hasLength(37));
      expect(kThemeBank.where((t) => t.family), hasLength(20));
      expect(kThemeBank.where((t) => !t.family), hasLength(17));
      expect(kThemeBankNoel, hasLength(12));
      expect({for (final t in [...kThemeBank, ...kThemeBankNoel]) t.id}, hasLength(49));
      final ids = kThemeBankNoel.map((t) => t.id).toList();
      expect(ids, [for (var i = 1; i <= 12; i++) 'n3-${i.toString().padLeft(2, '0')}']);
      // N3-05 attend toujours des noms d'acteurs.
      expect(kThemeBankNoel.firstWhere((t) => t.id == 'n3-05').byActor, isTrue);
      expect(kThemeBankNoel.where((t) => t.byActor), hasLength(1));
      for (final t in [...kThemeBank, ...kThemeBankNoel]) {
        expect(t.source, isNotEmpty, reason: t.id);
        expect(t.reference, isNotEmpty, reason: t.id);
      }
    });

    test('N3-05 : les réponses restent des noms d\'acteurs dans la partie', () {
      final noel = kSoirees.last;
      for (var seed = 0; seed < 20; seed++) {
        final plan = PartyPlan.build(noel, _config(4, family: true, seed: seed));
        final santa = plan.themes.where((t) => t.id == 'n3-05');
        for (final t in santa) {
          expect(t.byActor, isTrue);
          expect(t.reference, contains('Tim Allen (Super Noël)'));
        }
      }
    });
  });

  group('répartition dans les 3 soirées', () {
    test('chaque soirée : 12 questions Famille + 8 Amis, aucune question d\'une soirée à l\'autre', () {
      final all = <String>[];
      for (final s in _regular) {
        expect(s.choices.where((c) => c.family), hasLength(12), reason: s.id);
        expect(s.choices.where((c) => !c.family), hasLength(8), reason: s.id);
        all.addAll(s.choices.map((c) => c.id));
      }
      expect(all.toSet(), hasLength(60));
      expect(all.toSet(), {for (final c in kChoiceBank) c.id}, reason: 'tout le stock est réparti');
    });

    test('3 questions et 3 thèmes par équipe jusqu\'à 4 équipes, dans les deux publics', () {
      for (final s in kSoirees) {
        for (var teams = 2; teams <= 4; teams++) {
          for (final family in [true, false]) {
            final plan = PartyPlan.build(s, _config(teams, family: family));
            final reason = '${s.id} $teams équipes famille=$family';
            expect(plan.choices, hasLength(3 * teams), reason: reason);
            // Noël en Famille : 11 thèmes (N3-10 est un thème Amis) ; à 4 équipes il en manque un.
            final expectedThemes = (s.id == 'noel' && family) ? (3 * teams).clamp(0, 11) : 3 * teams;
            expect(plan.themes, hasLength(expectedThemes), reason: reason);
            if (family) {
              expect(plan.choices.every((c) => c.family), isTrue, reason: 'jamais de question Amis en Famille : $reason');
              expect(plan.themes.every((t) => t.family), isTrue, reason: 'jamais de thème Amis en Famille : $reason');
            }
            expect(plan.choices.map((c) => c.id).toSet(), hasLength(plan.choices.length), reason: reason);
            expect(plan.themes.map((t) => t.id).toSet(), hasLength(plan.themes.length), reason: reason);
          }
        }
      }
    });

    test('en Amis, les questions Amis passent d\'abord, complétées par des questions Famille (jamais l\'inverse)', () {
      for (final s in _regular) {
        final plan = PartyPlan.build(s, _config(4));
        expect(plan.choices.where((c) => !c.family), hasLength(8), reason: s.id);
        expect(plan.choices.where((c) => c.family), hasLength(4), reason: s.id);
      }
    });

    test('contrainte de Cowork : deux questions sur le même film ne tombent jamais le même soir', () {
      // Les paires nommées par Cowork.
      const pairs = [
        ['m2-54', 'm2-60'], // Piège de cristal
        ['m2-52', 'm2-55'], // Les Dents de la mer
        ['m2-45', 'm2-46'], // Le Monde de Nemo
        ['m2-10', 'm2-32'], // Là-haut
        ['m2-35', 'm2-36'], // Monstres et Cie
        ['m2-37', 'm2-38'], // E.T.
        ['m2-39', 'm2-40'], // Star Wars
        ['m2-41', 'm2-42'], // SOS Fantômes
        ['m2-43', 'm2-44'], // Retour vers le futur
        ['m2-48', 'm2-49'], // Le Roi lion
      ];
      String soireeOf(String id) => _regular.firstWhere((s) => s.choices.any((c) => c.id == id)).id;
      for (final p in pairs) {
        expect(soireeOf(p[0]), isNot(soireeOf(p[1])), reason: '${p[0]} et ${p[1]}');
      }
      // Et toutes les autres : un film (ou une licence) n'apparaît qu'une fois par soirée.
      for (final s in _regular) {
        final films = s.choices.map((c) => c.film).toList();
        expect(films.toSet(), hasLength(films.length), reason: '${s.id} : film en double ${films.where((f) => films.where((g) => g == f).length > 1).toSet()}');
      }
      // Dans les parties tirées, jamais deux fois le même film non plus.
      for (final s in _regular) {
        for (var seed = 0; seed < 15; seed++) {
          for (final family in [true, false]) {
            final plan = PartyPlan.build(s, _config(4, family: family, seed: seed));
            final films = plan.choices.map((c) => c.film).toList();
            expect(films.toSet(), hasLength(films.length), reason: '${s.id} graine $seed');
          }
        }
      }
    });

    test('Noël : le tirage évite le même film tant que le stock le permet (12 questions sur 7 films)', () {
      final noel = kSoirees.last;
      final films = {for (final c in noel.choices) c.film};
      expect(films.length, 7);
      for (var seed = 0; seed < 15; seed++) {
        // 2 équipes = 6 questions, 7 films différents sont disponibles : aucun doublon.
        final plan = PartyPlan.build(noel, _config(2, family: true, seed: seed));
        final f = plan.choices.map((c) => c.film).toList();
        expect(f.toSet(), hasLength(f.length), reason: 'graine $seed');
      }
    });
  });

  group('Noël complet', () {
    final noel = kSoirees.last;

    test('10 pitchs de manche 1 (5 Famille, 5 Amis avec nom rouge), 5 finales, 12 questions, 12 thèmes', () {
      expect(kNoelPitches, hasLength(10));
      expect(kNoelPitches.where((p) => p.custom!.family), hasLength(5));
      expect(noel.pitches, hasLength(10));
      expect(noel.finalEnigmas, hasLength(5));
      expect(noel.choices, hasLength(12));
      expect(noel.themes, hasLength(12));
      for (final p in kNoelPitches) {
        expect(p.custom!.source, isNotEmpty, reason: p.label);
        expect(p.custom!.family == (p.custom!.redFilm.isEmpty), isTrue, reason: '${p.label} : nom rouge seulement en Amis');
      }
    });

    test('Amis : le nom rouge est un nom rouge avec son film et son acteur pour le bonus', () {
      for (var seed = 0; seed < 5; seed++) {
        final plan = PartyPlan.build(noel, _config(4, seed: seed));
        expect(plan.pitches, hasLength(PartyRules.pitchCount(4)));
        final amis = plan.pitches.where((p) => !p.family).toList();
        expect(amis, hasLength(5), reason: 'les 5 pitchs Amis de Noël');
        for (final p in amis) {
          expect(p.hasBonus, isTrue, reason: p.answer);
          expect(p.redActor, isNotEmpty, reason: p.answer);
          expect(p.tokens.where((t) => t.color == NameColor.red), hasLength(1), reason: p.answer);
          expect(p.text.contains('*'), isFalse, reason: p.answer);
        }
      }
      PitchQuestion pitch(String id) => resolvePitch(kNoelPitches.firstWhere((p) => p.custom!.id == id), locale: 'fr', realNames: false);
      final max = pitch('np-06');
      expect(max.redName, 'Max');
      expect(max.redFilm, 'Mad Max');
      expect(max.bonusIsActor, isTrue, reason: 'Max est aussi un titre de film : on demande l\'acteur');
      expect(max.redActor, 'Mel Gibson');
      final axel = pitch('np-07');
      expect(axel.redName, 'Axel');
      expect(axel.redFilm, 'Le Flic de Beverly Hills');
      expect(axel.bonusIsActor, isFalse);
      expect(axel.redActor, 'Eddie Murphy');
      // La ponctuation reste collée au nom (« Peter, » …) et le nom compte pour un mot.
      expect(pitch('np-10').tokens.any((t) => t.isName && t.text == 'Popeye'), isTrue);
    });

    test('Famille : que des pitchs sans nom piégé (5 de Noël, complétés par la base de PT)', () {
      for (var seed = 0; seed < 5; seed++) {
        final plan = PartyPlan.build(noel, _config(4, family: true, seed: seed));
        expect(plan.pitches, hasLength(PartyRules.pitchCount(4)));
        expect(plan.pitches.every((p) => p.family && p.redName == null), isTrue);
        final own = plan.pitches.where((p) => p.id.startsWith('C:')).length;
        expect(own, 5, reason: 'les 5 pitchs Famille de Noël passent avant le complément');
      }
    });

    test('5 finales de 160 à 200 caractères ; le MJ en choisit 4 parmi 5, selon la graine', () {
      for (final e in noel.finalEnigmas) {
        expect(e.text.length, inInclusiveRange(160, 200), reason: e.id);
      }
      final sets = <String>{};
      for (var seed = 0; seed < 40; seed++) {
        for (final family in [true, false]) {
          final a = PartyPlan.build(noel, _config(3, family: family, seed: seed)).finals;
          final b = PartyPlan.build(noel, _config(3, family: family, seed: seed)).finals;
          expect(a.map((q) => q.answer).toList(), b.map((q) => q.answer).toList(), reason: 'déterministe');
          expect(a, hasLength(4));
          expect({for (final q in a) q.answer}, hasLength(4));
          sets.add(a.map((q) => q.answer).join('|'));
        }
      }
      expect(sets.length, greaterThan(3), reason: 'la graine change le choix');
    });

    test('Noël : tout est en français et sourcé, sans balise de mise en forme', () {
      for (final c in noel.choices) {
        expect(c.source, isNotEmpty, reason: c.id);
        expect(c.question.contains('**'), isFalse, reason: c.id);
      }
      for (final t in noel.themes) {
        expect(t.source, isNotEmpty, reason: t.id);
      }
    });
  });

  group('répliques de fin de partie', () {
    test('11 de victoire et 11 de défaite, film, année et source obligatoires', () {
      expect(kSoireeWinQuotes, hasLength(11));
      expect(kSoireeLoseQuotes, hasLength(11));
      for (final q in [...kSoireeWinQuotes, ...kSoireeLoseQuotes]) {
        expect(q.text.trim(), isNotEmpty);
        expect(q.film.trim(), isNotEmpty, reason: q.text);
        expect(q.year, inInclusiveRange(1900, 2026), reason: q.text);
        expect(q.source, startsWith('http'), reason: q.text);
        expect(q.lang, 'fr');
        expect(q.text.split(' ').length, lessThanOrEqualTo(15), reason: 'Cowork : 15 mots au plus');
      }
      expect(kSoireeWinQuotes.where((q) => q.family), hasLength(9));
      expect(kSoireeLoseQuotes.where((q) => q.family), hasLength(10));
    });

    test('« Je suis le maître du monde ! » reste pour Titanic', () {
      final q = kSoireeWinQuotes.firstWhere((q) => q.text.contains('maître du monde'));
      expect(q.text, 'Je suis le maître du monde !');
      expect(q.film, 'Titanic');
      expect(q.year, 1997);
    });

    test('le tirage existe pour les deux publics et ne donne jamais une réplique Amis en Famille', () {
      for (var seed = 0; seed < 30; seed++) {
        for (var team = 0; team < 4; team++) {
          final win = pickEndQuote(kSoireeWinQuotes, seed: seed, team: team, family: true, locale: 'fr');
          final lose = pickEndQuote(kSoireeLoseQuotes, seed: seed, team: team, family: true, locale: 'fr');
          expect(win, isNotNull);
          expect(lose, isNotNull);
          expect(win!.family && lose!.family, isTrue);
          expect(pickEndQuote(kSoireeWinQuotes, seed: seed, team: team, family: false, locale: 'fr'), isNotNull);
        }
      }
    });
  });

  group('vraies fausses pubs', () {
    test('20 pubs (14 Famille, 6 Amis), produit, slogan et spot partout, sans lien', () {
      expect(kFakeAds, hasLength(20));
      expect(kFakeAds.where((a) => a.family), hasLength(14));
      expect({for (final a in kFakeAds) a.id}, hasLength(20));
      for (final a in kFakeAds) {
        expect(a.product, isNotEmpty, reason: a.id);
        expect(a.slogan, isNotEmpty, reason: a.id);
        expect(a.lines, isNotEmpty, reason: a.id);
        expect(a.lines.join(' '), a.spot.replaceAll(RegExp(r'\s+'), ' '), reason: 'les lignes redonnent le spot');
        expect('${a.slogan} ${a.spot}'.contains('http'), isFalse, reason: a.id);
      }
    });

    test('3 pubs par partie, déterministes, sans répétition ; jamais une pub Amis en Famille', () {
      for (var seed = 0; seed < 60; seed++) {
        for (final family in [true, false]) {
          final a = pickFakeAds(seed, family: family);
          expect(a, hasLength(3));
          expect({for (final x in a) x.id}, hasLength(3), reason: 'graine $seed');
          expect(a.map((x) => x.id).toList(), pickFakeAds(seed, family: family).map((x) => x.id).toList());
          if (family) expect(a.every((x) => x.family), isTrue, reason: 'graine $seed');
        }
      }
      // Le tirage varie avec la graine.
      expect({for (var seed = 0; seed < 30; seed++) pickFakeAds(seed, family: true).map((a) => a.id).join()}.length, greaterThan(5));
      // En Amis, les pubs Amis passent d'abord : elles apparaissent bien.
      expect([for (var seed = 0; seed < 30; seed++) ...pickFakeAds(seed, family: false)].any((a) => !a.family), isTrue);
    });

    test('la partie porte 3 pubs en français, aucune en anglais (pubs écrites en français)', () {
      for (final s in kSoirees) {
        expect(PartyPlan.build(s, _config(3)).fakeAds, hasLength(3), reason: s.id);
        expect(PartyPlan.build(s, _config(3, locale: 'en')).fakeAds, isEmpty, reason: s.id);
      }
    });

    test('une page de pub à chaque transition, après le récapitulatif et avant l\'annonce, sans répétition', () {
      for (final family in [true, false]) {
        final plan = PartyPlan.build(kSoirees.first, _config(2, family: family, seed: 11));
        final engine = PartyEngine(
          config: _config(2, family: family, seed: 11),
          plan: PartyPlan(pitches: const [], choices: const [], themes: const [], finals: const [], fakeAds: plan.fakeAds),
          transport: LocalPartyTransport(clock: ManualPartyClock(1000)),
        );
        engine.startParty();
        final seen = <String>[];
        for (var n = 1; n <= 3; n++) {
          engine.startRound();
          if (engine.outro == 0) engine.endRound();
          expect(engine.outro, 1, reason: 'Fin de la manche $n');
          expect(engine.fakeAd, isNull, reason: 'pas de pub avant le récapitulatif');
          engine.next();
          expect(engine.outro, 2, reason: 'récapitulatif');
          expect(engine.fakeAd, isNull);
          engine.next();
          expect(engine.outro, 3, reason: 'page de pub $n');
          expect(engine.between, isTrue);
          final ad = engine.fakeAd!;
          expect(ad, same(plan.fakeAds[n - 1]));
          expect(!family || ad.family, isTrue);
          seen.add(ad.id);
          engine.startRound(); // pas pendant la pub
          expect(engine.outro, 3);
          engine.next();
          expect(engine.outro, 0);
          expect(engine.intro, isTrue, reason: 'annonce de la manche suivante');
          expect(engine.fakeAd, isNull);
        }
        expect(seen.toSet(), hasLength(3), reason: 'jamais deux fois la même pub');
      }
    });

    test('sans pubs dans le plan (anglais), la transition garde ses 2 écrans', () {
      final engine = PartyEngine(
        config: _config(2),
        plan: const PartyPlan(pitches: [], choices: [], themes: [], finals: []),
        transport: LocalPartyTransport(clock: ManualPartyClock(1000)),
      );
      engine.startParty();
      engine.startRound();
      expect(engine.outro, 1);
      engine.next();
      engine.next();
      expect(engine.outro, 0);
      expect(engine.intro, isTrue);
    });

    testWidgets('l\'écran : bandeau « PUB POUR RIRE », produit, slogan, lignes ; aucun bouton ni lien', (tester) async {
      final ad = kFakeAds.first;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PartyJokeAd(banner: 'PUB POUR RIRE', product: ad.product, slogan: ad.slogan, lines: ad.lines),
          ),
        ),
      ));
      await tester.pumpAndSettle(); // l'animation est finie : elle s'arrête
      expect(find.text('PUB POUR RIRE'), findsOneWidget);
      expect(find.byKey(const ValueKey('partyJokeAdProduct')), findsOneWidget);
      expect(find.byKey(const ValueKey('partyJokeAdSlogan')), findsOneWidget);
      expect(find.byKey(const ValueKey('partyJokeAdLine')), findsNWidgets(ad.lines.length));
      for (final type in [ElevatedButton, TextButton, IconButton, OutlinedButton, InkWell, GestureDetector]) {
        expect(find.descendant(of: find.byType(PartyJokeAd), matching: find.byType(type)), findsNothing,
            reason: 'rien de cliquable (pas de faux bouton de fermeture) : $type');
      }
      expect(find.byIcon(Icons.close), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

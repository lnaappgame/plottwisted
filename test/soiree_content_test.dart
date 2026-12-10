import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/soiree_banks_data.dart';
import 'package:cine_devinette/data/soiree_data.dart';
import 'package:cine_devinette/data/soirees_data.dart';
import 'package:cine_devinette/data/puzzles_data.dart';
import 'package:cine_devinette/models/puzzle.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/soiree/party_rules.dart';

PartyConfig _config(int teams, {bool family = false, int seed = 7, bool connected = true, String locale = 'fr'}) =>
    PartyConfig(
      mode: family ? PartyMode.family : PartyMode.friends,
      players: teams * 2,
      teams: [for (var i = 0; i < teams; i++) PartyTeam('Équipe $i', i)],
      gm: GmMode.rotating,
      seed: seed,
      link: connected ? PartyLink.connected : PartyLink.single,
      locale: locale,
    );

void main() {
  group('contenu des soirées', () {
    test('quatre soirées : 3 + Noël, tout se résout dans la base de PT', () {
      expect(kSoirees.map((s) => s.id), ['soiree-1', 'soiree-2', 'soiree-3', 'noel']);
      for (final s in kSoirees) {
        for (final ref in [...s.pitches, ...s.finals]) {
          // Les pitchs écrits à part (Noël) ne passent pas par la base de PT.
          if (ref.custom == null) expect(findPuzzle(ref), isNotNull, reason: '${s.id} : monde ${ref.world} ${ref.title}');
        }
        expect(s.finalEnigmas, isNotEmpty, reason: s.id);
        for (final e in s.finalEnigmas) {
          final q = resolveFinalEnigma(e, 'fr');
          expect(q.answer, isNotEmpty, reason: e.id);
          expect(q.tokens, isNotEmpty, reason: e.id);
          // L'énigme ne contient pas sa propre réponse.
          for (final word in q.answer.split(' ').where((w) => w.length > 3)) {
            expect(q.text.toUpperCase().contains(word.toUpperCase().replaceAll(RegExp(r'[^A-ZÀ-Ý]'), '')), isFalse,
                reason: '${e.id} : « $word » dans l\'énigme');
          }
        }
        expect(s.title, isNotEmpty);
        expect(s.titleUs, isNotEmpty);
      }
    });

    test('aucun film à la fois en pitch de manche 1 (ou finale twist) et en finale, toutes soirées confondues, Noël compris', () {
      final pitchFilms = <String>{};
      final finalFilms = <String>{};
      for (final s in kSoirees) {
        for (final r in [...s.pitches, ...s.extraPitches, ...s.finals]) {
          pitchFilms.add(r.label.toUpperCase());
        }
        finalFilms.addAll([for (final e in s.finalEnigmas) resolveFinalEnigma(e, 'fr').answer.toUpperCase()]);
      }
      expect(pitchFilms.intersection(finalFilms), isEmpty);
      // Noël, seul.
      final noel = kSoirees.last;
      expect({for (final r in [...noel.pitches, ...noel.finals]) r.label.toUpperCase()}
          .intersection({for (final e in noel.finalEnigmas) e.answer.toUpperCase()}), isEmpty);
    });

    test('aucune question ne se répète d\'une soirée à l\'autre', () {
      final pitches = <String>[];
      final answers = <String>[];
      final choices = <String>[];
      final themes = <String>[];
      final enigmas = <String>[];
      for (final s in kSoirees) {
        pitches.addAll([for (final r in [...s.pitches, ...s.finals]) '${r.world}:${r.label}']);
        answers.addAll([for (final r in [...s.pitches, ...s.finals]) r.label]);
        choices.addAll(s.choices.map((c) => c.id));
        themes.addAll(s.themes.map((t) => t.id));
        enigmas.addAll([for (final e in s.finalEnigmas) resolveFinalEnigma(e, 'fr').answer]);
      }
      // Thèmes : un thème peut revenir d'une soirée à l'autre (fonds commun quand le
      // stock ne suffit pas, 3 par équipe) ; l'unicité reste stricte pour les pitchs,
      // la manche 2 et les énigmes de finale.
      for (final list in [pitches, choices, enigmas]) {
        expect(list.toSet().length, list.length, reason: 'doublon dans $list');
      }
      // La réponse d'une énigme de finale n'est pas non plus un pitch.
      expect(answers.toSet().intersection(enigmas.toSet()), isEmpty);
      expect(choices.length, 72, reason: '3 × 20 + 12 de Noël');
      expect(themes.length, 49, reason: '13 + 13 + 11 + 12 de Noël (les thèmes propres de chaque soirée)');
      for (final s in kSoirees) {
        for (var teams = 2; teams <= 4; teams++) {
          for (final family in [true, false]) {
            final ids = PartyPlan.build(s, _config(teams, family: family)).themes.map((t) => t.id).toList();
            expect(ids.toSet().length, ids.length, reason: 'aucun thème répété dans une soirée : ${s.id}');
          }
        }
      }
    });

    test('à 4 équipes : assez de questions, Famille comme Amis, dans chaque soirée', () {
      for (final s in kSoirees) {
        for (final family in [true, false]) {
          final plan = PartyPlan.build(s, _config(4, family: family));
          expect(plan.pitches, hasLength(PartyRules.pitchCount(4)), reason: '${s.id} famille=$family');
          // 3 questions par équipe quand le stock du public suffit ; en Famille, jamais de
          // question Amis (manche plus courte, par équipes entières si le stock manque).
          expect(plan.choices.length, lessThanOrEqualTo(PartyRules.choiceCount(4)), reason: '${s.id} famille=$family');
          expect(plan.choices, hasLength(PartyRules.choiceCount(4)), reason: '3 questions par équipe : ${s.id} famille=$family');
          // Noël : 11 thèmes Famille (N3-10 est un thème Amis, jamais proposé en Famille).
          expect(plan.themes, hasLength(s.id == 'noel' && family ? 11 : PartyRules.themeCount(4)), reason: '${s.id} famille=$family');
          expect(plan.finals, hasLength(4), reason: 'finale aux dés : le MJ choisit parmi 4 énigmes');
          expect(plan.pitches.map((p) => p.id).toSet(), hasLength(plan.pitches.length));
          // En mode connecté ou non, Double twist : 3 pitchs.
          final single = PartyPlan.build(s, _config(4, family: family, connected: false));
          expect(single.finals, hasLength(PartyRules.twistCount), reason: '${s.id} double twist');
        }
      }
    });

    test('les pitchs suivent le public : vrais noms et dessins animés en Famille, bonus du nom rouge en Amis', () {
      for (final s in kSoirees.where((s) => s.id != 'noel')) {
        final family = PartyPlan.build(s, _config(4, family: true));
        expect(family.pitches.every((p) => p.family), isTrue, reason: s.id);
        expect(family.pitches.every((p) => p.redName == null), isTrue, reason: 'vrais noms : ${s.id}');
        final friends = PartyPlan.build(s, _config(4));
        expect(friends.pitches.every((p) => !p.family), isTrue, reason: s.id);
        expect(friends.pitches.every((p) => p.hasBonus), isTrue, reason: 'nom rouge + film : ${s.id}');
      }
      // Plus de dessins animés (monde 24) en Famille.
      final animation = {for (final p in kWorlds.firstWhere((w) => w.number == 24).puzzles) p.title};
      var familyAnimation = 0, friendsAnimation = 0;
      for (final s in kSoirees) {
        familyAnimation += s.pitches.where((r) => r.family && animation.contains(r.title)).length;
        friendsAnimation += s.pitches.where((r) => !r.family && animation.contains(r.title)).length;
      }
      expect(familyAnimation, 8, reason: 'Toy Story et Le Roi lion sont des finales de Cowork (soirée 1)');
      expect(friendsAnimation, 0);
    });

    test('les thèmes qui révèlent une fin ne passent jamais en Famille', () {
      final adults = [for (final t in [...kThemeBank, ...kThemeBankNoel]) if (t.adultsOnly) t.id];
      expect(adults, ['m3-05', 'm3-06', 'n3-10'], reason: 'n3-10 : thème Amis (Cowork)');
      for (final s in kSoirees) {
        for (var seed = 0; seed < 25; seed++) {
          final plan = PartyPlan.build(s, _config(4, family: true, seed: seed));
          expect(plan.themes.where((t) => adults.contains(t.id)), isEmpty, reason: '${s.id} graine $seed');
        }
      }
    });
  });

  group('manche 2 : ordre des réponses', () {
    test('la bonne réponse n\'est pas toujours à la même lettre, et la vraie réponse reste la bonne', () {
      final plan = PartyPlan.build(kSoirees.first, _config(4, seed: 99));
      final letters = <int>{};
      for (final s in kSoirees) {
        for (final c in s.choices) {
          final item = resolveChoice(c, 'fr', seed: 99);
          letters.add(item.correct);
          expect(item.answers, hasLength(4));
          expect(item.answers[item.correct], c.answers[c.correct], reason: c.id);
          expect(item.answers.toSet(), c.answers.toSet(), reason: c.id);
        }
      }
      expect(letters, {0, 1, 2, 3}, reason: 'A, B, C et D reviennent');
      expect(plan.choices.map((c) => c.correct).toSet().length, greaterThan(1));
      // Cowork donne toujours la bonne réponse en A dans ses données.
      expect(kChoiceBank.every((c) => c.correct == 0), isTrue);
      expect(kChoiceBankNoel.every((c) => c.correct == 0), isTrue);
    });

    test('deux moteurs avec la même graine donnent le même ordre ; une autre graine, un autre', () {
      for (final s in kSoirees) {
        final a = PartyPlan.build(s, _config(4, seed: 4242));
        final b = PartyPlan.build(s, _config(4, seed: 4242));
        expect(a.choices.map((c) => c.id).toList(), b.choices.map((c) => c.id).toList());
        expect([for (final c in a.choices) c.answers], [for (final c in b.choices) c.answers]);
        expect(a.choices.map((c) => c.correct).toList(), b.choices.map((c) => c.correct).toList());
      }
      final orders = {for (var seed = 0; seed < 30; seed++) answerOrder(seed, 'm2-01', 4).join()};
      expect(orders.length, greaterThan(5), reason: 'la graine change l\'ordre');
      for (final o in orders) {
        expect(o.split('').toSet(), {'0', '1', '2', '3'}, reason: 'une permutation');
      }
      // Même graine, même question : même ordre, toujours.
      expect(answerOrder(5, 'm2-07', 4), answerOrder(5, 'm2-07', 4));
    });
  });

  group('manche 3', () {
    test('listes de référence : au moins 7 réponses, sources, « acteurs » pour le Père Noël', () {
      for (final t in [...kThemeBank, ...kThemeBankNoel]) {
        expect(t.reference.length, greaterThanOrEqualTo(7), reason: t.id);
        expect(t.source, isNotEmpty, reason: t.id);
        // M3-37 (Gérard Jugnot) n'a que 7 films dans la liste de Cowork.
        expect(t.aCompleter, t.id == 'm3-37', reason: t.id);
      }
      expect(kThemeBank, hasLength(37));
      expect(kThemeBankNoel, hasLength(12));
      expect(kChoiceBank, hasLength(60));
      expect(kChoiceBankNoel, hasLength(12));
      final santa = kThemeBankNoel.firstWhere((t) => t.id == 'n3-05');
      expect(santa.byActor, isTrue);
      expect(kThemeBank.where((t) => t.byActor), isEmpty);
      final item = resolveTheme(santa, 'fr');
      expect(item.byActor, isTrue);
      expect(item.reference, contains('Tim Allen (Super Noël)'));
      // Sans année ni titre anglais : le texte de Cowork tel quel.
      expect(resolveTheme(kThemeBank.first, 'en').reference.first, isNot(contains('(0)')));
    });

    test('corrections de la contre-vérification : N3-01, NF-2, M3-03, M3-14', () {
      final n301 = kThemeBankNoel.firstWhere((t) => t.id == 'n3-01');
      expect(n301.source, contains('Fred_Claus'));
      expect(n301.source, isNot(contains('pathe.fr')), reason: 'la fiche Pathé est remplacée');
      final noel = kSoirees.last;
      final nf2 = noel.finalEnigmas.firstWhere((e) => e.id == 'nf-2');
      expect(nf2.text, contains('l\'invite pourtant à la fête'));
      expect(nf2.text, isNot(contains('ouvrir le cœur')));
      final m303 = kThemeBank.firstWhere((t) => t.id == 'm3-03');
      expect(m303.source, contains('petit rôle'));
      final m314 = kThemeBank.firstWhere((t) => t.id == 'm3-14');
      expect(m314.reference.map((r) => r.fr), contains('Les Minions 2 : Il était une fois Gru'));
      expect(m314.reference.map((r) => r.fr).where((r) => r.startsWith('Star Trek')), hasLength(4));
      // M2-04 : « Les Incroyable », sans s, est voulu.
      expect(kChoiceBank.firstWhere((c) => c.id == 'm2-04').answers.first, startsWith('Les Incroyable (sans'));
    });
  });

  group('Noël et déverrouillage', () {
    test('verrouillé jusqu\'au 18/12/2026 (date locale), visible avec « le 18 décembre »', () {
      final noel = kSoirees.last;
      expect(noel.isLocked(DateTime(2026, 11, 21)), isTrue);
      expect(noel.isLocked(DateTime(2026, 12, 17, 23, 59, 59)), isTrue);
      expect(noel.isLocked(DateTime(2026, 12, 18)), isFalse);
      expect(noel.isLocked(DateTime(2027, 1, 5)), isFalse);
      expect(noel.unlockLabelFor('fr'), 'le 18 décembre');
      expect(noel.unlockLabelFor('en'), 'on December 18');
      expect(kSoirees.where((s) => s.unlockAt != null), [noel]);
      expect(isSoireeUnlocked(noel, now: DateTime(2026, 12, 1)), isFalse);
      expect(isSoireeUnlocked(noel, now: DateTime(2026, 12, 25)), isTrue);
      expect(isSoireeUnlocked(kSoirees.first, now: DateTime(2026, 11, 21)), isTrue);
      // Moyen de forcer le déverrouillage (tests, PT prime).
      kSoireeUnlockAll = true;
      addTearDown(() => kSoireeUnlockAll = false);
      expect(isSoireeUnlocked(noel, now: DateTime(2026, 11, 21)), isTrue);
    });

    test('Noël : 12 questions, 12 thèmes, 5 finales NF-1 à NF-5 (le MJ en voit 4), questions en famille', () {
      final noel = kSoirees.last;
      expect(noel.choices, hasLength(12));
      expect(noel.themes, hasLength(12));
      expect(noel.choices.every((c) => c.family), isTrue);
      expect(noel.themes.where((t) => !t.family).map((t) => t.id), ['n3-10']);
      final answers = <String>{};
      for (var seed = 0; seed < 30; seed++) {
        final plan = PartyPlan.build(noel, _config(2, family: true, seed: seed));
        answers.addAll(plan.finals.map((q) => q.answer));
      }
      expect(answers, {'MAMAN, J\'AI RATÉ L\'AVION !', 'LE GRINCH', 'LE PÔLE EXPRESS', 'SUPER NOËL', 'MISSION : NOËL'});
      // Ponctuation et espaces donnés d'office, tolérance sur l'article.
      expect(PartyRules.answerMatches('maman j ai rate l avion', 'MAMAN, J\'AI RATÉ L\'AVION !'), isTrue);
      expect(PartyRules.answerMatches('grinch', 'LE GRINCH'), isTrue);
    });

    test('l\'id du salon désigne la soirée jouée, et les anciens salons gardent l\'essai', () {
      for (final s in kSoirees) {
        expect(soireeById(s.id), same(s));
        expect(soireeForRoom(s.id), same(s));
      }
      expect(soireeById('essai'), same(kSoireeEssai));
      expect(soireeById('inconnue'), isNull);
      expect(soireeForRoom('inconnue'), same(kSoirees.first));
    });
  });

  group('finale : énigme', () {
    test('aux dés : 4 énigmes de la base de PT par public pour le choix du MJ, en français comme en anglais', () {
      for (final s in kSoirees.where((s) => s.id != 'noel')) {
        final family = PartyPlan.build(s, _config(3, family: true)).finals;
        final friends = PartyPlan.build(s, _config(3)).finals;
        expect(family, hasLength(4), reason: s.id);
        expect(friends, hasLength(4), reason: s.id);
        expect(family.every((q) => q.family), isTrue, reason: s.id);
        expect(friends.every((q) => !q.family), isTrue, reason: s.id);
        expect(family.map((q) => q.answer).toSet().intersection(friends.map((q) => q.answer).toSet()), isEmpty);
        final en = PartyPlan.build(s, _config(3, locale: 'en')).finals;
        expect(en.every((q) => q.answer.isNotEmpty && !q.hasBonus), isTrue);
      }
      // Sujet qui n'est pas un film : pas de « (année) » vide.
      final jack = resolveFinalEnigma(const FinalEnigma.base('JACK SPARROW', family: true), 'fr');
      expect(jack.year, isEmpty);
      expect(jack.answerLine, 'JACK SPARROW');
      final shark = resolveFinalEnigma(const FinalEnigma.base('LES DENTS DE LA MER', family: false), 'fr');
      expect(shark.answerLine, matches(RegExp(r'^LES DENTS DE LA MER \(\d{4}\)$')));
    });

    test('règle de la spec : un nom rouge ou violet, c\'est l\'acteur qu\'on demande', () {
      PitchRef? violet;
      for (final w in kWorlds) {
        for (final p in w.puzzles) {
          if (p.p1InitialColor == NameColor.violet && p.p1.actor.isNotEmpty && !p.hasP2) violet = PitchRef(w.number, p.title, family: false);
        }
      }
      expect(violet, isNotNull, reason: 'la base a des pitchs à nom violet');
      final q = resolvePitch(violet!, locale: 'fr', realNames: false);
      expect(q.redName, isNotNull);
      expect(q.redActor, isNotEmpty, reason: 'l\'acteur caché derrière le nom violet');
      expect(q.hasBonus, isFalse, reason: 'pas de film d\'origine pour un nom violet : pas de bonus');
      // Nom rouge : l'acteur et le film d'où il vient.
      final red = resolvePitch(const PitchRef(35, 'TOP GUN : MAVERICK', family: false), locale: 'fr', realNames: false);
      expect(red.redActor, isNotEmpty);
      expect(red.hasBonus, isTrue);
    });
  });
}

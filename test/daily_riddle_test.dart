// Énigme du jour (2.2.0) : le calendrier de la page web et la série qui pardonne un oubli
// (lib/continent/logic/daily_riddle.dart).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/continent/logic/daily_calendar_data.dart';
import 'package:cine_devinette/continent/logic/daily_riddle.dart';
import 'package:cine_devinette/data/puzzles_data.dart';

/// Joue les jours de [days] le jour même, dans l'ordre.
DailyStreak _played(Iterable<int> days) {
  final s = DailyStreak();
  for (final d in days) {
    expect(s.solve(d, d), isNotNull, reason: 'jour $d');
  }
  return s;
}

void main() {
  group('calendrier', () {
    final web = jsonDecode(File('docs/jouer/enigmes.json').readAsStringSync()) as Map<String, dynamic>;

    test('le même que la page web /plottwisted/jouer/ (docs/jouer/enigmes.json)', () {
      expect(kDailyEpoch, web['epoch']);
      expect(kDailyOrder, web['order']);
      expect(kDailyIds, [for (final p in web['puzzles'] as List) p['id']]);
    });

    test('chaque énigme du calendrier est la même énigme dans le jeu (titres et pitchs, FR et EN)', () {
      final puzzles = web['puzzles'] as List;
      for (var i = 0; i < puzzles.length; i++) {
        final p = puzzles[i] as Map<String, dynamic>;
        final ref = DailyPuzzleRef.parse(kDailyIds[i]);
        final world = kWorlds.firstWhere((w) => w.number == ref.world);
        final game = world.puzzles[ref.level - 1];
        expect(game.title, p['fr']['title'], reason: '${kDailyIds[i]} titre FR');
        expect(game.titleUs, p['en']['title'], reason: '${kDailyIds[i]} titre EN');
        expect(game.pitchTemplate, p['fr']['pitch'], reason: '${kDailyIds[i]} pitch FR');
        expect(game.pitchTemplateUs, p['en']['pitch'], reason: '${kDailyIds[i]} pitch EN');
      }
    });

    test('jour local du téléphone : la date seule compte, on change à minuit', () {
      expect(DailyCalendar.dayNumber(DateTime(2026, 11, 5)), 0);
      expect(DailyCalendar.dayNumber(DateTime(2026, 11, 5, 23, 59)), 0);
      expect(DailyCalendar.dayNumber(DateTime(2026, 11, 6)), 1);
      expect(DailyCalendar.dayNumber(DateTime(2026, 12, 21, 0, 1)), 46);
      expect(DailyCalendar.dayNumber(DateTime(2026, 12, 21, 23, 59)), 46);
      expect(DailyCalendar.dayNumber(DateTime(2026, 11, 1)), 0, reason: 'avant le premier jour, comme la page web');
      // passage à l'heure d'été (28/03/2027) et à l'heure d'hiver (31/10/2027) : un jour reste un jour
      expect(DailyCalendar.dayNumber(DateTime(2027, 3, 29, 0, 30)) - DailyCalendar.dayNumber(DateTime(2027, 3, 28, 12)), 1);
      expect(DailyCalendar.dayNumber(DateTime(2027, 11, 1, 0, 30)) - DailyCalendar.dayNumber(DateTime(2027, 10, 31, 12)), 1);
    });

    test('les jours connus : Shutter Island le 05/11, Contagion le 21/12, Heat le 14/01 (n° 71 de la maquette)', () {
      String title(DateTime d) {
        final ref = DailyCalendar.puzzleFor(DailyCalendar.dayNumber(d));
        return kWorlds.firstWhere((w) => w.number == ref.world).puzzles[ref.level - 1].title;
      }

      expect(title(DateTime(2026, 11, 5)), 'SHUTTER ISLAND');
      expect(title(DateTime(2026, 12, 21, 8)), 'CONTAGION');
      expect(title(DateTime(2027, 1, 14, 20)), 'HEAT');
      expect(DailyCalendar.numberFor(DailyCalendar.dayNumber(DateTime(2027, 1, 14))), 71);
    });

    test('après 270 jours, le calendrier recommence', () {
      expect(DailyCalendar.puzzleFor(270), DailyCalendar.puzzleFor(0));
      expect(DailyCalendar.puzzleFor(271 + 46), DailyCalendar.puzzleFor(47));
    });

    test('date d\'un jour et prochain changement', () {
      expect(DailyCalendar.dateOf(70), DateTime(2027, 1, 14));
      expect(DailyCalendar.nextChange(DateTime(2027, 1, 14, 8, 12)), DateTime(2027, 1, 15));
      expect(DailyCalendar.nextChange(DateTime(2026, 12, 31, 23, 59)), DateTime(2027, 1, 1));
    });
  });

  group('série', () {
    test('jours d\'affilée : la série monte, la meilleure suit', () {
      final s = _played([10, 11, 12]);
      expect(s.currentStreak(12), 3);
      expect(s.best, 3);
      expect(s.totalSolved, 3);
      // le lendemain, avant de jouer : la série tient encore
      expect(s.currentStreak(13), 3);
    });

    test('une énigme ne se joue qu\'une fois, et ni l\'avant-veille ni le lendemain', () {
      final s = _played([10]);
      expect(s.solve(10, 10), isNull);
      expect(s.canPlay(8, 10), isFalse);
      expect(s.canPlay(11, 10), isFalse);
      expect(s.solve(11, 10), isNull);
    });

    test('pas de rattrapage sans série à sauver : un nouveau joueur ne joue que le jour même', () {
      final s = DailyStreak();
      expect(s.catchUpDay(20), isNull);
      expect(s.canPlay(19, 20), isFalse);
      expect(s.canPlay(20, 20), isTrue);
    });

    test('un jour manqué se rattrape le lendemain, et la série continue', () {
      final s = _played([10, 11, 12]); // 13 manqué
      expect(s.catchUpDay(14), 13);
      expect(s.currentStreak(14), 3, reason: 'la série attend son rattrapage');
      expect(s.streakIfCaughtUp(14), 4);
      final r = s.solve(13, 14)!;
      expect(r.catchUp, isTrue);
      expect(r.streak, 4);
      expect(s.solve(14, 14)!.streak, 5);
      expect(s.best, 5);
    });

    test('rattrapage après l\'énigme du jour : les deux morceaux se réunissent', () {
      final s = _played([10, 11, 12]); // 13 manqué
      final today = s.solve(14, 14)!;
      expect(today.catchUp, isFalse);
      expect(today.streak, 3, reason: 'hier est encore rattrapable : la série n\'est pas perdue');
      expect(s.streakIfCaughtUp(14), 5);
      expect(s.solve(13, 14)!.streak, 5);
      expect(s.catchUpDay(14), isNull);
    });

    test('deux jours manqués : la série repart à 1, la meilleure reste', () {
      final s = _played([10, 11, 12]); // 13 et 14 manqués
      expect(s.catchUpDay(15), isNull);
      expect(s.currentStreak(15), 0);
      expect(s.solve(15, 15)!.streak, 1);
      expect(s.best, 3);
    });

    test('un rattrapage oublié se perd le jour suivant', () {
      final s = _played([10, 11, 12, 14]); // 13 jamais rattrapé
      expect(s.currentStreak(14), 3);
      expect(s.catchUpDay(15), isNull);
      expect(s.currentStreak(15), 1, reason: 'seul le 14 compte désormais');
    });

    test('récompense de la maquette : 1 joker par énigme, et au 7e jour 3 jokers + 1 rouge de plus', () {
      final s = DailyStreak();
      for (var d = 0; d < 6; d++) {
        final r = s.solve(d, d)!;
        expect((r.jokers, r.redJokers, r.weeklyBonuses), (1, 0, 0), reason: 'jour ${d + 1}');
      }
      final r7 = s.solve(6, 6)!;
      expect((r7.jokers, r7.redJokers, r7.weeklyBonuses), (4, 1, 1));
      for (var d = 7; d < 13; d++) {
        expect(s.solve(d, d)!.weeklyBonuses, 0);
      }
      expect(s.solve(13, 13)!.weeklyBonuses, 1, reason: '14e jour');
    });

    test('le rattrapage qui fait franchir le 7e jour donne le bonus, une seule fois', () {
      final s = _played([0, 1, 2, 3, 4]); // 5 manqué
      expect(s.solve(6, 6)!.weeklyBonuses, 0);
      final r = s.solve(5, 6)!; // la suite 0..6 = 7 jours
      expect(r.weeklyBonuses, 1);
      expect(r.jokers, 4);
      expect(r.redJokers, 1);
      expect(s.solve(7, 7)!.weeklyBonuses, 0);
    });

    test('récompense réglable', () {
      const rewards = DailyRewards(jokersPerRiddle: 2, weeklyEvery: 3, weeklyJokers: 5, weeklyRedJokers: 2);
      final s = DailyStreak();
      expect(s.solve(0, 0, rewards: rewards)!.jokers, 2);
      s.solve(1, 1, rewards: rewards);
      final r = s.solve(2, 2, rewards: rewards)!;
      expect((r.jokers, r.redJokers), (7, 2));
    });

    test('la sauvegarde garde la série, la meilleure et le total ; une sauvegarde abîmée donne une série vide', () {
      final s = _played([30, 31, 32]);
      final back = DailyStreak.fromJson(jsonDecode(jsonEncode(s.toJson())));
      expect(back.currentStreak(33), 3);
      expect(back.best, 3);
      expect(back.totalSolved, 3);
      expect(back.isSolved(31), isTrue);
      for (final bad in [null, 'texte', 12, {'runs': 'x'}, {'runs': [[5, 2], 'x', [1]]}]) {
        final e = DailyStreak.fromJson(bad);
        expect(e.currentStreak(10), 0, reason: '$bad');
      }
      // des suites qui se touchent (sauvegarde ancienne ou abîmée) sont réunies
      final m = DailyStreak.fromJson({'runs': [[10, 11], [12, 13]], 'best': 4, 'total': 4});
      expect(m.currentStreak(13), 4);
    });

    test('la sauvegarde ne grossit pas : les vieilles suites sont oubliées', () {
      final s = DailyStreak();
      for (var d = 0; d < 300; d += 3) {
        s.solve(d, d);
      }
      // 3 suites au plus, deux nombres (début, fin) par suite
      expect((s.toJson()['runs'] as List).length, lessThanOrEqualTo(2 * 3));
      expect(s.totalSolved, 100);
    });

    // Relecture 2.2.0, constat 1 : Firestore refuse une liste placée directement dans une liste, et refusait donc
    // toute la copie de secours en ligne dès la première énigme du jour trouvée.
    test('les suites sont écrites à plat : jamais une liste dans une liste', () {
      final s = DailyStreak();
      for (final d in [40, 41, 44, 46]) {
        s.solve(d, d);
      }
      final runs = s.toJson()['runs'] as List;
      expect(runs, [40, 41, 44, 44, 46, 46]);
      expect(runs.whereType<List>(), isEmpty);
      final back = DailyStreak.fromJson(jsonDecode(jsonEncode(s.toJson())));
      expect([for (var d = 38; d <= 47; d++) back.isSolved(d)],
          [false, false, true, true, false, false, true, false, true, false]);
      expect((back.currentStreak(46), back.best, back.totalSolved), (1, 2, 4));
      expect(back.toJson(), s.toJson());
    });

    test('l\'ancienne forme en couples (téléphones de test) est toujours lue, puis réécrite à plat', () {
      final old = DailyStreak.fromJson({
        'runs': [
          [40, 41],
          [44, 44],
          [46, 46],
        ],
        'best': 2,
        'total': 4,
      });
      expect([for (var d = 38; d <= 47; d++) old.isSolved(d)],
          [false, false, true, true, false, false, true, false, true, false]);
      expect(old.toJson()['runs'], [40, 41, 44, 44, 46, 46]);
      expect(old.solve(47, 47)!.streak, 2);
      expect(old.toJson()['runs'], [40, 41, 44, 44, 46, 47]);
    });

    test('forme à plat abîmée : les couples lisibles sont gardés, jamais d\'erreur', () {
      // fin avant le début, valeur qui n'est pas un nombre, nombre de valeurs impair
      final s = DailyStreak.fromJson({
        'runs': [10, 12, 9, 3, 'x', 20, 30, 31, 40],
      });
      expect([for (final d in [10, 12, 3, 9, 20, 30, 31, 40]) s.isSolved(d)],
          [true, true, false, false, false, true, true, false]);
      // les deux formes mêlées
      final mixed = DailyStreak.fromJson({
        'runs': [
          1,
          2,
          [5, 6],
          9,
          9,
        ],
      });
      expect([for (final d in [1, 2, 3, 5, 6, 9]) mixed.isSolved(d)], [true, true, false, true, true, true]);
    });
  });
}

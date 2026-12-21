// Énigme du jour (2.2.0) : les titres au choix (lib/continent/logic/daily_qcm.dart) et les réglages en attente des
// réponses de Damien (lib/continent/logic/daily_config.dart).
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/continent/logic/daily_config.dart';
import 'package:cine_devinette/continent/logic/daily_qcm.dart';
import 'package:cine_devinette/continent/logic/daily_riddle.dart';
import 'package:cine_devinette/continent/logic/red_name_bonus.dart';

void main() {
  test('les réglages sont les recommandations de la maquette', () {
    expect(kDailyFormat, DailyFormat.qcm);
    expect(kDailyChoices, 4);
    expect(kDailySource, DailySource.webCalendar);
    expect(kDailyPlace, DailyPlace.banner);
    expect((kDailyRewards.jokersPerRiddle, kDailyRewards.weeklyEvery), (1, 7));
    expect((kDailyRewards.weeklyJokers, kDailyRewards.weeklyRedJokers), (3, 1));
    expect(kDailyReminderDefaultHour, 19);
    expect(kDailyReminderHours, contains(kDailyReminderDefaultHour));
  });

  bool sequel(String a, String b) {
    if (RedNameBonus.titleKey(a) == RedNameBonus.titleKey(b)) return true;
    final s = RedNameBonus.sagaOf(a);
    return s != null && s.startsWith('base:') && s == RedNameBonus.sagaOf(b);
  }

  test('sur tout le calendrier : 4 titres, le bon une fois, pièges du même monde, jamais une suite du même film', () {
    final relaxed = <int>{};
    for (var day = 0; day < 270; day++) {
      final q = DailyQcm.forDay(day);
      expect(q.choices.length, 4, reason: 'jour $day');
      expect(q.choices[q.answer], same(q.puzzle), reason: 'jour $day');
      expect(q.choices.toSet().length, 4, reason: 'jour $day : un titre en double');
      final traps = [for (var i = 0; i < 4; i++) if (i != q.answer) q.choices[i]];
      for (final t in traps) {
        expect(q.world.puzzles, contains(same(t)), reason: 'jour $day : « ${t.title} » vient d\'un autre monde');
        expect(sequel(t.title, q.puzzle.title), isFalse, reason: 'jour $day : ${t.title}');
        if (RedNameBonus.sameFranchise(t.title, q.puzzle.title)) relaxed.add(q.world.number);
        for (final u in traps) {
          if (!identical(t, u)) expect(sequel(t.title, u.title), isFalse, reason: 'jour $day : ${t.title} / ${u.title}');
        }
      }
    }
    // Saga au sens large (univers partagés) : seul le monde Super-héros a besoin de la règle de secours.
    expect(relaxed, everyElement(2));
  });

  test('le tirage ne dépend que du jour : mêmes choix, même ordre, même place en français et en anglais', () {
    final a = DailyQcm.forDay(70), b = DailyQcm.forDay(70);
    expect(a.titles('fr'), b.titles('fr'));
    expect(a.answer, b.answer);
    expect(a.titles('fr')[a.answer], 'HEAT');
    expect(a.titles('en')[a.answer], a.puzzle.titleUs);
  });

  test('le bon titre n\'est pas toujours à la même place', () {
    final places = {for (var d = 0; d < 60; d++) DailyQcm.forDay(d).answer};
    expect(places.length, 4);
  });

  test('énigme propre à l\'appli : jamais celle de la page web le même jour', () {
    for (var day = 0; day < 270; day++) {
      expect(DailyCalendar.puzzleFor(day, source: DailySource.appOnly), isNot(DailyCalendar.puzzleFor(day)));
    }
  });
}

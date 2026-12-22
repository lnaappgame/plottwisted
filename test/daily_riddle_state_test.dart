// Énigme du jour (2.2.0) : l'état du joueur, sa sauvegarde et la proposition de rappel
// (lib/services/daily_riddle_state.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/logic/daily_config.dart';
import 'package:cine_devinette/continent/logic/daily_riddle.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/notification_service.dart';
import 'package:cine_devinette/services/save_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  DateTime now = DateTime(2026, 12, 21, 9);
  DailyRiddleState fresh() => DailyRiddleState(saveService: SaveService(), clock: () => now);

  test('premier lancement : rien de trouvé, pas de rattrapage, pas de rappel proposé', () async {
    now = DateTime(2026, 12, 21, 9);
    final s = fresh();
    await s.load();
    expect(s.loaded, isTrue);
    expect(s.today, 46);
    expect(s.todayPuzzle, DailyCalendar.puzzleFor(46));
    expect(s.solvedToday, isFalse);
    expect(s.catchUpDay, isNull);
    expect(s.currentStreak, 0);
    expect(s.shouldOfferReminder, isFalse);
    expect(s.reminderHour, kDailyReminderDefaultHour);
  });

  test('l\'énigme trouvée est sauvegardée, et retrouvée au lancement suivant', () async {
    now = DateTime(2026, 12, 21, 9);
    final s = fresh();
    await s.load();
    final r = (await s.solve(s.today))!;
    expect(r.streak, 1);
    expect(r.jokers, 1);
    expect(await s.solve(s.today), isNull, reason: 'une seule fois par jour');

    final again = fresh();
    await again.load();
    expect(again.solvedToday, isTrue);
    expect(again.currentStreak, 1);
    expect(again.streak.totalSolved, 1);
  });

  test('le jour change à minuit, heure du téléphone', () async {
    now = DateTime(2026, 12, 21, 23, 59);
    final s = fresh();
    await s.load();
    await s.solve(s.today);
    expect(s.solvedToday, isTrue);
    now = DateTime(2026, 12, 22, 0, 1);
    expect(s.solvedToday, isFalse);
    expect(s.today, 47);
    expect(s.currentStreak, 1, reason: 'la série tient jusqu\'à ce qu\'on joue');
  });

  test('rattrapage d\'hier, puis le jour même', () async {
    final s = fresh();
    now = DateTime(2026, 12, 20, 12);
    await s.load();
    await s.solve(s.today);
    now = DateTime(2026, 12, 22, 12); // le 21 manqué
    expect(s.catchUpDay, 46);
    final r = (await s.solve(46))!;
    expect(r.catchUp, isTrue);
    expect((await s.solve(s.today))!.streak, 3);
  });

  test('le rappel est proposé dès la 1re énigme trouvée, une seule fois', () async {
    final s = fresh();
    now = DateTime(2026, 12, 21, 9);
    await s.load();
    expect(s.shouldOfferReminder, isFalse, reason: 'rien de trouvé : rien à proposer');
    expect(DailyRiddleState.reminderOfferAfter, 1);
    await s.solve(s.today);
    expect(s.shouldOfferReminder, isTrue, reason: 'dès la première, le jour 1');
    await s.answerReminder(accepted: false);
    expect(s.shouldOfferReminder, isFalse);
    expect(s.reminderOn, isFalse);

    final again = fresh();
    await again.load();
    expect(again.shouldOfferReminder, isFalse, reason: 'la réponse est gardée');
  });

  test('rappel accepté à une heure choisie, puis coupé dans les Réglages', () async {
    final s = fresh();
    await s.load();
    await s.answerReminder(accepted: true, hour: 8);
    expect((s.reminderOn, s.reminderHour), (true, 8));
    await s.setReminder(on: false);
    final again = fresh();
    await again.load();
    expect((again.reminderOn, again.reminderHour, again.reminderAnswered), (false, 8, true));
    await again.setReminder(on: true, hour: 25);
    expect(again.reminderHour, 8, reason: 'une heure impossible est ignorée');
  });

  test('une sauvegarde abîmée donne un état neuf, jamais une erreur', () async {
    SharedPreferences.setMockInitialValues({'cine_devinette_daily_v1': '{pas du json'});
    final s = fresh();
    await s.load();
    expect(s.currentStreak, 0);
    SharedPreferences.setMockInitialValues(
        {'cine_devinette_daily_v1': '{"streak": 3, "reminderHour": 99, "reminderOn": "oui"}'});
    final t = fresh();
    await t.load();
    expect((t.currentStreak, t.reminderHour, t.reminderOn), (0, kDailyReminderDefaultHour, false));
  });

  test('textes du rappel : la série seulement quand elle compte', () {
    expect(NotificationService.dailyRiddleTexts('fr', 6).body, '🔥 Ta série : 6 jours.');
    expect(NotificationService.dailyRiddleTexts('fr', 1).body, '🔥 Ta série : 1 jour.');
    expect(NotificationService.dailyRiddleTexts('fr', 0).body, isNot(contains('série')));
    expect(NotificationService.dailyRiddleTexts('en', 6).body, '🔥 Your streak: 6 days.');
    expect(NotificationService.dailyRiddleTexts('fr', 3).title, "🎬 L'énigme du jour t'attend");
  });

  test('la série de l\'énigme du jour part dans la sauvegarde en ligne, et en revient', () async {
    now = DateTime(2026, 12, 21, 9);
    final s = fresh();
    await s.load();
    await s.solve(s.today);
    final backup = await SaveService().readAllForBackup();
    expect(backup['daily'], isA<Map>());

    SharedPreferences.setMockInitialValues({});
    await SaveService().writeAllFromBackup(backup);
    final restored = fresh();
    await restored.load();
    expect(restored.solvedToday, isTrue);
  });
}

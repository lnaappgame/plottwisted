// « Une par jour, pas plus » : avec le rappel de l'énigme du jour, ni le Défi de 18 h, ni l'énigme de la semaine, ni
// les cases de l'Avent ; rappel coupé par le joueur dans les Paramètres : le Défi ne revient pas, la semaine et l'Avent
// redeviennent ce qu'ils étaient ; jamais répondu : comportement d'avant.
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/advent_calendar.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'daily_reminder_schedule_test.dart' show FakePhoneNotifications;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AdventCalendar advent;
  late FakePhoneNotifications n;
  var on = false;
  var cut = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final save = SaveService();
    advent = GameState(adService: AdService(), saveService: save, settings: AppSettings(saveService: save)).advent;
    on = false;
    cut = false;
    n = FakePhoneNotifications(clock: () => DateTime(2026, 12, 22, 12))
      ..dailyRiddleReminder = (() => on ? (hour: 19, solvedToday: false, streak: 0) : null)
      ..dailyRiddleReminderCut = (() => cut);
  });

  bool posted(String what) => n.calls.any((c) => c == what || c.startsWith('$what:'));

  test('rappel de l\'énigme du jour allumé : ni Défi, ni semaine, ni Avent (au lancement et à chaque reprise)', () async {
    on = true;
    await n.askAndSchedule(locale: 'fr', advent: advent);
    expect(n.pending.length, 14);
    for (final what in ['defi', 'defi-demain', 'enigme', 'advent']) {
      expect(posted(what), isFalse, reason: what);
    }
    expect(n.calls, containsAll(['cancel:1', 'cancel:2', 'cancel:101', 'cancel:124']));
    n.calls.clear();
    await n.refreshOnResume(locale: 'fr', advent: advent);
    for (final what in ['defi', 'defi-demain', 'enigme', 'advent']) {
      expect(posted(what), isFalse, reason: 'reprise : $what');
    }
  });

  test('rallumé dans les Paramètres après le Défi : le Défi, la semaine et l\'Avent sont annulés', () async {
    await n.askAndSchedule(locale: 'fr', advent: advent);
    expect(posted('defi') && posted('enigme') && posted('advent'), isTrue, reason: 'avant : comportement d\'avant');
    n.calls.clear();
    on = true;
    expect(await n.enableDailyRiddleReminder(locale: 'fr'), isTrue);
    expect(n.calls, containsAll(['cancel:1', 'cancel:2', 'cancel:101']));
    expect(posted('defi') || posted('enigme') || posted('advent'), isFalse);
  });

  test('rappel coupé par le joueur : le Défi de 18 h ne revient PAS, la semaine et l\'Avent reviennent', () async {
    on = true;
    await n.askAndSchedule(locale: 'fr', advent: advent);
    n.calls.clear();
    on = false;
    cut = true;
    await n.disableDailyRiddleReminder(locale: 'fr', advent: advent);
    expect(n.pending, isEmpty, reason: 'plus aucun rappel de l\'énigme du jour');
    expect(posted('defi') || posted('defi-demain'), isFalse, reason: 'couper veut dire couper');
    expect(posted('enigme'), isTrue);
    expect(posted('advent'), isTrue);
    // aux retours au premier plan suivants aussi
    n.calls.clear();
    await n.refreshOnResume(locale: 'fr', advent: advent);
    expect(posted('defi') || posted('defi-demain'), isFalse);
    expect(posted('enigme'), isTrue);
    expect(posted('advent'), isTrue);
    // et le Défi terminé en cours de session ne le recrée pas
    n.calls.clear();
    await n.reporterRappelDefi(locale: 'fr');
    expect(n.calls, isEmpty);
  });

  test('jamais répondu à la proposition : comportement d\'avant (Défi, semaine, Avent)', () async {
    await n.askAndSchedule(locale: 'fr', advent: advent);
    expect(posted('defi'), isTrue);
    expect(posted('enigme'), isTrue);
    expect(posted('advent'), isTrue);
    expect(n.pending, isEmpty);
    n.calls.clear();
    await n.reporterRappelDefi(locale: 'fr');
    expect(n.calls, ['cancel:1', 'defi-demain']);
  });

  group('DailyRiddleState : « coupé par le joueur »', () {
    late DailyRiddleState s;
    setUp(() {
      s = DailyRiddleState(saveService: SaveService());
    });

    test('couper dans les Paramètres = coupé ; rallumer l\'efface', () async {
      await s.setReminder(on: true);
      expect(s.reminderCut, isFalse);
      await s.setReminder(on: false);
      expect(s.reminderCut, isTrue);
      await s.setReminder(on: true);
      expect(s.reminderCut, isFalse);
    });

    test('éteint par le refus du téléphone ou par « Non merci » : rien n\'est coupé', () async {
      await s.answerReminder(accepted: false);
      expect(s.reminderCut, isFalse);
      await s.setReminder(on: true);
      await s.setReminder(on: false, byPlayer: false);
      expect(s.reminderCut, isFalse);
    });

    test('se garde d\'un lancement à l\'autre', () async {
      await s.setReminder(on: true);
      await s.setReminder(on: false);
      final again = DailyRiddleState(saveService: SaveService());
      await again.load();
      expect(again.reminderCut, isTrue);
      expect(again.reminderOn, isFalse);
    });
  });
}

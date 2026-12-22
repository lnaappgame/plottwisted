// Rappel de l'énigme du jour : si le téléphone refuse les notifications, « OUI » ne laisse pas croire que le rappel
// est posé (réglage remis à « éteint », message au joueur, cas mesuré à part). Même chose dans les Paramètres.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/logic/daily_config.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/settings_screen.dart';
import 'package:cine_devinette/services/advent_calendar.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/cloud_sync_service.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/notification_service.dart';
import 'package:cine_devinette/services/save_service.dart';

final _now = DateTime(2027, 1, 14, 8, 12);
const _today = 70;

class _Phone extends NotificationService {
  bool grant;
  int enableCalls = 0;
  _Phone({required this.grant});

  @override
  Future<bool> enableDailyRiddleReminder({required String locale}) async {
    enableCalls++;
    return grant;
  }

  @override
  Future<void> disableDailyRiddleReminder(
      {required String locale, bool defiFaitAujourdhui = false, AdventCalendar? advent}) async {}
}

class _Harness {
  final String locale;
  final _Phone phone;
  _Harness({required this.locale, required this.phone});
  final save = SaveService();
  late final settings = AppSettings(saveService: save)..locale = locale;
  late final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  late final daily = DailyRiddleState(saveService: save, clock: () => _now);
  late final defi = DefiState(saveService: save);

  Widget app(Widget home) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider.value(value: daily),
          ChangeNotifierProvider.value(value: defi),
          Provider.value(value: save),
          Provider<CloudSyncService>.value(value: CloudSyncService()),
          Provider<NotificationService?>.value(value: phone),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );
}

late List<(String, Map<String, Object>)> _sent;

Future<_Harness> _pump(WidgetTester tester, {required bool grant, String locale = 'fr', Widget? home, bool solvedBefore = true}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final h = _Harness(locale: locale, phone: _Phone(grant: grant));
  addTearDown(h.game.dispose);
  await tester.runAsync(() async {
    await h.daily.load();
    if (solvedBefore) h.daily.streak.solve(_today - 1, _today - 1);
  });
  await tester.pumpWidget(h.app(home ?? const DailyScreen()));
  await tester.pump();
  return h;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await tester.pump();
}

Future<void> _solveAndAnswerYes(WidgetTester tester) async {
  await tester.ensureVisible(find.text('HEAT'));
  await tester.tap(find.ancestor(of: find.text('HEAT'), matching: find.byType(InkWell)).first);
  await _settle(tester);
  await tester.pump(const Duration(milliseconds: 700));
  await tester.ensureVisible(find.byKey(const ValueKey('dailyReminderYes')));
  await tester.tap(find.byKey(const ValueKey('dailyReminderYes')));
  await _settle(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AnalyticsService.resetForTests();
    AnalyticsService.supportedOverride = true;
    AnalyticsService.consentDecided(true);
    _sent = [];
    AnalyticsService.sender = (name, params) async => _sent.add((name, params));
  });
  tearDown(AnalyticsService.resetForTests);

  Map<String, Object> optin() => _sent.lastWhere((e) => e.$1 == 'reminder_optin').$2;

  testWidgets('permission refusée : « OUI » remet le réglage à éteint, dit quoi faire, et mesure le cas à part', (tester) async {
    final h = await _pump(tester, grant: false);
    await _solveAndAnswerYes(tester);
    expect(h.phone.enableCalls, 1);
    expect(h.daily.reminderOn, isFalse, reason: 'le rappel n\'est pas posé : le réglage ne doit pas dire allumé');
    expect(h.daily.reminderAnswered, isTrue);
    expect(find.text('Les notifications sont coupées pour Plot Twist(ed). Active-les dans les réglages du téléphone.'), findsOneWidget);
    expect(optin()['accepted'], 'refus_systeme');
    expect(optin()['place'], 'daily');
    expect(optin()['accepted'], isA<String>());
  });

  testWidgets('permission refusée, en anglais', (tester) async {
    await _pump(tester, grant: false, locale: 'en');
    await _solveAndAnswerYes(tester);
    expect(find.text('Notifications are turned off for Plot Twist(ed). Turn them on in your phone settings.'), findsOneWidget);
  });

  testWidgets('permission accordée : rappel allumé, mesuré « oui », aucun message', (tester) async {
    final h = await _pump(tester, grant: true);
    await _solveAndAnswerYes(tester);
    expect(h.daily.reminderOn, isTrue);
    expect(optin()['accepted'], 'oui');
    expect(find.byKey(const ValueKey('dailyReminderBlocked')), findsNothing);
  });

  testWidgets('Paramètres : l\'interrupteur refusé par le téléphone revient à éteint, avec le message', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final h = await _pump(tester, grant: false, solvedBefore: false, home: const Scaffold(body: SettingsScreen()));
    final row = find.descendant(of: find.byKey(const ValueKey('settingsDailyReminder')), matching: find.byType(Switch));
    await tester.ensureVisible(row);
    await tester.pump();
    expect(tester.widget<Switch>(row).value, isFalse);
    await tester.tap(row);
    await _settle(tester);
    await tester.pump();
    expect(h.phone.enableCalls, 1);
    expect(h.daily.reminderOn, isFalse);
    expect(tester.widget<Switch>(row).value, isFalse);
    expect(find.text('Les notifications sont coupées pour Plot Twist(ed). Active-les dans les réglages du téléphone.'), findsOneWidget);
    expect(optin()['accepted'], 'refus_systeme');
    expect(optin()['place'], 'settings');
  });

  testWidgets('Paramètres : permission accordée, l\'interrupteur reste allumé', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final h = await _pump(tester, grant: true, solvedBefore: false, home: const Scaffold(body: SettingsScreen()));
    final row = find.descendant(of: find.byKey(const ValueKey('settingsDailyReminder')), matching: find.byType(Switch));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await _settle(tester);
    await tester.pump();
    expect(h.daily.reminderOn, isTrue);
    expect(optin()['accepted'], 'oui');
  });

  test('le message est le même dans le code partagé', () {
    expect(dailyReminderBlockedMessage('fr'), startsWith('Les notifications sont coupées'));
    expect(dailyReminderBlockedMessage('en'), startsWith('Notifications are turned off'));
  });
}

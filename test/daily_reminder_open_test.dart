// Toucher le rappel de l'énigme du jour ouvre l'énigme du jour (appli fermée ou déjà ouverte), avec la mesure
// reminder_open ; un simple retour au premier plan ne déplace jamais le joueur.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/ui/daily_reminder_link.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/notification_service.dart';
import 'package:cine_devinette/services/save_service.dart';

void main() {
  late List<(String, Map<String, Object>)> sent;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AnalyticsService.resetForTests();
    AnalyticsService.supportedOverride = true;
    AnalyticsService.consentDecided(true);
    sent = [];
    AnalyticsService.sender = (name, params) async => sent.add((name, params));
  });
  tearDown(AnalyticsService.resetForTests);

  group('NotificationService : le rappel touché', () {
    test('seul le rappel de l\'énigme du jour mène quelque part', () {
      final n = NotificationService();
      final seen = <bool>[];
      n.onOpenDaily = ({required bool cold}) => seen.add(cold);
      n.handleNotificationPayload(null, cold: false);
      n.handleNotificationPayload('autre', cold: false);
      expect(seen, isEmpty);
      n.handleNotificationPayload(NotificationService.dailyReminderPayload, cold: false);
      n.handleNotificationPayload(NotificationService.dailyReminderPayload, cold: true);
      expect(seen, [false, true]);
    });

    test('lancement à froid : la demande arrivée avant l\'interface attend, puis part une seule fois', () {
      final n = NotificationService();
      n.handleNotificationPayload(NotificationService.dailyReminderPayload, cold: true);
      final seen = <bool>[];
      n.onOpenDaily = ({required bool cold}) => seen.add(cold);
      expect(seen, [true]);
      n.onOpenDaily = ({required bool cold}) => seen.add(cold);
      expect(seen, [true], reason: 'pas rejouée');
    });

    test('reminder_open n\'est pas un nom réservé par Firebase', () {
      expect(AnalyticsService.isReservedName('reminder_open'), isFalse);
      expect(AnalyticsService.isReservedName('notification_open'), isTrue);
    });
  });

  group('DailyReminderLink', () {
    Future<(NotificationService, ValueNotifier<bool>)> pump(WidgetTester tester, {bool ready = true}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      final save = SaveService();
      final settings = AppSettings(saveService: save)..locale = 'fr';
      final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
      addTearDown(game.dispose);
      final daily = DailyRiddleState(saveService: save, clock: () => DateTime(2027, 1, 14, 8, 12));
      await tester.runAsync(daily.load);
      final service = NotificationService();
      final isReady = ValueNotifier<bool>(ready);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider.value(value: daily),
          Provider<NotificationService?>.value(value: service),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: ValueListenableBuilder<bool>(
            valueListenable: isReady,
            builder: (_, r, __) => DailyReminderLink(ready: r, child: const Scaffold(body: Text('une énigme en cours'))),
          ),
        ),
      ));
      return (service, isReady);
    }

    testWidgets('appli déjà ouverte : le rappel touché ouvre l\'énigme du jour et est mesuré', (tester) async {
      final (service, _) = await pump(tester);
      expect(find.byType(DailyScreen), findsNothing);
      service.handleNotificationPayload(NotificationService.dailyReminderPayload, cold: false);
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsOneWidget);
      expect(find.text('ÉNIGME DU JOUR'), findsOneWidget);
      final e = sent.where((e) => e.$1 == 'reminder_open').toList();
      expect(e.length, 1);
      expect(e.single.$2, {'launch': 'warm'}, reason: 'paramètre en texte');
    });

    testWidgets('lancement à froid : la demande attend la carte, puis ouvre l\'énigme', (tester) async {
      final (service, ready) = await pump(tester, ready: false);
      service.handleNotificationPayload(NotificationService.dailyReminderPayload, cold: true);
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsNothing, reason: 'intro ou tutoriel en cours');
      ready.value = true;
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsOneWidget);
      expect(sent.where((e) => e.$1 == 'reminder_open').single.$2, {'launch': 'cold'});
    });

    testWidgets('la même demande par deux chemins : une seule énigme ouverte, une seule mesure', (tester) async {
      final (service, _) = await pump(tester);
      service.handleNotificationPayload(NotificationService.dailyReminderPayload, cold: true);
      service.handleNotificationPayload(NotificationService.dailyReminderPayload, cold: false);
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsOneWidget);
      expect(sent.where((e) => e.$1 == 'reminder_open').length, 1);
    });

    testWidgets('un simple retour au premier plan ne déplace jamais le joueur', (tester) async {
      await pump(tester);
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsNothing);
      expect(find.text('une énigme en cours'), findsOneWidget);
      expect(sent.where((e) => e.$1 == 'reminder_open'), isEmpty);
    });
  });
}

// Petits textes de l'énigme du jour (arbitrés par le fondateur) : corps anglais du rappel, flamme devant la série,
// ligne du bandeau qui rétrécit, cloche et heures en majuscules dans les Paramètres.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/ui/daily_banner.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/settings_screen.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/cloud_sync_service.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/notification_service.dart';
import 'package:cine_devinette/services/save_service.dart';

Future<DailyRiddleState> _pump(WidgetTester tester, String locale, Widget home, {double? width}) async {
  tester.view.physicalSize = Size((width ?? 400) * 2, 3200);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final save = SaveService();
  final settings = AppSettings(saveService: save)..locale = locale;
  final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  addTearDown(game.dispose);
  final daily = DailyRiddleState(saveService: save, clock: () => DateTime(2027, 1, 14, 8, 12));
  await tester.runAsync(() async {
    await daily.load();
    await daily.setReminder(on: true, hour: 19);
  });
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: game),
      ChangeNotifierProvider.value(value: daily),
      ChangeNotifierProvider(create: (_) => DefiState(saveService: save)),
      Provider.value(value: save),
      Provider<CloudSyncService>.value(value: CloudSyncService()),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  ));
  await tester.pump();
  return daily;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('rappel : corps anglais sans série, et la flamme devant la série', () {
    expect(NotificationService.dailyRiddleTexts('en', 0).body, 'Same riddle for everyone. Takes 30 seconds.');
    expect(NotificationService.dailyRiddleTexts('fr', 0).body, 'La même pour tous les joueurs. 30 secondes.');
    expect(NotificationService.dailyRiddleTexts('fr', 3).body, '🔥 Ta série : 3 jours.');
    expect(NotificationService.dailyRiddleTexts('fr', 1).body, '🔥 Ta série : 1 jour.');
    expect(NotificationService.dailyRiddleTexts('en', 3).body, '🔥 Your streak: 3 days.');
    expect(NotificationService.dailyRiddleTexts('en', 1).body, '🔥 Your streak: 1 day.');
  });

  testWidgets('bandeau : la ligne du bas rétrécit au lieu d\'être coupée, même très étroit', (tester) async {
    await _pump(tester, 'fr', const Scaffold(body: Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 150, child: DailyBanner()))));
    final line = find.byKey(const ValueKey('dailyBannerLine'));
    expect(line, findsOneWidget);
    expect(tester.widget<Text>(line).overflow, isNot(TextOverflow.ellipsis));
    expect(find.ancestor(of: line, matching: find.byType(FittedBox)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Paramètres : la cloche devant le libellé, heures en AM / PM majuscules (anglais)', (tester) async {
    await _pump(tester, 'en', const Scaffold(body: SettingsScreen()));
    final block = find.byKey(const ValueKey('settingsDailyReminder'));
    await tester.ensureVisible(block);
    await tester.pump();
    expect(find.descendant(of: block, matching: find.text('🔔 Daily riddle reminder')), findsOneWidget);
    for (final t in ['8 AM', '12 PM', '7 PM', '9 PM']) {
      expect(find.descendant(of: block, matching: find.text(t)), findsOneWidget, reason: t);
    }
  });

  testWidgets('Paramètres : la cloche en français aussi', (tester) async {
    await _pump(tester, 'fr', const Scaffold(body: SettingsScreen()));
    final block = find.byKey(const ValueKey('settingsDailyReminder'));
    await tester.ensureVisible(block);
    await tester.pump();
    expect(find.descendant(of: block, matching: find.text("🔔 Rappel de l'énigme du jour")), findsOneWidget);
    expect(find.descendant(of: block, matching: find.text('19 h')), findsOneWidget);
  });
}

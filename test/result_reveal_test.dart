import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/screens/single_riddle.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/widgets/result_overlay.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('révélation : pas de « () » quand la précision du nom manque', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final saveService = SaveService();
    final settings = AppSettings(saveService: saveService);
    final game = GameState(adService: AdService(), saveService: saveService, settings: settings);
    game.enterWorld(0);
    game.currentLevelNumber = 2; // ROCKY : Apollo Creed n'a pas d'acteur renseigné
    game.loadPuzzle();
    expect(game.currentPuzzle.p2.actor, isEmpty);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Scaffold(body: ResultOverlay(onNext: () {})),
        ),
      ),
    );
    await tester.pump();

    final pitch = find.textContaining('Apollo Creed', findRichText: true);
    expect(pitch, findsWidgets);
    final text = tester.widgetList<RichText>(pitch).map((r) => r.text.toPlainText()).join('\n');
    expect(text, isNot(contains('()')));
    expect(text, contains('Rocky Balboa (')); // les autres noms gardent leur précision
    await tester.pump(const Duration(seconds: 1));
  });

  group('étoile et avancée de la zone (premier quart d\'heure)', () {
    Future<void> pumpOverlay(WidgetTester tester, {ZoneGain? gain, String locale = 'fr'}) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final saveService = SaveService();
      final settings = AppSettings(saveService: saveService);
      final game = GameState(adService: AdService(), saveService: saveService, settings: settings);
      game.enterWorld(0);
      game.currentLevelNumber = 2;
      game.loadPuzzle();
      game.locale = locale;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: game),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(locale),
            home: Scaffold(body: ResultOverlay(onNext: () {}, gain: gain)),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('2 / 5 : étoile +1, cinq étoiles, « Encore 3 titres »', (tester) async {
      await pumpOverlay(tester, gain: const ZoneGain(zoneName: 'Blockbusters · 1', found: 2, total: 5));
      expect(find.byKey(const ValueKey('zoneGain')), findsOneWidget);
      expect(find.textContaining('+1 · Blockbusters · 1 : 2 / 5', findRichText: true), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('zoneGainStars')), matching: find.text('★')), findsNWidgets(5));
      expect(find.text('Encore 3 titres pour conquérir la zone'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('4 / 5 en anglais : singulier ; 5 / 5 : zone conquise', (tester) async {
      await pumpOverlay(tester, gain: const ZoneGain(zoneName: 'Blockbusters · 1', found: 4, total: 5), locale: 'en');
      expect(find.text('1 more title to conquer the zone'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await pumpOverlay(tester, gain: const ZoneGain(zoneName: 'Blockbusters · 1', found: 5, total: 5));
      expect(find.text('Zone conquise !'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('sans information (relecture, tutoriel, autres modes) : rien en tête', (tester) async {
      await pumpOverlay(tester);
      expect(find.byKey(const ValueKey('zoneGain')), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });

    test('textes de l\'avancée (FR et EN)', () {
      const g = ZoneGain(zoneName: 'Z', found: 4, total: 5);
      expect(g.progressLine(false), 'Encore 1 titre pour conquérir la zone');
      expect(g.progressLine(true), '1 more title to conquer the zone');
      expect(const ZoneGain(zoneName: 'Z', found: 1, total: 5).progressLine(true), '4 more titles to conquer the zone');
      expect(const ZoneGain(zoneName: 'Z', found: 5, total: 5).progressLine(true), 'Zone conquered!');
      expect(g.headline(), '+1 · Z : 4 / 5');
    });
  });
}

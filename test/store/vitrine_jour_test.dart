// Banc de captures de l'énigme du jour (2.2.0), sans téléphone : le vrai code, à la taille d'un téléphone Play et d'un
// iPhone 6,9 pouces, en FR et en EN. Sert à relire les écrans en grand face à la maquette VwGSvgNpxDWbRh89GnV9Z3.
//
//   flutter test test/store/vitrine_jour_test.dart --dart-define=CAPTURE=true [--dart-define=OUT=<dossier>]
//
// Le jour est celui de la maquette : jeudi 14 janvier 2027, énigme n° 71 (Heat), série de 5 jours.
// Sans CAPTURE, le test déroule les écrans sans rien écrire.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/daily_qcm.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/continent/ui/region_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:cine_devinette/services/welcome_offer.dart';
import 'package:cine_devinette/theme/app_theme.dart';

import 'vitrine_support.dart';

const _out = String.fromEnvironment('OUT', defaultValue: 'build/vitrine-jour');
final _now = DateTime(2027, 1, 14, 8, 12);
const _today = 70;

late ContinentData _shared;

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _HangingHttpClient();
}

class _HangingHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('Url') || name.contains('open') || name.contains('get') || name.contains('post')) {
      return Completer<HttpClientRequest>().future;
    }
    return null;
  }
}

class _Harness {
  final String locale;
  _Harness(this.locale);
  final shotKey = GlobalKey();
  final SaveService save = SaveService();
  late final AppSettings settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false
    ..locale = locale;
  late final GameState game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  final MapProgress progress = MapProgress()..coachDone = true;
  late final ContinentGame continent = ContinentGame(progress, data: _shared)..locale = locale;
  late final DailyRiddleState daily = DailyRiddleState(saveService: save, clock: () => _now);

  Widget app() => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider(create: (_) => EnigmeState(saveService: save, settings: settings)),
          ChangeNotifierProvider(create: (_) => DefiState(saveService: save)),
          ChangeNotifierProvider(create: (_) => StreakState(saveService: save)),
          Provider(create: (_) => SoundService()),
          Provider.value(value: save),
          ChangeNotifierProvider.value(value: progress),
          Provider.value(value: continent),
          ChangeNotifierProvider(create: (_) => WelcomeOffer()),
          ChangeNotifierProvider.value(value: daily),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme:
              withVitrineFallback(buildAppTheme(isLight: settings.isLightTheme, dyslexicMode: settings.dyslexicMode)),
          builder: (context, child) =>
              vitrineFrame(shotKey: shotKey, settings: settings, context: context, child: child!),
          home: const ContinentHome(),
        ),
      );

  /// Une partie en cours (trois zones de la première région) et une série d'énigmes du jour.
  Future<void> seed(List<int> solvedDays) async {
    final map = _shared.map;
    final start = map.startZone, premiere = map.premiereZone!;
    final third = map.zonesOf(start.regionId).firstWhere((z) => z.isWritten && z.id != start.id);
    for (final z in [start, premiere, third]) {
      for (final r in _shared.riddlesOf(z.id)) {
        progress.setStatus(r.key, RiddleStatus.found);
      }
    }
    progress.setLastZone(third.id);
    await daily.load();
    for (final d in solvedDays) {
      daily.streak.solve(d, d);
    }
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {int tries = 80}) async {
  for (var i = 0; i < tries && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    await loadVitrineFonts();
    _shared = await ContinentData.load(rootBundle);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('énigme du jour : carte, énigme, trouvée, rattrapage, en FR et en EN', (tester) async {
    for (final d in [playPhone, iphone69]) {
      for (final locale in ['fr', 'en']) {
        for (final scenario in ['serie', 'rattrapage']) {
          SharedPreferences.setMockInitialValues({});
          final h = _Harness(locale);
          // Série de 5 jours jusqu'à hier ; ou bien hier manqué (la série d'avant-hier attend son rattrapage).
          await tester.runAsync(() => h.seed(scenario == 'serie'
              ? [for (var x = _today - 5; x < _today; x++) x]
              : [for (var x = _today - 4; x < _today - 1; x++) x]));
          useDevice(tester, d);
          final previous = HttpOverrides.current;
          HttpOverrides.global = _NoNetwork();
          await tester.pumpWidget(h.app());
          await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
          await vitrineSettle(tester);
          Future<void> shot(String name) => vitrineShot(tester,
              shotKey: h.shotKey, d: d, out: '$_out/${d.name}/$locale/$name', label: '${d.name} $locale $name');

          expect(find.byKey(const ValueKey('dailyBanner')), findsOneWidget);
          if (scenario == 'serie') await shot('1-carte');

          await tester.tap(find.byKey(const ValueKey('dailyBanner')));
          await _waitFor(tester, find.byType(DailyScreen));
          await vitrineSettle(tester);
          if (scenario == 'rattrapage') {
            expect(find.byKey(const ValueKey('dailyCatchUp')), findsOneWidget);
            await shot('4-rattrapage');
          } else {
            await shot('2-enigme');
            final q = DailyQcm.forDay(_today);
            // Un piège d'abord, puis le bon titre.
            await tester.tap(find.byKey(ValueKey('dailyChoice${(q.answer + 1) % 4}')));
            await tester.pump();
            await tester.tap(find.byKey(ValueKey('dailyChoice${q.answer}')));
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
            await vitrineSettle(tester);
            await tester.pump(const Duration(milliseconds: 700));
            expect(find.byKey(const ValueKey('dailyReminder')), findsOneWidget);
            await shot('3-trouvee');
            // Le bas de l'écran « Trouvée » : le rappel répondu, le bouton « Continuer l'aventure ».
            await tester.tap(find.byKey(const ValueKey('dailyReminderNo')));
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
            await vitrineSettle(tester);
            await tester.ensureVisible(find.byKey(const ValueKey('dailyContinue')));
            await vitrineSettle(tester);
            await shot('6-continuer');
            await tester.tap(find.byKey(const ValueKey('dailyBack')));
            await vitrineSettle(tester);
            expect(find.byKey(const ValueKey('dailyBannerLine')), findsOneWidget);
            await shot('5-carte-apres');
            // « Continuer l'aventure » fait comme CONTINUER : la région de la zone conseillée s'ouvre.
            await tester.tap(find.byKey(const ValueKey('dailyBanner')));
            await _waitFor(tester, find.byType(DailyScreen));
            await vitrineSettle(tester);
            await tester.ensureVisible(find.byKey(const ValueKey('dailyContinue')));
            await tester.tap(find.byKey(const ValueKey('dailyContinue')));
            await _waitFor(tester, find.byType(RegionScreen));
            expect(find.byType(RegionScreen), findsOneWidget, reason: 'Continuer l\'aventure ouvre la région conseillée');
          }

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
          HttpOverrides.global = previous;
          h.game.dispose();
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}

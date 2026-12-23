// Banc de captures du « premier quart d'heure » (2.2.0), sans téléphone : le vrai code, à la taille d'un téléphone Play,
// en FR et en EN. Sert à relire en grand les six changements du fondateur (22/12/2026) :
//   1. fin du tutoriel (texte du Continent + ligne « Cadeau de bienvenue »)  2. Storyboard (« 2 essais »)
//   3. révélation d'une énigme de la carte avec l'étoile et l'avancée de la zone
//   4. les trois bulles de la première arrivée sur la carte  5. l'invitation à l'énigme du jour.
//
//   flutter test test/store/vitrine_quart_heure_test.dart --dart-define=CAPTURE=true [--dart-define=OUT=<dossier>]
//
// Sans CAPTURE, le test déroule les écrans (et leurs contrôles) sans rien écrire.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/coach_marks.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/daily_invite_ui.dart';
import 'package:cine_devinette/continent/ui/picto_view.dart';
import 'package:cine_devinette/continent/ui/region_screen.dart';
import 'package:cine_devinette/continent/ui/riddle_runner.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/game_screen.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:cine_devinette/services/welcome_jokers.dart';
import 'package:cine_devinette/services/welcome_offer.dart';
import 'package:cine_devinette/theme/app_theme.dart';

import 'vitrine_support.dart';

const _out = String.fromEnvironment('OUT',
    defaultValue: 'C:/Users/Neophilis/Documents/cine-devinette/build/pt-quart-heure/captures');
final _now = DateTime(2027, 1, 14, 8, 12);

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
  final Widget home;
  _Harness(this.locale, {required this.home, bool coachDone = true}) {
    progress.coachDone = coachDone;
  }
  final shotKey = GlobalKey();
  final SaveService save = SaveService();
  late final AppSettings settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false
    ..locale = locale;
  late final GameState game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  final MapProgress progress = MapProgress();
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
          home: home,
        ),
      );

  /// Toutes les énigmes de la zone [zoneId] trouvées (la zone est conquise).
  void conquer(int zoneId) {
    for (final r in _shared.riddlesOf(zoneId)) {
      progress.setStatus(r.key, RiddleStatus.found);
    }
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {int tries = 80}) async {
  for (var i = 0; i < tries && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Pose la bonne réponse de l'énigme en cours, lettre par lettre (comme le joueur).
void _solve(GameState g) {
  for (var i = 0; i < g.slots.length; i++) {
    final s = g.slots[i];
    if (s.isSpace || s.isAuto || g.guess[i] != null) continue;
    final tile = g.pool.firstWhere((t) => t.letter == s.char && !t.used && !t.eliminated);
    g.onLetterTap(tile);
  }
}

const _small = StoreDevice('small', Size(360, 640), 2, top: 24, bottom: 0);

Future<void> _boot(WidgetTester tester, _Harness h, {StoreDevice d = playPhone}) async {
  useDevice(tester, d);
  await tester.pumpWidget(h.app());
  await tester.pump();
}

Future<void> _end(WidgetTester tester, _Harness h) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5)); // sauvegardes différées
  h.game.dispose();
}

void main() {
  setUpAll(() async {
    await loadVitrineFonts();
    _shared = await ContinentData.load(rootBundle);
    // Images de la carte chargées une fois dans le vrai temps : MapAssets les garde d'un test à l'autre, et un avenir né
    // dans l'horloge simulée d'un test précédent ne se réveille plus dans le suivant.
    await MapAssets.image(rootBundle, MapAssets.continentImage);
    await MapAssets.mask(rootBundle, MapAssets.continentMask);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final locale in ['fr', 'en']) {
    final en = locale == 'en';
    final validate = en ? 'SUBMIT' : 'VALIDER';

    Future<void> shot(WidgetTester tester, _Harness h, String name, {StoreDevice d = playPhone}) => vitrineShot(tester,
        shotKey: h.shotKey, d: d, out: '$_out/$locale/$name', label: 'play $locale $name');

    testWidgets('1. fin du tutoriel, $locale : le Continent s\'ouvre, cadeau de bienvenue', (tester) async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      WelcomeJokers.current = WelcomeJokers.embedded;
      final h = _Harness(locale, home: GameScreen(onBackToMenu: () {}));
      h.settings.beginOnboarding();
      // Comme main() : les 3 premières énigmes du tutoriel, puis la 4e à l'écran.
      h.game.enterWorld(0);
      h.game.startOnboardingMeasure();
      for (var level = 1; level <= 3; level++) {
        h.game.loadPuzzle();
        _solve(h.game);
        expect(h.game.validate(), 'solved');
        h.game.advanceAfterSolve();
      }
      h.game.loadPuzzle();
      await _boot(tester, h);
      await vitrineSettle(tester, frames: 3);
      _solve(h.game);
      await tester.pump();
      await tester.tap(find.text(validate));
      await tester.pump(const Duration(milliseconds: 1500)); // 1 s de vert, puis la révélation
      await vitrineSettle(tester, frames: 2);
      await tester.tap(find.text(en ? 'NEXT' : 'SUIVANT'));
      await tester.pump(const Duration(milliseconds: 600));
      final line = find.textContaining(en ? 'Welcome gift: 3 jokers (Reveal, Eliminate, Character).' : 'Cadeau de bienvenue : 3 jokers (Révéler, Éliminer, Personnage).');
      expect(line, findsOneWidget);
      expect(find.textContaining(en ? 'Continent of Cinema' : 'Continent du cinéma'), findsOneWidget);
      await shot(tester, h, '1-fin-tutoriel');
      await _end(tester, h);
      HttpOverrides.global = previous;
    });

    testWidgets('2. Storyboard, $locale : les 2 essais sont annoncés', (tester) async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      final h = _Harness(locale, home: const Scaffold(body: SizedBox()));
      final zone = _shared.map.premiereZone!;
      await _boot(tester, h);
      unawaited(RiddleRunner.open(tester.element(find.byType(Scaffold)),
          zone: zone, index: 0, background: RegionScreen.backgroundFor(zone.regionId)));
      await _waitFor(tester, find.byType(PictoRiddleView));
      await vitrineSettle(tester);
      expect(find.byKey(const ValueKey('pictoQuestion')), findsOneWidget);
      expect(find.text(en ? 'Which movie do these pictures tell? 2 tries.' : 'Quel film racontent ces images ? 2 essais.'),
          findsOneWidget);
      await shot(tester, h, '2-storyboard');
      await _end(tester, h);
      HttpOverrides.global = previous;
    });

    testWidgets('3. révélation, $locale : étoile et avancée de la zone', (tester) async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      final h = _Harness(locale, home: const Scaffold(body: SizedBox()));
      final zone = _shared.map.startZone;
      // Une énigme déjà trouvée : celle-ci fait 2 / 5.
      h.progress.setStatus(_shared.riddlesOf(zone.id).first.key, RiddleStatus.found);
      await _boot(tester, h);
      unawaited(RiddleRunner.open(tester.element(find.byType(Scaffold)),
          zone: zone, index: 1, background: RegionScreen.backgroundFor(zone.regionId)));
      await _waitFor(tester, find.text(validate));
      await vitrineSettle(tester, frames: 3);
      _solve(h.game);
      await tester.pump();
      await tester.tap(find.text(validate));
      await tester.pump(const Duration(milliseconds: 1500));
      await vitrineSettle(tester, frames: 2);
      expect(find.byKey(const ValueKey('zoneGain')), findsOneWidget);
      expect(find.byKey(const ValueKey('zoneGainLine')), findsOneWidget);
      await shot(tester, h, '3-revelation-etoile');
      await _end(tester, h);
      HttpOverrides.global = previous;
    });

    testWidgets('3b. révélation petit écran 360 x 640, $locale : étoile et avancée de la zone', (tester) async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      final h = _Harness(locale, home: const Scaffold(body: SizedBox()));
      final zone = _shared.map.startZone;
      // Une énigme déjà trouvée : celle-ci fait 2 / 5.
      h.progress.setStatus(_shared.riddlesOf(zone.id).first.key, RiddleStatus.found);
      await _boot(tester, h);
      unawaited(RiddleRunner.open(tester.element(find.byType(Scaffold)),
          zone: zone, index: 1, background: RegionScreen.backgroundFor(zone.regionId)));
      await _waitFor(tester, find.text(validate));
      await vitrineSettle(tester, frames: 3);
      _solve(h.game);
      await tester.pump();
      await tester.tap(find.text(validate));
      await tester.pump(const Duration(milliseconds: 1500));
      useDevice(tester, _small); // la révélation sur un petit écran (le jeu, lui, se joue plus haut)
      await vitrineSettle(tester, frames: 3);
      expect(find.byKey(const ValueKey('zoneGain')), findsOneWidget);
      expect(find.byKey(const ValueKey('zoneGainLine')), findsOneWidget);
      await shot(tester, h, '3b-revelation-petit-ecran', d: _small);
      await _end(tester, h);
      HttpOverrides.global = previous;
    });

    testWidgets('4. les trois bulles de la carte, $locale', (tester) async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      final h = _Harness(locale, home: const ContinentHome(), coachDone: false);
      await tester.runAsync(h.daily.load);
      await _boot(tester, h);
      await _waitFor(tester, find.byType(CoachOverlay));
      await vitrineSettle(tester, frames: 3);
      for (var i = 1; i <= 3; i++) {
        expect(find.byType(CoachOverlay), findsOneWidget, reason: 'bulle $i');
        await shot(tester, h, '4-bulle-$i');
        if (i < 3) {
          await tester.tap(find.byKey(const ValueKey('coachOverlay')));
          await tester.pump(const Duration(milliseconds: 300));
          await vitrineSettle(tester, frames: 2);
        }
      }
      await _end(tester, h);
      HttpOverrides.global = previous;
    });

    testWidgets('5. l\'invitation à l\'énigme du jour, $locale', (tester) async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      final h = _Harness(locale, home: const ContinentHome());
      h.conquer(_shared.map.startZone.id);
      h.conquer(_shared.map.premiereZone!.id);
      await tester.runAsync(h.daily.load);
      await _boot(tester, h);
      await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
      await vitrineSettle(tester, frames: 3);
      unawaited(maybeShowDailyInvite(tester.element(find.byType(ContinentHome))));
      await _waitFor(tester, find.byKey(const ValueKey('dailyInvite')));
      await vitrineSettle(tester, frames: 2);
      expect(find.byKey(const ValueKey('dailyInviteTitle')), findsOneWidget);
      await shot(tester, h, '5-invitation');
      await _end(tester, h);
      HttpOverrides.global = previous;
    });
  }
}

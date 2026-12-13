// Banc de captures des fiches store de PT 2.1.0 (la carte), sans téléphone : le vrai code de la 2.1.0, rendu aux
// tailles exactes des stores, en FR et en EN. Nuit du 13 au 14/12 (1B), pour les captures iPad 13 pouces
// obligatoires avant l'envoi à Apple, et pour remplacer les captures de la v1 (mondes) sur les fiches.
//
//   flutter test test/store/vitrine_2_1_0_test.dart --dart-define=CAPTURE=true [--dart-define=OUT=<dossier>]
//
// L'habillage de l'appli (fond du thème, TabletScale, colonne de 520 points, fond flouté) reprend celui de
// lib/main.dart (CineDevinetteApp.builder) à l'identique. Sans CAPTURE, le test déroule les écrans sans rien écrire.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/fun_view.dart';
import 'package:cine_devinette/continent/ui/picto_view.dart';
import 'package:cine_devinette/continent/ui/region_screen.dart';
import 'package:cine_devinette/continent/ui/riddle_runner.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/soiree_setup_screen.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:cine_devinette/theme/app_theme.dart';

import 'vitrine_support.dart';

const _out = String.fromEnvironment('OUT', defaultValue: 'build/vitrine-2.1.0');

/// Les données de la carte chargées comme dans le jeu (ContinentData.load), pièges des Storyboards compris.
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

/// Le jeu tel que CineDevinetteApp le monte, sans Firebase ni pubs.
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
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: withVitrineFallback(buildAppTheme(isLight: settings.isLightTheme, dyslexicMode: settings.dyslexicMode)),
          builder: (context, child) => vitrineFrame(shotKey: shotKey, settings: settings, context: context, child: child!),
          home: const ContinentHome(),
        ),
      );
}

Future<void> _settle(WidgetTester tester, {int frames = 6}) => vitrineSettle(tester, frames: frames);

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

  Future<void> launch(WidgetTester tester, StoreDevice d, _Harness h) async {
    useDevice(tester, d);
    final previous = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previous);
    await tester.pumpWidget(h.app());
    await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
    expect(find.byKey(const ValueKey('continent-view')), findsOneWidget, reason: 'carte chargée');
    await _settle(tester);
  }

  Future<void> shot(WidgetTester tester, _Harness h, StoreDevice d, String name) => vitrineShot(tester,
      shotKey: h.shotKey, d: d, out: '$_out/${d.name}/${h.locale}/$name', label: '${d.name} ${h.locale} $name');

  /// Ouvre une page par-dessus la carte, comme le jeu, et attend qu'elle soit dessinée.
  Future<void> open(WidgetTester tester, Future<void> Function(BuildContext ctx) push, Finder ready) async {
    final ctx = tester.element(find.byType(ContinentScreen, skipOffstage: false));
    unawaited(push(ctx));
    await tester.pump();
    await _waitFor(tester, ready);
    expect(ready, findsWidgets, reason: 'page ouverte');
    await _settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(ContinentScreen, skipOffstage: false))).popUntil((r) => r.isFirst);
    await _settle(tester);
  }

  // Les 6 séries dans un seul test d'écran, comme continent_overlap_test : d'un test à l'autre, la carte ne se
  // recharge pas (calque et images gardés en cache). --dart-define=SERIE="ipad-13 fr" pour une seule série.
  const only = String.fromEnvironment('SERIE');
  testWidgets('vitrine 2.1.0 : iPad 13 pouces, iPhone 6,9 pouces et Play, en FR et en EN', (tester) async {
    for (final d in [ipad13, iphone69, playPhone]) {
      for (final locale in ['fr', 'en']) {
        if (only.isNotEmpty && only != '${d.name} $locale') continue;
        final h = _Harness(locale);
        final seed = _seed(h);
        await launch(tester, d, h);
        final g = h.continent;
        // ignore: avoid_print
        print('${d.name} $locale : ${g.rules.stars} ★, ${g.rules.conquered.length} zones conquises, '
            '${g.rules.openRegions.length} régions ouvertes ; énigme ${seed.written.id}/${seed.writtenIndex}, '
            'Storyboard ${seed.pictos.id}, quiz ${seed.fun.id}');

        await shot(tester, h, d, '01_carte');
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.byKey(const ValueKey('zoomIn')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
        }
        await shot(tester, h, d, '02_carte_zoom');

        await open(
            tester,
            (ctx) => Navigator.of(ctx).push(MaterialPageRoute<void>(
                builder: (_) => RegionScreen(regionId: seed.written.regionId))),
            find.byType(RegionScreen));
        await shot(tester, h, d, '03_region');
        await close(tester);

        await open(
            tester,
            (ctx) => RiddleRunner.open(ctx,
                zone: seed.written,
                index: seed.writtenIndex,
                background: RegionScreen.backgroundFor(seed.written.regionId)),
            find.byType(RiddleRunner));
        // Une énigme en cours : les 3 premières lettres du titre posées, comme un joueur qui a trouvé.
        _typeFirstLetters(h.game, 3);
        await _settle(tester, frames: 2);
        await shot(tester, h, d, '04_enigme');
        await close(tester);

        await open(
            tester,
            (ctx) => RiddleRunner.open(ctx,
                zone: seed.pictos, index: 0, background: RegionScreen.backgroundFor(seed.pictos.regionId)),
            find.byType(PictoRiddleView));
        await shot(tester, h, d, '05_storyboard');
        await close(tester);

        await open(
            tester,
            (ctx) => RiddleRunner.open(ctx,
                zone: seed.fun, index: 0, background: RegionScreen.backgroundFor(seed.fun.regionId)),
            find.byType(FunRiddleView));
        await shot(tester, h, d, '06_quiz');
        await close(tester);

        if (locale == 'fr') {
          await open(
              tester,
              (ctx) => Navigator.of(ctx).push(MaterialPageRoute<void>(
                  // Après le 18/12 : la soirée de Noël est ouverte (jamais « Disponible le… » sur une fiche).
                  builder: (_) => SoireeSetupScreen(now: () => DateTime(2026, 12, 20, 20)))),
              find.byType(SoireeSetupScreen));
          await shot(tester, h, d, '07_soiree');
          await close(tester);
        }

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2)); // claquette et sauvegarde différée
      }
    }
  });
}

/// Une partie avancée, jouée comme un vrai joueur : la zone conseillée, conquise, [zones] fois de suite (les régions
/// s'ouvrent selon les règles du jeu), puis 2 énigmes de la suivante (le bouton « Continuer »). Renvoie la zone écrite
/// à montrer (première énigme non trouvée), un Storyboard et un quiz fun jouables, aucun encore commencé.
({MapZone written, int writtenIndex, MapZone pictos, MapZone fun}) _seed(_Harness h, {int zones = 24}) {
  final g = h.continent, p = h.progress, data = g.data;
  void conquer(MapZone z, {int? only}) {
    for (final r in data.riddlesOf(z.id).take(only ?? 99)) {
      if (p.statusOf(r.key) != RiddleStatus.found) g.record(z, r, RiddleStatus.found);
    }
  }

  for (var i = 0; i < zones; i++) {
    final z = g.rules.recommendedZone(lastZoneId: p.lastZoneId);
    if (z == null) break;
    conquer(z);
  }
  final current = g.rules.recommendedZone(lastZoneId: p.lastZoneId)!;
  conquer(current, only: 2);
  // Pas de ruban « NOUVELLE » partout ni de récompense en attente : une partie reprise un autre jour.
  p.newZones.clear();
  p.newRegions.clear();
  for (final r in data.map.regions) {
    if (g.rules.regionComplete(r.id)) p.claimRegionReward(r.id);
  }
  for (final id in g.rules.conquered) {
    p.claimZoneReward(id);
  }
  p.riddlesSinceAd = 0;
  // Des jokers en réserve, comme un joueur à ce stade (sinon tous les boutons de joker sont éteints à l'image).
  h.game.grantJokers(reveal: 3, eliminate: 2, actor: 2, character: 1, hint: 2, redJoker: 1);

  bool untouched(MapZone z) => data.riddlesOf(z.id).every((r) => p.statusOf(r.key) == RiddleStatus.todo);
  final open = [for (final id in g.rules.openZones) data.map.zoneById[id]!]..sort((a, b) => a.id.compareTo(b.id));
  // La région montrée : la plus avancée sans être finie, avec une zone écrite encore ouverte (zones conquises à sa
  // couleur et zones à jouer côte à côte).
  final regions = [
    for (final id in g.rules.openRegions)
      if (!g.rules.regionComplete(id) &&
          open.any((z) => z.regionId == id && z.isWritten) &&
          // Jamais « Bientôt » sur une fiche : pas de région avec une zone encore sans questions.
          !data.map.zonesOf(id).any(data.isComingSoon))
        id
  ]..sort((a, b) => g.rules.regionStars(b).compareTo(g.rules.regionStars(a)));
  final inRegion = open.where((z) => z.regionId == regions.first && z.isWritten).toList()
    ..sort((a, b) => g.rules.starsIn(b.id).compareTo(g.rules.starsIn(a.id)));
  final written = inRegion.first;
  final writtenIndex =
      data.riddlesOf(written.id).indexWhere((r) => p.statusOf(r.key) != RiddleStatus.found);
  final pictos = open.firstWhere((z) => z.isPictos && untouched(z),
      orElse: () => data.map.playableZones.firstWhere((z) => z.isPictos && untouched(z) && !data.isComingSoon(z)));
  final fun = open.firstWhere((z) => z.isFun && untouched(z) && !g.hidden(z),
      orElse: () => data.map.playableZones
          .firstWhere((z) => z.isFun && untouched(z) && !g.hidden(z) && data.riddlesOf(z.id).isNotEmpty));
  return (written: written, writtenIndex: writtenIndex, pictos: pictos, fun: fun);
}

/// Pose les [n] premières lettres du titre (les bonnes tuiles), comme un joueur au clavier.
void _typeFirstLetters(GameState game, int n) {
  var typed = 0;
  for (var i = 0; i < game.slots.length && typed < n; i++) {
    final s = game.slots[i];
    if (s.isSpace || s.isAuto) continue;
    final tile = game.pool.where((t) => !t.used && !t.eliminated && t.letter == s.char).firstOrNull;
    if (tile == null) break;
    game.onLetterTap(tile);
    typed++;
  }
}

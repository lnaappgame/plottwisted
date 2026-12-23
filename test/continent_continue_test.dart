// Sortie 2.0.0 : bouton « Continuer » du continent (retour de Thierry, 06/12 :
// « revenir quand on veut »). Un toucher mène droit à la prochaine énigme de
// la zone conseillée (celle de la flèche « ICI »), sans passer par sa fiche.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/fun_quiz.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/coach_marks.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/riddle_runner.dart';
import 'package:cine_devinette/continent/ui/zone_sheet.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';

ContinentData _data() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
      fun: FunQuiz.parse([
        for (final f in (jsonDecode(File(FunQuiz.indexPath).readAsStringSync()) as Map)['fichiers'] as List)
          File('assets/fun/$f').readAsStringSync()
      ]),
    );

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

final ContinentData _shared = _data();

/// Compte les envois de `map_continue` (le toucher du bouton CONTINUER).
class _CountingAnalytics extends AnalyticsService {
  final continues = <(int, int)>[];

  @override
  Future<void> logMapContinue({required int zone, required int region}) async => continues.add((zone, region));
}

class _Harness {
  final SaveService save = SaveService();
  late final AppSettings settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false;
  final _CountingAnalytics analytics = _CountingAnalytics();
  late final GameState game =
      GameState(adService: NoAdService(), saveService: save, settings: settings, analytics: analytics);
  final MapProgress progress = MapProgress()..coachDone = true;
  final ContinentData data = _shared;
  late final ContinentGame continent = ContinentGame(progress, data: data);

  Widget app() => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider(create: (_) => EnigmeState(saveService: save, settings: settings)),
          ChangeNotifierProvider(create: (_) => DefiState(saveService: save)),
          ChangeNotifierProvider(create: (_) => StreakState(saveService: save)),
          Provider(create: (_) => SoundService()),
          ChangeNotifierProvider.value(value: progress),
          Provider.value(value: continent),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('fr'),
          home: ContinentScreen(),
        ),
      );

  void completeZone(MapZone z) {
    for (final r in data.riddlesOf(z.id)) {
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

const _continue = ValueKey('continentContinue');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpContinent(WidgetTester tester, _Harness h) async {
    tester.view.physicalSize = const Size(1080, 2268);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previous = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previous);
    // Images de la carte gardées d'un test à l'autre (MapAssets) : chargées dans le vrai temps, avant d'afficher.
    await tester.runAsync(() async {
      await MapAssets.image(rootBundle, MapAssets.continentImage);
      await MapAssets.mask(rootBundle, MapAssets.continentMask);
    });
    await tester.pumpWidget(h.app());
    await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
    expect(find.byKey(const ValueKey('continent-view')), findsOneWidget, reason: 'carte chargée');
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Touche « Continuer » et attend la page d'énigme.
  Future<RiddleRunner> tapContinue(WidgetTester tester) async {
    await tester.tap(find.byKey(_continue));
    await _waitFor(tester, find.byType(RiddleRunner));
    expect(find.byType(RiddleRunner), findsOneWidget, reason: 'la page d\'énigme doit s\'ouvrir');
    expect(find.byType(ZoneSheet), findsNothing, reason: 'sans passer par la fiche de la zone');
    return tester.widget<RiddleRunner>(find.byType(RiddleRunner));
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
  }

  // Un seul test d'écran pour les trois cas : les images de la carte sont
  // gardées en cache d'un cas à l'autre (comme continent_overlap_test).
  testWidgets('bouton « Continuer » : nouveau joueur, énigme passée, tout conquis', (tester) async {
    // 0. Joueur neuf : les bulles s'affichent ; la dernière lance la 1re énigme, sans `map_continue`.
    {
      final h = _Harness()..progress.coachDone = false;
      await pumpContinent(tester, h);
      for (var i = 0; i < 40 && find.byType(CoachOverlay).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CoachOverlay), findsOneWidget, reason: 'aucune zone conquise : les bulles s\'affichent');
      for (var i = 0; i < 4 && find.byType(CoachOverlay).evaluate().isNotEmpty; i++) {
        await tester.tap(find.byType(CoachOverlay));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _waitFor(tester, find.byType(RiddleRunner));
      expect(find.byType(RiddleRunner), findsOneWidget, reason: 'la dernière bulle lance la zone');
      expect(h.analytics.continues, isEmpty, reason: 'une bulle n\'est pas un toucher de CONTINUER');
      await tearDownApp(tester);
    }
    // 1. Nouveau joueur : la 1re énigme de la zone de départ.
    {
      final h = _Harness();
      await pumpContinent(tester, h);
      final start = h.data.map.startZone;
      expect(h.continent.rules.recommendedZone(lastZoneId: h.progress.lastZoneId)?.id, start.id);
      expect(find.byKey(_continue), findsOneWidget);
      expect(find.textContaining(h.data.zoneName(start, 'fr')), findsWidgets);
      final runner = await tapContinue(tester);
      expect(runner.zone?.id, start.id);
      expect(runner.startIndex, 0);
      expect(h.analytics.continues.length, 1, reason: 'le bouton CONTINUER est compté');
      await tearDownApp(tester);
    }
    // 1 bis. Un doigt posé sur la carte pendant le zoom vers la région : le zoom
    // s'arrête, mais l'énigme s'ouvre quand même (avant la 2.1.0, l'attente
    // ne finissait jamais et plus aucune région ne s'ouvrait).
    {
      final h = _Harness();
      await pumpContinent(tester, h);
      await tester.tap(find.byKey(_continue));
      await tester.pump(const Duration(milliseconds: 100)); // zoom en cours
      final view = find.byKey(const ValueKey('continent-view'));
      final gesture = await tester.startGesture(tester.getCenter(view) + const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.up();
      await _waitFor(tester, find.byType(RiddleRunner));
      expect(find.byType(RiddleRunner), findsOneWidget, reason: 'zoom interrompu : l\'énigme s\'ouvre quand même');
      expect(tester.widget<RiddleRunner>(find.byType(RiddleRunner)).zone?.id, h.data.map.startZone.id);
      await tearDownApp(tester);
    }
    // 2. Une énigme passée dans la zone en cours : « Continuer » y ramène.
    {
      final h = _Harness();
      final premiere = h.data.map.premiereZone!;
      h.completeZone(h.data.map.startZone);
      final riddles = h.data.riddlesOf(premiere.id);
      expect(riddles.length, greaterThan(2));
      h.progress
        ..setStatus(riddles[0].key, RiddleStatus.found)
        ..setStatus(riddles[1].key, RiddleStatus.skipped);
      await pumpContinent(tester, h);
      expect(h.continent.rules.recommendedZone(lastZoneId: h.progress.lastZoneId)?.id, premiere.id);
      final runner = await tapContinue(tester);
      expect(runner.zone?.id, premiere.id);
      expect(runner.startIndex, 1, reason: 'la première énigme non trouvée : la passée');
      await tearDownApp(tester);
    }
    // 2 bis. Juste à côté d'une mini-zone fun pas encore commencée (cas vu sur le
    // OnePlus le 06/12) : « Continuer » mène à de vraies énigmes (2.1.0) ; une
    // fois le quiz commencé, il y ramène.
    {
      final h = _Harness();
      final fun = h.data.map.zones.firstWhere((z) => z.funKind == 'absurde' && h.data.riddlesOf(z.id).length > 1);
      h.completeZone(h.data.map.startZone);
      h.completeZone(h.data.map.premiereZone!);
      h.progress
        ..setOpenAll(true)
        ..lastZoneId = fun.id;
      final notFun = h.continent.rules.recommendedZone(lastZoneId: h.progress.lastZoneId);
      expect(notFun, isNotNull);
      expect(notFun!.isFun, isFalse, reason: 'quiz fun pas commencé : de vraies énigmes d\'abord');
      // Le quiz commencé (une question trouvée) : on le finit.
      h.progress.setStatus(h.data.riddlesOf(fun.id).first.key, RiddleStatus.found);
      await pumpContinent(tester, h);
      expect(h.continent.rules.recommendedZone(lastZoneId: h.progress.lastZoneId)?.id, fun.id);
      final runner = await tapContinue(tester);
      expect(runner.zone?.id, fun.id);
      expect(runner.startIndex, 1);
      await tearDownApp(tester);
    }
    // 3. Tout est conquis : pas de bouton.
    {
      final h = _Harness();
      for (final z in h.data.map.zones) {
        if (!z.isReserve) h.completeZone(z);
      }
      await pumpContinent(tester, h);
      expect(h.continent.rules.recommendedZone(lastZoneId: h.progress.lastZoneId), isNull);
      expect(find.byKey(_continue), findsNothing);
      await tearDownApp(tester);
    }
  });

  testWidgets('bulles d\'aide : un joueur qui a déjà conquis une zone (reprise v1) ne les voit pas', (tester) async {
    final h = _Harness()..progress.coachDone = false;
    h.completeZone(h.data.map.startZone);
    await pumpContinent(tester, h);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CoachOverlay), findsNothing);
    expect(h.progress.coachDone, isTrue, reason: 'les bulles ne reviendront pas');
    await tearDownApp(tester);
  });

  test('en anglais, la zone conseillée n\'est jamais une mini-zone masquée', () {
    final data = _shared;
    final progress = MapProgress()..setOpenAll(true);
    final game = ContinentGame(progress, data: data)..locale = 'en';
    // Depuis chaque zone, la zone conseillée (ce que « Continuer » ouvre) est jouable en anglais.
    for (final from in data.map.zones.where((z) => !z.isReserve)) {
      final z = game.rules.recommendedZone(lastZoneId: from.id);
      expect(z, isNotNull);
      expect(game.hidden(z!), isFalse, reason: 'depuis ${from.id} : ${z.id} (${z.funKind})');
      expect(data.isComingSoon(z), isFalse);
    }
  });
}

// 2.2.0 : le Carnet (demande de joueurs : « relire les énigmes déjà validées »,
// avis Play du 17/12 ; validé par Damien le 20/12). Tous les films déjà trouvés
// au même endroit, ouverts par la pastille des étoiles du continent ; un
// toucher rouvre la révélation d'un film, sans rien changer à la partie.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/fun_quiz.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/carnet.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/carnet_screen.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/picto_view.dart';
import 'package:cine_devinette/continent/ui/riddle_runner.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:cine_devinette/widgets/result_overlay.dart';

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

class _Harness {
  final String lang;
  _Harness({this.lang = 'fr'});

  final SaveService save = SaveService();
  late final AppSettings settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false;
  late final GameState game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  final MapProgress progress = MapProgress()..coachDone = true;
  final ContinentData data = _shared;
  late final ContinentGame continent = ContinentGame(progress, data: data)..locale = lang;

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
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          home: const ContinentScreen(),
        ),
      );

  void find(ZoneRiddle r) => progress.setStatus(r.key, RiddleStatus.found);

  void completeZone(MapZone z) => data.riddlesOf(z.id).forEach(find);

  /// Une mini-zone fun jouable dans les deux langues, et une masquée en anglais.
  MapZone get funBoth =>
      data.map.zones.firstWhere((z) => z.isFun && data.riddlesOf(z.id).isNotEmpty && !data.funHiddenIn(z, 'en'));
  MapZone get funFrOnly =>
      data.map.zones.firstWhere((z) => z.isFun && data.riddlesOf(z.id).isNotEmpty && data.funHiddenIn(z, 'en'));

  Carnet carnet([String locale = 'fr']) => Carnet.build(data, progress.statusOf, locale: locale);
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {int tries = 80}) async {
  for (var i = 0; i < tries && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _waitGone(WidgetTester tester, Finder finder, {int tries = 80}) async {
  for (var i = 0; i < tries && finder.evaluate().isNotEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String _plain(WidgetTester tester, Key key) {
  final t = tester.widget<Text>(find.byKey(key));
  return t.data ?? t.textSpan!.toPlainText();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Carnet : la liste (sans écran)', () {
    test('nouveau joueur : carnet vide, et le total est celui des films de la carte', () {
      final h = _Harness();
      final c = h.carnet();
      expect(c.isEmpty, isTrue);
      expect(c.regions, isEmpty);
      expect(c.funFound, 0);
      final map = h.data.map;
      final written = map.zones.where((z) => z.isWritten).fold(0, (n, z) => n + h.data.riddlesOf(z.id).length);
      final pictos = map.zones.where((z) => z.isPictos).fold(0, (n, z) => n + h.data.riddlesOf(z.id).length);
      expect(written, 350, reason: 'les 350 énigmes écrites de la carte');
      expect(c.total, written + pictos, reason: 'énigmes écrites + Storyboards, sans les questions fun');
      // Le total des étoiles compte en plus les questions des mini-zones fun.
      expect(h.continent.rules.totalStars, greaterThan(c.total));
    });

    test('films trouvés seulement, rangés par région dans l\'ordre d\'ouverture, puis par zone', () {
      final h = _Harness();
      final map = h.data.map;
      final start = map.startZone, premiere = map.premiereZone!;
      // Une zone écrite d'une AUTRE région, plus loin dans l'ordre d'ouverture.
      final far = map.zones.firstWhere(
          (z) => z.isWritten && map.order.indexOf(z.regionId) > map.order.indexOf(start.regionId));
      h.find(h.data.riddlesOf(far.id)[2]); // trouvé en premier : l'ordre du carnet n'est pas celui du jeu
      h.completeZone(start);
      final p = h.data.riddlesOf(premiere.id);
      h.find(p[3]);
      h.find(p[0]);
      // Une énigme ratée et une passée : elles n'entrent pas.
      h.progress.setStatus(p[1].key, RiddleStatus.failed);
      h.progress.setStatus(p[2].key, RiddleStatus.skipped);
      // Deux réponses d'une mini-zone fun : des étoiles, pas des films.
      final fun = h.data.riddlesOf(h.funBoth.id);
      h.find(fun[0]);
      h.find(fun[1]);

      final c = h.carnet();
      expect(c.films, 5 + 2 + 1);
      expect(c.funFound, 2);
      expect(h.continent.rules.stars, c.films + c.funFound, reason: 'étoiles = films + questions fun');
      expect([for (final r in c.regions) r.region.id], [start.regionId, far.regionId]);
      final first = c.regions.first;
      expect(first.films, 7);
      // Les zones dans l'ordre de la carte, les films dans l'ordre de la zone.
      final order = [for (final z in map.zonesOf(start.regionId)) z.id];
      final ids = [for (final z in first.zones) z.zone.id];
      expect(ids, [...ids]..sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b))));
      expect(ids.toSet(), {start.id, premiere.id});
      final zp = first.zones.firstWhere((z) => z.zone.id == premiere.id);
      expect([for (final r in zp.found) r.key], [p[0].key, p[3].key]);
      expect(zp.total, p.length);
      // Aucune question fun, aucun film non trouvé.
      final keys = {for (final r in c.regions) for (final z in r.zones) for (final f in z.found) f.key};
      expect(keys.any((k) => k.startsWith('fun:')), isFalse);
      expect(keys.every((k) => h.progress.statusOf(k) == RiddleStatus.found), isTrue);
      expect(keys.length, c.films);
    });

    test('en anglais, les questions d\'une mini-zone masquée ne comptent pas', () {
      final h = _Harness(lang: 'en');
      h.find(h.data.riddlesOf(h.funFrOnly.id).first);
      h.find(h.data.riddlesOf(h.funBoth.id).first);
      expect(h.carnet('fr').funFound, 2);
      expect(h.carnet('en').funFound, 1);
      expect(h.continent.rules.stars, 1, reason: 'la carte anglaise ne compte pas la zone masquée');
      expect(h.carnet('en').total, h.carnet('fr').total, reason: 'les films sont les mêmes dans les deux langues');
    });

    test('ancien joueur de la 1.0.x : ses énigmes reprises sont dans le carnet', () {
      final h = _Harness();
      final start = h.data.map.startZone;
      final keys = [for (final r in h.data.riddlesOf(start.id).take(3)) r.key];
      h.progress.importFoundKeys(keys);
      final c = h.carnet();
      expect(c.films, 3);
      expect([for (final f in c.regions.single.zones.single.found) f.key], keys);
    });

    test('début du pitch : les vrais noms, plus aucune accolade', () {
      for (final z in _shared.map.zones.where((z) => z.isWritten)) {
        for (final r in _shared.riddlesOf(z.id).whereType<WrittenRiddle>()) {
          for (final loc in const ['fr', 'en']) {
            final text = carnetPitch(r.puzzle, loc);
            expect(text, isNotEmpty, reason: '${r.key} $loc');
            expect(text.contains('{') || text.contains('}'), isFalse, reason: '${r.key} $loc : $text');
          }
        }
      }
    });
  });

  group('Carnet : l\'écran', () {
    Future<void> pumpContinent(WidgetTester tester, _Harness h) async {
      tester.view.physicalSize = const Size(1080, 2268);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      addTearDown(() => HttpOverrides.global = previous);
      await tester.pumpWidget(h.app());
      await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
      expect(find.byKey(const ValueKey('continent-view')), findsOneWidget, reason: 'carte chargée');
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> openCarnet(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('continentStars')));
      await _waitFor(tester, find.byType(CarnetScreen));
      expect(find.byType(CarnetScreen), findsOneWidget, reason: 'la pastille des étoiles ouvre le Carnet');
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> tearDownApp(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
    }

    // Un seul test d'écran pour tous les cas : les images de la carte restent
    // en cache d'un cas à l'autre (comme continent_continue_test).
    testWidgets('pastille des étoiles, liste sans spoiler, relecture et retour au carnet', (tester) async {
      // 1. Nouveau joueur : un carnet vide, qui le dit.
      {
        final h = _Harness();
        await pumpContinent(tester, h);
        await openCarnet(tester);
        expect(find.byKey(const ValueKey('carnetEmpty')), findsOneWidget);
        expect(find.byKey(const ValueKey('carnetList')), findsNothing);
        expect(_plain(tester, const ValueKey('carnetLede')), '0 film retrouvé sur ${h.carnet().total}');
        await tester.tap(find.byKey(const ValueKey('carnetBack')));
        await _waitGone(tester, find.byType(CarnetScreen));
        expect(find.byType(CarnetScreen), findsNothing, reason: 'la flèche ramène à la carte');
        await tearDownApp(tester);
      }

      // 2. Des films trouvés : ils y sont, les autres n'y sont pas, et les
      // étoiles en plus sont expliquées.
      {
        final h = _Harness();
        final map = h.data.map;
        final start = map.startZone, premiere = map.premiereZone!;
        h.completeZone(start);
        final p = h.data.riddlesOf(premiere.id).cast<PictoZoneRiddle>();
        h.find(p[0]);
        h.find(p[1]);
        await pumpContinent(tester, h);
        final starsBefore = h.continent.rules.stars;
        await openCarnet(tester);

        expect(_plain(tester, const ValueKey('carnetLede')), '7 films retrouvés sur ${h.carnet().total}');
        expect(find.byKey(const ValueKey('carnetStarsLine')), findsNothing, reason: '7 ★ = 7 films : rien à expliquer');
        // Chaque film trouvé a sa ligne ou sa vignette.
        for (final r in h.data.riddlesOf(start.id)) {
          expect(find.byKey(ValueKey('carnetFilm:${r.key}')), findsOneWidget);
        }
        final w = h.data.riddlesOf(start.id).first as WrittenRiddle;
        expect(find.text('${w.puzzle.title} (${w.puzzle.year})'), findsOneWidget);
        expect(find.text(carnetPitch(w.puzzle, 'fr')), findsOneWidget);
        expect(find.byKey(ValueKey('carnetFilm:${p[0].key}')), findsOneWidget);
        expect(find.text(p[1].picto.titre), findsOneWidget);
        // Aucun spoiler : ni ligne, ni titre pour un film pas encore trouvé.
        expect(find.byKey(ValueKey('carnetFilm:${p[2].key}')), findsNothing);
        expect(find.text(p[2].picto.titre), findsNothing);
        final other = map.zones.firstWhere((z) => z.isWritten && z.id != start.id);
        final ow = h.data.riddlesOf(other.id).first as WrittenRiddle;
        expect(find.byKey(ValueKey('carnetFilm:${ow.key}')), findsNothing);
        expect(find.textContaining(ow.puzzle.title), findsNothing);

        // 3. Relecture d'une énigme écrite : la révélation, puis retour au carnet.
        await tester.tap(find.byKey(ValueKey('carnetFilm:${w.key}')));
        await _waitFor(tester, find.byType(RiddleRunner));
        final runner = tester.widget<RiddleRunner>(find.byType(RiddleRunner));
        expect(runner.rereadOnly, isTrue);
        expect(runner.zone?.id, start.id);
        await _waitFor(tester, find.byType(ResultOverlay));
        expect(find.byType(ResultOverlay), findsOneWidget, reason: 'la révélation, pas une énigme à rejouer');
        expect(find.text('RETOUR AU CARNET'), findsOneWidget);
        expect(find.text('ÉNIGME SUIVANTE'), findsNothing);
        await tester.ensureVisible(find.text('RETOUR AU CARNET'));
        await tester.pump();
        await tester.tap(find.text('RETOUR AU CARNET'));
        await _waitGone(tester, find.byType(RiddleRunner));
        expect(find.byType(RiddleRunner), findsNothing);
        expect(find.byType(CarnetScreen), findsOneWidget, reason: 'on revient au carnet, pas à la carte');

        // 4. Relecture d'un Storyboard : « Déjà trouvée », puis retour au carnet.
        await tester.tap(find.byKey(ValueKey('carnetFilm:${p[1].key}')));
        await _waitFor(tester, find.byType(PictoRiddleView));
        expect(tester.widget<RiddleRunner>(find.byType(RiddleRunner)).rereadOnly, isTrue);
        expect(find.textContaining('Déjà trouvée'), findsOneWidget);
        expect(find.text('RETOUR AU CARNET'), findsOneWidget);
        await tester.ensureVisible(find.text('RETOUR AU CARNET'));
        await tester.pump();
        await tester.tap(find.text('RETOUR AU CARNET'));
        await _waitGone(tester, find.byType(RiddleRunner));
        expect(find.byType(CarnetScreen), findsOneWidget);

        // Rien n'a changé dans la partie.
        expect(h.continent.rules.stars, starsBefore);
        expect(h.carnet().films, 7);
        expect(h.progress.riddlesSinceAd, 7, reason: 'une relecture ne compte pas pour la pub forcée');

        // 5. Une région se plie et se déplie.
        final region = ValueKey('carnetRegion:${start.regionId}');
        await tester.tap(find.byKey(region));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(ValueKey('carnetFilm:${w.key}')), findsNothing);
        await tester.tap(find.byKey(region));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(ValueKey('carnetFilm:${w.key}')), findsOneWidget);
        await tearDownApp(tester);
      }

      // 6. Étoiles et films : l'écart (questions des pauses fun) est expliqué.
      {
        final h = _Harness();
        h.completeZone(h.data.map.startZone);
        final fun = h.data.riddlesOf(h.funBoth.id);
        h.find(fun[0]);
        h.find(fun[1]);
        await pumpContinent(tester, h);
        expect(h.continent.rules.stars, 7);
        await openCarnet(tester);
        expect(_plain(tester, const ValueKey('carnetLede')), '5 films retrouvés sur ${h.carnet().total}');
        expect(_plain(tester, const ValueKey('carnetStarsLine')), '7 ★ en tout : 5 films + 2 questions des pauses fun');
        await tearDownApp(tester);
      }

      // 7. En anglais.
      {
        final h = _Harness(lang: 'en');
        h.completeZone(h.data.map.startZone);
        h.find(h.data.riddlesOf(h.funBoth.id).first);
        await pumpContinent(tester, h);
        await openCarnet(tester);
        expect(find.text('NOTEBOOK'), findsOneWidget);
        expect(_plain(tester, const ValueKey('carnetLede')), '5 movies found out of ${h.carnet('en').total}');
        expect(_plain(tester, const ValueKey('carnetStarsLine')), '6 ★ in all: 5 movies + 1 fun-break question');
        final w = h.data.riddlesOf(h.data.map.startZone.id).first as WrittenRiddle;
        expect(find.text('${w.puzzle.titleUs} (${w.puzzle.year})'), findsOneWidget);
        await tearDownApp(tester);
      }
    });
  });
}

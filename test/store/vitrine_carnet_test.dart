// Banc de captures du Carnet (2.2.0), sans téléphone : le vrai code, rendu aux tailles des stores, en FR et en EN.
// Sert à relire l'écran en grand avant l'essai sur le OnePlus (1B, 20/12/2026).
//
//   flutter test test/store/vitrine_carnet_test.dart --dart-define=CAPTURE=true [--dart-define=OUT=<dossier>]
//
// Même partie que la maquette validée par Damien le 20/12 : 26 films trouvés (Cœur du cinéma : Blockbusters · 1,
// Premières images, 3 comédies romantiques ; 7 dans les Canyons, 4 dans les Pics, 2 dans la Forêt) et 5 questions fun.
// Sans CAPTURE, le test déroule les écrans sans rien écrire.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/logic/carnet.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/carnet_screen.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/picto_view.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:cine_devinette/theme/app_theme.dart';
import 'package:cine_devinette/widgets/result_overlay.dart';

import 'vitrine_support.dart';

const _out = String.fromEnvironment('OUT', defaultValue: 'build/vitrine-carnet');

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

  void find(ZoneRiddle r) => progress.setStatus(r.key, RiddleStatus.found);

  MapZone written(String monde, int half) =>
      _shared.map.zones.firstWhere((z) => z.isWritten && z.monde == monde && (z.half ?? 1) == half);

  /// La partie de la maquette : 26 films et 5 questions fun.
  void seed() {
    final map = _shared.map;
    final start = map.startZone, premiere = map.premiereZone!;
    _shared.riddlesOf(start.id).forEach(find);
    _shared.riddlesOf(premiere.id).forEach(find);
    final romance = _shared.riddlesOf(written('Comédies romantiques', 1).id);
    for (final i in [0, 1, 4]) {
      find(romance[i]);
    }
    void some(int regionId, int count) {
      var left = count;
      for (final z in map.zonesOf(regionId)) {
        if (!Carnet.isFilmZone(_shared, z)) continue;
        for (final r in _shared.riddlesOf(z.id)) {
          if (left == 0) return;
          find(r);
          left--;
        }
      }
    }

    some(1, 7); // Canyons Écarlates
    some(2, 4); // Pics de Givre
    some(6, 2); // Grande Forêt
    final fun = map.zones.firstWhere((z) => z.isFun && _shared.riddlesOf(z.id).isNotEmpty && !_shared.funHiddenIn(z, 'en'));
    _shared.riddlesOf(fun.id).forEach(find);
    progress.setLastZone(start.id);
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

  testWidgets('Carnet : Play et iPad 13 pouces, en FR et en EN', (tester) async {
    for (final d in [playPhone, ipad13]) {
      for (final locale in ['fr', 'en']) {
        final h = _Harness(locale)..seed();
        useDevice(tester, d);
        final previous = HttpOverrides.current;
        HttpOverrides.global = _NoNetwork();
        await tester.pumpWidget(h.app());
        await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
        await vitrineSettle(tester);
        Future<void> shot(String name) => vitrineShot(tester,
            shotKey: h.shotKey, d: d, out: '$_out/${d.name}/$locale/$name', label: '${d.name} $locale $name');

        await shot('0-continent');
        await tester.tap(find.byKey(const ValueKey('continentStars')));
        await _waitFor(tester, find.byType(CarnetScreen));
        await vitrineSettle(tester);
        expect(h.continent.rules.stars, 31);
        await shot('1-carnet');

        final start = _shared.map.startZone;
        await tester.tap(find.byKey(ValueKey('carnetFilm:${_shared.riddlesOf(start.id)[2].key}')));
        await _waitFor(tester, find.byType(ResultOverlay));
        await vitrineSettle(tester);
        await shot('2-relecture-ecrite');
        Navigator.of(tester.element(find.byType(CarnetScreen, skipOffstage: false))).pop();
        await vitrineSettle(tester);

        final premiere = _shared.map.premiereZone!;
        await tester.tap(find.byKey(ValueKey('carnetFilm:${_shared.riddlesOf(premiere.id)[0].key}')));
        await _waitFor(tester, find.byType(PictoRiddleView));
        await vitrineSettle(tester);
        await shot('3-relecture-storyboard');

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        HttpOverrides.global = previous;
      }
    }
  });
}

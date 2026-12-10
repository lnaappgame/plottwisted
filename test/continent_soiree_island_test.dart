// 2.1.0 : l'île de la Soirée sur la carte du continent. En français, elle
// ouvre le mode Soirée ; en anglais elle n'existe pas (contenu FR seulement).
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
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/islands.dart';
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
  final String locale;
  _Harness(this.locale);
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
          ChangeNotifierProvider.value(value: progress),
          Provider.value(value: continent),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(locale),
          home: const ContinentScreen(),
        ),
      );
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {int tries = 80}) async {
  for (var i = 0; i < tries && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _medal = ValueKey('island:soiree');
const _edge = ValueKey('edge:island-soiree');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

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

  int count(Finder f) => f.evaluate().length;

  // Un seul test d'écran (les images de la carte restent en cache d'un cas à
  // l'autre, comme continent_overlap_test).
  testWidgets('île de la Soirée : ouvre le mode Soirée en français, absente en anglais', (tester) async {
    // Français : le médaillon, ou sa flèche de bord s'il est hors champ.
    {
      final h = _Harness('fr');
      await pumpContinent(tester, h);
      expect(count(find.byKey(_medal)) + count(find.byKey(_edge)), 1);
      if (find.byKey(_medal).evaluate().isEmpty) {
        // Hors champ : la flèche de bord amène l'île à l'écran.
        await tester.tap(find.byKey(_edge));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
      }
      // De loin, le médaillon seul (le nom revient en zoomant).
      expect(find.byKey(_medal), findsOneWidget);
      await tester.tap(find.byKey(_medal));
      await _waitFor(tester, find.byType(SoireeSetupScreen));
      expect(find.byType(SoireeSetupScreen), findsOneWidget, reason: 'le mode Soirée s\'ouvre');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2)); // claquette et sauvegarde différée
    }
    // Anglais : pas d'île de la Soirée, les autres îles restent.
    {
      final h = _Harness('en');
      await pumpContinent(tester, h);
      expect(count(find.byKey(_medal)) + count(find.byKey(_edge)), 0);
      expect(
          count(find.byKey(const ValueKey('island:defi'))) +
              count(find.byKey(const ValueKey('edge:island-defi'))),
          1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  test('la soirée de Noël s\'annonce du 18 décembre au 6 janvier', () {
    expect(christmasPartyIsNew(DateTime(2026, 12, 17, 23, 59)), isFalse);
    expect(christmasPartyIsNew(DateTime(2026, 12, 18)), isTrue);
    expect(christmasPartyIsNew(DateTime(2027, 1, 6, 23)), isTrue);
    expect(christmasPartyIsNew(DateTime(2027, 1, 7)), isFalse);
  });
}

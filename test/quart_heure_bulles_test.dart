// Trois bulles à la première arrivée sur la carte (2.2.0, « premier quart d'heure ») : le but (nombres lus dans les
// règles), l'énigme du jour, la première zone ; le toucher de la dernière lance la première énigme comme CONTINUER ;
// plus de fenêtre « Comment jouer » d'office ; « Revoir les bulles » ne lance rien.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/coach_marks.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/region_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/instructions_screen.dart';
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

ContinentData _data() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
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

class _Harness {
  _Harness({required bool coachDone, this.withDaily = true, this.locale = 'fr'}) {
    progress.coachDone = coachDone;
  }
  final bool withDaily;
  final String locale;
  final SaveService save = SaveService();
  late final AppSettings settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false
    ..locale = locale;
  late final GameState game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  final MapProgress progress = MapProgress();
  final ContinentData data = _data();
  late final ContinentGame continent = ContinentGame(progress, data: data)..locale = locale;
  late final DailyRiddleState daily = DailyRiddleState(saveService: save, clock: () => DateTime(2027, 1, 14, 8, 12));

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
          if (withDaily) ChangeNotifierProvider.value(value: daily),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ContinentHome(),
        ),
      );
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {int tries = 60}) async {
  for (var i = 0; i < tries && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String _bubbleText(WidgetTester tester) => tester.widget<CoachOverlay>(find.byType(CoachOverlay)).step.text;

Future<void> _tapBubble(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('coachOverlay')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> boot(WidgetTester tester, _Harness h) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previous = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previous);
    // Les images de la carte sont gardées d'un test à l'autre (MapAssets) : un avenir né dans l'horloge simulée d'un
    // test précédent ne se réveille plus dans le suivant. On les charge donc dans le vrai temps, avant d'afficher.
    await tester.runAsync(() async {
      await MapAssets.image(rootBundle, MapAssets.continentImage);
      await MapAssets.mask(rootBundle, MapAssets.continentMask);
    });
    if (h.withDaily) await tester.runAsync(h.daily.load);
    await tester.pumpWidget(h.app());
    await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
    await tester.pump();
  }

  group('textes des bulles', () {
    testWidgets('FR : trois bulles, nombres lus dans les règles, zone de départ nommée', (tester) async {
      final h = _Harness(coachDone: false);
      await boot(tester, h);
      await _waitFor(tester, find.byType(CoachOverlay));
      final regions = h.data.map.regions.where((r) => !r.reserve).length;
      final stars = h.continent.rules.totalStars;
      expect(_bubbleText(tester), 'Voici le Continent du cinéma : $regions régions, $stars étoiles à gagner. Ton but : le conquérir, zone par zone.');
      await _tapBubble(tester);
      expect(_bubbleText(tester),
          'Chaque jour, une énigme du jour ici, la même pour tous. 30 secondes, 1 joker, et une série à faire grandir.');
      await _tapBubble(tester);
      final zone = h.data.zoneName(h.data.map.startZone, 'fr');
      expect(_bubbleText(tester), 'Ta première zone : $zone.\n5 titres trouvés = 5 ★ = zone conquise. Touche pour commencer !');
      expect(find.byType(InstructionsScreen), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('EN : mêmes trois bulles', (tester) async {
      final h = _Harness(coachDone: false, locale: 'en');
      await boot(tester, h);
      await _waitFor(tester, find.byType(CoachOverlay));
      final regions = h.data.map.regions.where((r) => !r.reserve).length;
      final stars = h.continent.rules.totalStars;
      expect(_bubbleText(tester),
          'This is the Continent of Cinema: $regions regions, $stars stars to win. Your goal: conquer it, zone by zone.');
      await _tapBubble(tester);
      expect(_bubbleText(tester),
          'Every day, a daily riddle here, the same for everyone. 30 seconds, 1 joker, and a streak to grow.');
      await _tapBubble(tester);
      final zone = h.data.zoneName(h.data.map.startZone, 'en');
      expect(_bubbleText(tester), 'Your first zone: $zone.\n5 titles found = 5 ★ = zone conquered. Tap to start!');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('déroulement', () {
    testWidgets('première arrivée : la dernière bulle lance la première énigme comme CONTINUER, sans « Comment jouer »',
        (tester) async {
      final h = _Harness(coachDone: false);
      await boot(tester, h);
      await _waitFor(tester, find.byType(CoachOverlay));
      await _tapBubble(tester);
      await _tapBubble(tester);
      expect(find.byType(CoachOverlay), findsOneWidget);
      await _tapBubble(tester); // la 3e
      expect(h.progress.coachDone, isTrue);
      await _waitFor(tester, find.byType(RegionScreen, skipOffstage: false));
      expect(find.byType(RegionScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(InstructionsScreen, skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('sans bandeau de l\'énigme du jour : deux bulles seulement', (tester) async {
      final h = _Harness(coachDone: false, withDaily: false);
      await boot(tester, h);
      await _waitFor(tester, find.byType(CoachOverlay));
      await _tapBubble(tester);
      expect(_bubbleText(tester), startsWith('Ta première zone'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('« Revoir les bulles » depuis l\'aide : rien n\'est lancé à la dernière', (tester) async {
      final h = _Harness(coachDone: true);
      await boot(tester, h);
      expect(find.byType(CoachOverlay), findsNothing);
      await tester.tap(find.byKey(const ValueKey('continentHelp')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.textContaining('Revoir les bulles'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CoachOverlay), findsOneWidget);
      await _tapBubble(tester);
      await _tapBubble(tester);
      await _tapBubble(tester);
      expect(find.byType(CoachOverlay), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RegionScreen, skipOffstage: false), findsNothing);
      expect(find.byType(InstructionsScreen, skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}

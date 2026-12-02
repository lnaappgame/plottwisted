import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/zone_sheet.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';

ContinentData _data() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
    );


/// Les polices Google Fonts sont téléchargées à l'exécution : en test, la
/// requête est mise en attente pour toujours (au lieu d'échouer en 400
/// pendant `runAsync`, ce qui ferait échouer le test).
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('la carte s\'affiche, avec ses régions, ses îles et sa barre du haut', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previousOverrides);

    final save = SaveService();
    final settings = AppSettings(saveService: save)
      ..sfxOn = false
      ..vibrationsOn = false;
    final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
    final progress = MapProgress()..coachDone = true;
    final data = _data();
    final continent = ContinentGame(progress, data: data);

    await tester.pumpWidget(MultiProvider(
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
        home: ContinentHome(),
      ),
    ));
    // Décodage des images et calcul du calque (isolat) : vrai temps.
    for (var i = 0; i < 40 && find.byKey(const ValueKey('continent-view')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }
    await tester.pump();
    // Vue d'ensemble (retour de Damien, 02/12) : aucun nom de région, la
    // flèche « ICI » seule sur les terres.
    expect(find.text('Cœur du cinéma'), findsNothing);
    expect(find.byKey(const ValueKey('recommended-arrow-far')), findsOneWidget);
    expect(find.byKey(const ValueKey('recommended-arrow')), findsNothing);
    // Le Phare du Défi : son médaillon s'il est dans le champ, sinon sa flèche
    // de bord à la place (jamais les deux, jamais un médaillon coupé).
    expect(
        find.byKey(const ValueKey('island:defi')).evaluate().length +
            find.byKey(const ValueKey('edge:island-defi')).evaluate().length,
        1);
    expect(find.text('0 / 490'), findsOneWidget); // 350 énigmes écrites + 140 Storyboards
    // En zoomant : les noms (petites étiquettes), puis les étoiles.
    await tester.tap(find.byKey(const ValueKey('zoomIn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Cœur du cinéma'), findsOneWidget);
    expect(find.byKey(const ValueKey('recommended-arrow')), findsOneWidget);
    expect(find.byKey(const ValueKey('recommended-arrow-far')), findsNothing);
    expect(find.textContaining('★ 0/'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('zoomIn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Cœur du cinéma'), findsOneWidget);
    expect(find.textContaining('★ 0/'), findsWidgets);
    expect(tester.takeException(), isNull);

    // La fiche d'une zone ouverte liste ses 5 énigmes.
    final start = data.map.startZone;
    expect(continent.rules.zoneAccessible(start.id), isTrue);
    progress.setStatus(data.riddlesOf(start.id).first.key, RiddleStatus.found);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: progress),
        Provider.value(value: continent),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('fr'),
        home: Scaffold(body: ZoneSheet(zoneId: start.id)),
      ),
    ));
    await tester.pump();
    expect(find.text('BLOCKBUSTERS · 1'), findsOneWidget);
    expect(find.text('1 / 5 ★'), findsOneWidget);
    expect(find.textContaining('GLADIATOR'), findsOneWidget); // trouvée : titre affiché
    expect(find.text('Énigme 2'), findsOneWidget);
    expect(find.textContaining('CONTINUER'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
    progress.dispose();
  });
}

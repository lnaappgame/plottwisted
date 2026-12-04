// Sortie 2.0.0, B4 : à l'écran, la carte anglaise ne montre pas les
// mini-zones fun sans questions en anglais (Titres absurdes, Anecdotes) ; le
// Bêtisier reste. En français, toutes sont là.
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
import 'package:cine_devinette/continent/ui/region_screen.dart';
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('région avec des mini-zones fun : étiquettes selon la langue du jeu', (tester) async {
    tester.view.physicalSize = const Size(1080, 2268);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previousOverrides);

    final data = _data();
    // Une région qui a à la fois des Titres absurdes et du Bêtisier, sinon des Titres absurdes.
    int? regionWith(String kind) => data.map.zones.where((z) => z.funKind == kind).firstOrNull?.regionId;
    final regionId = data.map.regions
            .where((r) =>
                data.map.zonesOf(r.id).any((z) => z.funKind == 'absurde') &&
                data.map.zonesOf(r.id).any((z) => z.funKind == 'betisier'))
            .firstOrNull
            ?.id ??
        regionWith('absurde')!;
    final funZones = data.map.zonesOf(regionId).where((z) => z.isFun).toList();
    expect(funZones, isNotEmpty);

    for (final locale in ['fr', 'en']) {
      final save = SaveService();
      final settings = AppSettings(saveService: save)
        ..sfxOn = false
        ..vibrationsOn = false
        ..locale = locale;
      final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
      final progress = MapProgress()
        ..coachDone = true
        ..setOpenAll(true);
      final continent = ContinentGame(progress, data: data)..locale = locale;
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
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(locale),
          home: RegionScreen(regionId: regionId),
        ),
      ));
      for (var i = 0; i < 60 && find.byKey(const ValueKey('zoomIn')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 300));
      for (final z in funZones) {
        final label = find.byKey(ValueKey('zone-label-${z.id}'));
        final hidden = locale == 'en' && z.funKind != 'betisier';
        expect(label, hidden ? findsNothing : findsOneWidget, reason: '$locale : zone ${z.id} (${z.funKind})');
      }
      // Une zone écrite de la région garde son étiquette dans les deux langues.
      final written = data.map.zonesOf(regionId).firstWhere((z) => z.isWritten);
      expect(find.byKey(ValueKey('zone-label-${written.id}')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
    }
  });
}

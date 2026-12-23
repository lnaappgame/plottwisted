// Invitation unique à l'énigme du jour (2.2.0, « premier quart d'heure ») : la fenêtre, ses conditions
// (2e zone conquise, énigme d'aujourd'hui pas trouvée, jamais deux fois, jamais par-dessus une autre fenêtre),
// sa mesure `daily_invite {choice}` (texte) et le drapeau sauvegardé, lu de façon tolérante.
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
import 'package:cine_devinette/continent/ui/daily_invite_ui.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';

final _now = DateTime(2027, 1, 14, 8, 12);

ContinentData _data() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
    );

class _Harness {
  _Harness({this.locale = 'fr', int conquered = 2}) {
    final map = data.map;
    final zones = [map.startZone, map.premiereZone!, ...map.zonesOf(map.startZone.regionId).where((z) => z.isWritten)]
        .toSet()
        .take(conquered);
    for (final z in zones) {
      for (final r in data.riddlesOf(z.id)) {
        progress.setStatus(r.key, RiddleStatus.found);
      }
    }
  }
  final String locale;
  final save = SaveService();
  late final settings = AppSettings(saveService: save)..locale = locale;
  late final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  late final daily = DailyRiddleState(saveService: save, clock: () => _now);
  final progress = MapProgress();
  final data = _data();
  late final continent = ContinentGame(progress, data: data)..locale = locale;

  Widget app() => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider.value(value: daily),
          ChangeNotifierProvider.value(value: progress),
          Provider.value(value: continent),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const ValueKey('go'),
                  onPressed: () => maybeShowDailyInvite(context),
                  child: const Text('go'),
                ),
              ),
            ),
          ),
        ),
      );
}

void main() {
  late Map<String, Map<String, Object>> sent;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AnalyticsService.resetForTests();
    AnalyticsService.supportedOverride = true;
    AnalyticsService.consentDecided(true);
    sent = {};
    AnalyticsService.sender = (name, params) async => sent[name] = params;
  });
  tearDown(AnalyticsService.resetForTests);

  Future<_Harness> pump(WidgetTester tester, {String locale = 'fr', int conquered = 2, bool load = true}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final h = _Harness(locale: locale, conquered: conquered);
    addTearDown(h.game.dispose);
    if (load) await tester.runAsync(h.daily.load);
    await tester.pumpWidget(h.app());
    await tester.pump();
    // La sauvegarde différée (600 ms) de la progression posée par le harnais doit partir avant la fin du test.
    await tester.pump(const Duration(seconds: 1));
    return h;
  }

  Future<void> go(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('go')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 400));
  }

  test('le nom de l\'événement n\'est pas réservé par Firebase', () {
    expect(AnalyticsService.isReservedName('daily_invite'), isFalse);
  });

  group('le drapeau', () {
    test('absent d\'une ancienne sauvegarde : pas encore montrée ; gardé une fois posé', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final s = DailyRiddleState(saveService: SaveService(), clock: () => _now);
      await s.load();
      expect(s.inviteShown, isFalse);
      expect(s.toJson()['inviteShown'], isFalse);
      await s.markInviteShown();
      final again = DailyRiddleState(saveService: SaveService(), clock: () => _now);
      await again.load();
      expect(again.inviteShown, isTrue);
    });
  });

  group('la fenêtre', () {
    testWidgets('FR : titre, texte et boutons validés ; « Plus tard » mesure later et ne revient pas', (tester) async {
      final h = await pump(tester);
      await go(tester);
      expect(find.text("L'ÉNIGME DU JOUR"), findsOneWidget);
      expect(
          find.text("Chaque jour, une énigme, la même pour tous les joueurs. Trouve celle d'aujourd'hui : "
              '1 joker tout de suite, et ta série de jours commence.'),
          findsOneWidget);
      expect(find.text("JOUER L'ÉNIGME DU JOUR"), findsOneWidget);
      expect(find.text('Plus tard'), findsOneWidget);
      expect(h.daily.inviteShown, isTrue);
      await tester.tap(find.byKey(const ValueKey('dailyInviteLater')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('dailyInvite')), findsNothing);
      expect(sent['daily_invite'], {'choice': 'later'});
      // Jamais deux fois.
      await go(tester);
      expect(find.byKey(const ValueKey('dailyInvite')), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('EN : textes anglais ; « PLAY THE DAILY RIDDLE » ouvre l\'énigme du jour et mesure play', (tester) async {
      await pump(tester, locale: 'en');
      await go(tester);
      expect(find.text('THE DAILY RIDDLE'), findsOneWidget);
      expect(
          find.text("One riddle a day, the same for every player. Solve today's: 1 joker right away, "
              'and your streak begins.'),
          findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dailyInvitePlay')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500)); // la fenêtre se ferme, puis l'écran s'empile
      expect(sent['daily_invite'], {'choice': 'play'});
      expect(find.byType(DailyScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('les conditions', () {
    testWidgets('une seule zone conquise : rien', (tester) async {
      final h = await pump(tester, conquered: 1);
      await go(tester);
      expect(find.byKey(const ValueKey('dailyInvite')), findsNothing);
      expect(h.daily.inviteShown, isFalse);
    });

    testWidgets('l\'énigme d\'aujourd\'hui déjà trouvée : rien, et le drapeau reste libre', (tester) async {
      final h = await pump(tester);
      h.daily.streak.solve(h.daily.today, h.daily.today);
      await go(tester);
      expect(find.byKey(const ValueKey('dailyInvite')), findsNothing);
      expect(h.daily.inviteShown, isFalse);
    });

    testWidgets('état de l\'énigme du jour pas chargé : rien', (tester) async {
      final h = await pump(tester, load: false);
      await go(tester);
      expect(find.byKey(const ValueKey('dailyInvite')), findsNothing);
      expect(h.daily.inviteShown, isFalse);
    });

    testWidgets('par-dessus une autre fenêtre : rien, sans marquer le drapeau', (tester) async {
      final h = await pump(tester);
      final context = tester.element(find.byKey(const ValueKey('go')));
      // Une fenêtre déjà ouverte sur la carte : le contexte de la carte n'est plus la route courante.
      unawaited(showDialog<void>(context: context, builder: (_) => const AlertDialog(content: Text('autre'))));
      await tester.pump(const Duration(milliseconds: 300));
      await maybeShowDailyInvite(context);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('dailyInvite')), findsNothing);
      expect(h.daily.inviteShown, isFalse);
    });
  });
}


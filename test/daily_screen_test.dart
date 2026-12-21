// Énigme du jour (2.2.0) : l'écran (lib/continent/ui/daily_screen.dart) et le bandeau de la carte
// (lib/continent/ui/daily_banner.dart), selon la maquette VwGSvgNpxDWbRh89GnV9Z3.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/logic/daily_config.dart';
import 'package:cine_devinette/continent/logic/daily_qcm.dart';
import 'package:cine_devinette/continent/logic/daily_riddle.dart';
import 'package:cine_devinette/continent/ui/daily_banner.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/models/joker.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';

/// Jeudi 14 janvier 2027 : l'énigme n° 71 (Heat), jour 70 du calendrier.
final _now = DateTime(2027, 1, 14, 8, 12);
const _today = 70;

class _Harness {
  final String locale;
  _Harness({this.locale = 'fr'});
  final save = SaveService();
  late final settings = AppSettings(saveService: save)..locale = locale;
  late final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  late final daily = DailyRiddleState(saveService: save, clock: () => _now);

  Widget app(Widget home) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider.value(value: daily),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );
}

Future<_Harness> _pump(WidgetTester tester, {List<int> solved = const [], String locale = 'fr', Widget? home}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final h = _Harness(locale: locale);
  addTearDown(h.game.dispose);
  await tester.runAsync(() async {
    await h.daily.load();
    for (final d in solved) {
      h.daily.streak.solve(d, d);
    }
  });
  await tester.pumpWidget(h.app(home ?? const DailyScreen()));
  await tester.pump();
  return h;
}

Finder _choice(String title) => find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first;

Future<void> _tapTitle(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await tester.tap(_choice(title));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump();
  // Les jokers crédités programment une sauvegarde du jeu 600 ms plus tard : on la laisse partir.
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('l\'énigme du jour : n° 71 du jeudi 14 janvier, le pitch et 4 titres', (tester) async {
    await _pump(tester);
    expect(find.text('ÉNIGME DU JOUR'), findsOneWidget);
    expect(find.textContaining('n° 71 · jeudi 14 janvier · la même pour tous les joueurs'), findsOneWidget);
    expect(find.byKey(const ValueKey('dailyPitch')), findsOneWidget);
    final q = DailyQcm.forDay(_today);
    for (final t in q.titles('fr')) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('dailyRewardLine')), findsOneWidget);
    expect(find.byKey(const ValueKey('dailyCatchUp')), findsNothing, reason: 'rien à rattraper');
  });

  testWidgets('un piège est barré, le bon titre révèle le film et crédite le joker du jour', (tester) async {
    final h = await _pump(tester);
    final q = DailyQcm.forDay(_today);
    final trap = q.titles('fr')[(q.answer + 1) % 4];
    await _tapTitle(tester, trap);
    expect(find.text('PIÈGE !'), findsOneWidget);
    expect(h.daily.solvedToday, isFalse);

    final kind = dailyJokerOf(_today);
    final before = h.game.countOf(kind);
    await _tapTitle(tester, 'HEAT');
    expect(h.daily.solvedToday, isTrue);
    expect(find.byKey(const ValueKey('dailyAnswer')), findsOneWidget);
    expect(find.byKey(const ValueKey('dailyReveal')), findsOneWidget);
    expect(find.text('+1 joker'), findsOneWidget);
    expect(h.game.countOf(kind), before + 1);
    expect(find.textContaining('✓ Trouvée · la suivante dans 15 h 48'), findsOneWidget);
    expect(find.byKey(const ValueKey('dailyReminder')), findsNothing, reason: 'jamais à la première énigme');
  });

  testWidgets('après la 2e énigme trouvée : le rappel est proposé, 19 h d\'abord ; « Non merci » le range', (tester) async {
    final h = await _pump(tester, solved: [_today - 1]);
    await _tapTitle(tester, 'HEAT');
    expect(find.byKey(const ValueKey('dailyReminder')), findsOneWidget);
    expect(find.text('OUI, VERS 19 H'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('dailyHour8')));
    await tester.tap(find.byKey(const ValueKey('dailyHour8')));
    await tester.pump();
    expect(find.text('OUI, VERS 8 H'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('dailyReminderNo')));
    await tester.tap(find.byKey(const ValueKey('dailyReminderNo')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(find.byKey(const ValueKey('dailyReminder')), findsNothing);
    expect((h.daily.reminderAnswered, h.daily.reminderOn), (true, false));
  });

  testWidgets('rappel accepté à l\'heure choisie', (tester) async {
    final h = await _pump(tester, solved: [_today - 1]);
    await _tapTitle(tester, 'HEAT');
    await tester.ensureVisible(find.byKey(const ValueKey('dailyHour21')));
    await tester.tap(find.byKey(const ValueKey('dailyHour21')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('dailyReminderYes')));
    await tester.tap(find.byKey(const ValueKey('dailyReminderYes')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect((h.daily.reminderOn, h.daily.reminderHour), (true, 21));
  });

  testWidgets('hier manqué : « RATTRAPER HIER » joue l\'énigme d\'hier, et la série continue', (tester) async {
    final h = await _pump(tester, solved: [_today - 3, _today - 2]);
    expect(find.byKey(const ValueKey('dailyCatchUp')), findsOneWidget);
    expect(find.byKey(const ValueKey('dailyStreak')), findsOneWidget, reason: 'la série de 2 jours attend son rattrapage');
    await tester.tap(find.byKey(const ValueKey('dailyCatchUpButton')));
    await tester.pump();
    expect(find.textContaining('n° 70 · mercredi 13 janvier'), findsOneWidget);
    final y = DailyQcm.forDay(_today - 1);
    await _tapTitle(tester, y.titles('fr')[y.answer]);
    expect(h.daily.streak.isSolved(_today - 1), isTrue);
    expect(h.daily.currentStreak, 3);
    // puis l'énigme d'aujourd'hui
    await tester.ensureVisible(find.byKey(const ValueKey('dailyToToday')));
    await tester.tap(find.byKey(const ValueKey('dailyToToday')));
    await tester.pump();
    await _tapTitle(tester, 'HEAT');
    expect(h.daily.currentStreak, 4);
  });

  testWidgets('7e jour d\'affilée : 3 jokers et 1 joker rouge de plus', (tester) async {
    final h = await _pump(tester, solved: [for (var d = _today - 6; d < _today; d++) d]);
    final red = h.game.redJokerCount;
    await _tapTitle(tester, 'HEAT');
    expect(find.text('+4 jokers +1 rouge'), findsOneWidget);
    expect(h.game.redJokerCount, red + 1);
    expect(find.text('bonus de la semaine gagné !'), findsOneWidget);
  });

  testWidgets('« Continuer l\'aventure » ferme l\'écran avec true ; sans rien à continuer, pas de bouton', (tester) async {
    bool? result;
    final home = Builder(
      builder: (context) => Scaffold(
        body: Column(children: [
          TextButton(
              key: const ValueKey('openWith'),
              onPressed: () async => result = await DailyScreen.open(context, canContinue: true),
              child: const Text('avec')),
          TextButton(
              key: const ValueKey('openWithout'),
              onPressed: () async => result = await DailyScreen.open(context),
              child: const Text('sans')),
        ]),
      ),
    );
    await _pump(tester, home: home);
    await tester.tap(find.byKey(const ValueKey('openWithout')));
    await tester.pumpAndSettle();
    await _tapTitle(tester, 'HEAT');
    expect(find.byKey(const ValueKey('dailyContinue')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dailyBack')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('openWith')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dailyAnswer')), findsOneWidget, reason: 'déjà trouvée : la révélation');
    await tester.ensureVisible(find.byKey(const ValueKey('dailyContinue')));
    expect(find.text("CONTINUER L'AVENTURE"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dailyContinue')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(find.byType(DailyScreen), findsNothing);
  });

  testWidgets('en anglais', (tester) async {
    await _pump(tester, locale: 'en');
    expect(find.text('DAILY RIDDLE'), findsOneWidget);
    expect(find.textContaining('No. 71 · Thursday, January 14 · the same for every player'), findsOneWidget);
    expect(find.text('WHICH MOVIE IS IT?'), findsOneWidget);
  });

  testWidgets('le bandeau : à jouer avec sa pastille, puis trouvée avec le compte à rebours', (tester) async {
    final h = await _pump(tester, home: const Scaffold(body: Padding(padding: EdgeInsets.all(12), child: DailyBanner())));
    expect(find.text("n° 71 · à jouer aujourd'hui"), findsOneWidget);
    expect(find.text('!'), findsOneWidget);
    await tester.runAsync(() => h.daily.solve(_today));
    await tester.pump();
    expect(find.text('✓ Trouvée · la suivante dans 15 h 48'), findsOneWidget);
    expect(find.text('!'), findsNothing);
    expect(find.byKey(const ValueKey('dailyBannerStreak')), findsOneWidget);
  });

  test('le jour de la maquette est bien Heat', () {
    expect(DailyCalendar.dayNumber(_now), _today);
    expect(kDailyJokerCycle, contains(JokerKind.hint));
  });
}

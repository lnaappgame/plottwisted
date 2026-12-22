// Horloge du téléphone reculée de plus d'un jour avant le dernier jour trouvé : l'énigme du jour est refusée (sinon des
// jokers à volonté). Un jour de retard reste permis : rattrapage de la veille, voyage d'un fuseau à l'autre.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/logic/daily_config.dart';
import 'package:cine_devinette/continent/logic/daily_qcm.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';

DateTime _day(int d) => DateTime(2026, 11, 5 + d, 12); // jour 0 = 5 novembre 2026

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('DailyRiddleState.solve', () {
    late DateTime now;
    late DailyRiddleState s;
    setUp(() async {
      now = _day(70);
      s = DailyRiddleState(saveService: SaveService(), clock: () => now);
      await s.load();
    });

    test('horloge normale : l\'énigme d\'aujourd\'hui se joue', () async {
      expect(s.clockBehind, isFalse);
      expect(await s.solve(70), isNotNull);
    });

    test('horloge reculée de plus d\'un jour après une énigme trouvée : refusée, rien n\'est écrit', () async {
      expect(await s.solve(70), isNotNull);
      for (final back in [2, 3, 10]) {
        now = _day(70 - back);
        expect(s.clockBehind, isTrue, reason: '-$back j');
        final total = s.streak.totalSolved;
        expect(await s.solve(70 - back), isNull, reason: '-$back j');
        expect(await s.solve(70 - back - 1), isNull);
        expect(s.streak.totalSolved, total);
      }
    });

    test('un jour de retard (voyage vers l\'ouest) : permis', () async {
      expect(await s.solve(70), isNotNull);
      now = _day(69);
      expect(s.clockBehind, isFalse);
      expect(await s.solve(69), isNotNull, reason: 'l\'énigme de ce jour-là pour ce téléphone');
    });

    test('le rattrapage de la veille n\'est pas cassé', () async {
      s.streak.solve(68, 68);
      expect(await s.solve(70), isNotNull);
      expect(await s.solve(69), isNotNull, reason: 'hier, trouvé après aujourd\'hui');
      expect(s.currentStreak, 3);
    });

    test('l\'horloge revient à l\'heure : le jeu reprend', () async {
      expect(await s.solve(70), isNotNull);
      now = _day(60);
      expect(await s.solve(60), isNull);
      now = _day(71);
      expect(s.clockBehind, isFalse);
      expect(await s.solve(71), isNotNull);
    });

    test('rien de trouvé encore : jamais bloqué', () async {
      now = _day(3);
      expect(s.clockBehind, isFalse);
    });
  });

  testWidgets('l\'écran : la bonne réponse avec une horloge reculée ne rapporte rien et le dit', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final save = SaveService();
    final settings = AppSettings(saveService: save)..locale = 'fr';
    final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
    addTearDown(game.dispose);
    var now = _day(70);
    final daily = DailyRiddleState(saveService: save, clock: () => now);
    await tester.runAsync(() async {
      await daily.load();
      daily.streak.solve(70, 70);
    });
    now = _day(66);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: game),
        ChangeNotifierProvider.value(value: daily),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('fr'),
        home: const DailyScreen(),
      ),
    ));
    await tester.pump();
    final q = DailyQcm.forDay(66);
    final title = q.titles('fr')[q.answer];
    final jokers = game.countOf(dailyJokerOf(66));
    await tester.ensureVisible(find.text(title));
    await tester.tap(find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(daily.streak.isSolved(66), isFalse);
    expect(game.countOf(dailyJokerOf(66)), jokers);
    expect(find.text("🕛  L'horloge de ton téléphone est en retard : remets-la à l'heure pour jouer l'énigme du jour."),
        findsOneWidget);
    expect(find.byKey(const ValueKey('dailyAnswer')), findsNothing);
  });
}

// Énigme du jour : les jokers sont crédités et sauvegardés même si l'écran se ferme pendant l'enregistrement, jamais
// deux fois (une énigme trouvée ne reste jamais sans sa récompense).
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

const _today = 70;

class _CountingSave extends SaveService {
  int gameSaves = 0;
  @override
  Future<void> save(Map<String, dynamic> data) {
    gameSaves++;
    return super.save(data);
  }
}

class _Harness {
  final String locale;
  _Harness({this.locale = 'fr', DateTime? start}) : now = start ?? DateTime(2027, 1, 13, 23, 58);
  DateTime now;
  final save = _CountingSave();
  late final settings = AppSettings(saveService: save)..locale = locale;
  late final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  late final daily = DailyRiddleState(saveService: save, clock: () => now);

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

Future<_Harness> _pump(WidgetTester tester, {List<int> solved = const [], String locale = 'fr', DateTime? start}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final h = _Harness(locale: locale, start: start);
  addTearDown(h.game.dispose);
  await tester.runAsync(() async {
    await h.daily.load();
    for (final d in solved) {
      h.daily.streak.solve(d, d);
    }
  });
  await tester.pumpWidget(h.app(const DailyScreen()));
  await tester.pump();
  return h;
}

Finder _choice(String title) => find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first;

String _answerOf(int day, {String loc = 'fr'}) {
  final q = DailyQcm.forDay(day);
  return q.titles(loc)[q.answer];
}


void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  group('récompense', () {
    testWidgets('l\'écran se ferme pendant l\'enregistrement : les jokers sont quand même crédités et sauvegardés', (tester) async {
      final h = await _pump(tester, start: DateTime(2027, 1, 14, 8, 0));
      final kind = dailyJokerOf(_today);
      final before = h.game.countOf(kind);
      await tester.ensureVisible(find.text(_answerOf(_today)));
      await tester.tap(_choice(_answerOf(_today)));
      // l'écran disparaît avant la fin de l'écriture de la série
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      expect(h.daily.streak.isSolved(_today), isTrue);
      expect(h.game.countOf(kind), before + 1, reason: 'énigme trouvée = récompense créditée');
      expect(h.save.gameSaves, greaterThan(0), reason: 'sauvegarde forcée, sans attendre 600 ms');
    });

    testWidgets('jamais deux fois : deux touchers rapprochés ne créditent qu\'un joker', (tester) async {
      final h = await _pump(tester, start: DateTime(2027, 1, 14, 8, 0));
      final kind = dailyJokerOf(_today);
      final before = h.game.countOf(kind);
      await tester.ensureVisible(find.text(_answerOf(_today)));
      await tester.tap(_choice(_answerOf(_today)));
      await tester.tap(_choice(_answerOf(_today)), warnIfMissed: false);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      expect(h.game.countOf(kind), before + 1);
      // un 2e passage direct par l'état ne rend plus rien non plus
      expect(await tester.runAsync(() => h.daily.solve(_today)), isNull);
    });
  });
}

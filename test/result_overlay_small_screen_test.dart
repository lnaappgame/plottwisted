import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/data/puzzles_data.dart';
import 'package:cine_devinette/models/puzzle.dart';
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/screens/single_riddle.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/widgets/result_overlay.dart';

/// Révélation avec l'avancée de la zone sur petit écran (360 × 640) : le bouton
/// principal doit rester visible et touchable, sans débordement.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  int weight(Puzzle p, String loc) =>
      p.pitchTemplateFor(loc).length +
      p.extraHintFor(loc).length +
      p.revealNoteFor(loc).length +
      p.titleFor(loc).length +
      p.extraAnswerFor(loc).length;

  Future<void> pumpOverlay(WidgetTester tester, Size size, String locale, {int taps = 0, void Function()? onNext}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final saveService = SaveService();
    final settings = AppSettings(saveService: saveService);
    final game = GameState(adService: AdService(), saveService: saveService, settings: settings);
    // Le puzzle aux textes les plus longs (dans la langue testée).
    var bestW = 0, bestL = 1, bestN = 0;
    for (final w in kWorlds) {
      for (var i = 0; i < w.puzzles.length; i++) {
        final s = weight(w.puzzles[i], locale);
        if (s > bestW) {
          bestW = s;
          bestN = w.number;
          bestL = i + 1;
        }
      }
    }
    game.enterWorld(bestN);
    game.currentLevelNumber = bestL;
    game.loadPuzzle();
    game.locale = locale;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(locale),
          home: Scaffold(
            body: ResultOverlay(
              onNext: onNext ?? () {},
              gain: const ZoneGain(zoneName: 'Blockbusters · 1', found: 2, total: 5),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void expectNextButtonReachable(WidgetTester tester, Size size) {
    final btn = find.byType(ElevatedButton);
    expect(btn, findsOneWidget);
    final r = tester.getRect(btn);
    expect(r.bottom, lessThanOrEqualTo(size.height), reason: 'bouton principal sous le bord de l\'écran');
    expect(r.top, greaterThanOrEqualTo(0));
  }

  for (final c in [('fr', const Size(360, 640)), ('en', const Size(360, 640)), ('fr', const Size(411, 891))]) {
    testWidgets('gain de zone, ${c.$1}, ${c.$2.width.toInt()} × ${c.$2.height.toInt()} : bouton visible et touchable', (tester) async {
      var taps = 0;
      await pumpOverlay(tester, c.$2, c.$1, onNext: () => taps++);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('zoneGain')), findsOneWidget);
      expectNextButtonReachable(tester, c.$2);
      await tester.tap(find.byType(ElevatedButton));
      expect(taps, 1);
      await tester.pump(const Duration(seconds: 1));
    });
  }
}

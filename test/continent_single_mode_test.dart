import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/data/puzzles_data.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/models/joker.dart';
import 'package:cine_devinette/screens/game_screen.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:cine_devinette/widgets/result_overlay.dart';
import 'package:cine_devinette/widgets/world_intro_overlay.dart';

GameState _newGame() {
  final saveService = SaveService();
  final settings = AppSettings(saveService: saveService)
    ..sfxOn = false
    ..vibrationsOn = false;
  return GameState(adService: NoAdService(), saveService: saveService, settings: settings);
}

void _typeAnswer(GameState game) {
  for (final s in game.slots.where((s) => !s.isSpace && !s.isAuto)) {
    final i = game.slots.indexOf(s);
    if (game.guess[i] != null) continue;
    game.onLetterTap(game.pool.firstWhere((t) => t.letter == s.char && !t.used && !t.eliminated));
  }
}

Future<void> _pump(WidgetTester tester, GameState game, SingleRiddleSetup setup) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: game.settings),
        ChangeNotifierProvider.value(value: game),
        ChangeNotifierProvider(create: (_) => StreakState(saveService: game.saveService)),
        Provider(create: (_) => SoundService()),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('fr'),
        home: GameScreen(onBackToMenu: () {}, single: setup),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('startSingle charge l\'énigme demandée sans passer par le parcours de mondes', () {
    final game = _newGame();
    game.startSingle(9, 3, title: 'Énigme 3/5', titleUs: 'Riddle 3/5');
    expect(game.singleMode, isTrue);
    expect(game.worldIndex, 9);
    expect(game.currentLevelNumber, 3);
    expect(game.remainingLevels, [3]);
    expect(game.currentPuzzle, same(kWorlds.firstWhere((w) => w.number == 9).puzzles[2]));
    expect(game.levelTitleFor('fr'), 'Énigme 3/5');
    expect(game.levelTitleFor('en'), 'Riddle 3/5');
    expect(game.canPostponeLevel, isFalse);
    // Étude § 4.2 : jouer sur la carte n'ajoute plus le monde à l'historique v1.
    expect(game.v1WorldsPlayed, isNot(contains(9)));
  });

  test('une énigme quittée en cours retrouve ses jokers joués', () {
    final game = _newGame()..grantJokers(reveal: 2);
    game.startSingle(1, 2);
    final slot = game.useRevealJoker()!;
    game.startSingle(1, 4); // autre énigme
    game.startSingle(1, 2); // retour
    expect(game.lockedSlots, contains(slot));
    expect(game.revealCount, 1);
  });

  test('NoAdService : pub récompensée accordée tout de suite, pub forcée sans effet', () async {
    final ads = NoAdService();
    expect(await ads.showRewardedAdForJoker(), isTrue);
    await ads.showForcedAd();
    expect(ads.rewardedShown, 1);
    expect(ads.forcedRequested, 1);
  });

  testWidgets('énigme seule : bonne réponse → intermède → révélation → suite rendue à la carte', (tester) async {
    final game = _newGame();
    game.startSingle(1, 1, title: 'Énigme 1/5');
    final solved = <SingleRiddleResult>[];
    var interludeShown = false;
    var next = 0;
    await _pump(
      tester,
      game,
      SingleRiddleSetup(
        onSolved: solved.add,
        interlude: (done) {
          interludeShown = true;
          return Center(child: ElevatedButton(key: const ValueKey('done'), onPressed: done, child: const Text('OK')));
        },
        nextLabel: () => 'RETOUR À LA CARTE',
        onNext: () => next++,
        onSkip: () {},
      ),
    );
    expect(find.byType(WorldIntroOverlay), findsNothing); // pas d'écran de monde
    expect(find.textContaining('Énigme 1/5', findRichText: true), findsOneWidget);

    _typeAnswer(game);
    await tester.pump();
    await tester.tap(find.text('VALIDER'));
    await tester.pump();
    expect(solved, hasLength(1));
    expect(solved.single.solved, isTrue);
    expect(solved.single.attempts, 1);

    await tester.pump(const Duration(seconds: 1));
    expect(interludeShown, isTrue);
    expect(find.byType(ResultOverlay), findsNothing);
    await tester.tap(find.byKey(const ValueKey('done')));
    await tester.pump();
    expect(find.byType(ResultOverlay), findsOneWidget);
    expect(find.text('RETOUR À LA CARTE'), findsOneWidget);

    await tester.ensureVisible(find.text('RETOUR À LA CARTE'));
    await tester.pump();
    await tester.tap(find.text('RETOUR À LA CARTE'));
    await tester.pump();
    expect(next, 1);
    expect(game.hasPendingSolve, isFalse);
    await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
  });

  testWidgets('relecture d\'une énigme déjà trouvée : la révélation s\'ouvre directement', (tester) async {
    final game = _newGame();
    game.startSingle(1, 2, alreadySolved: true);
    await _pump(
      tester,
      game,
      SingleRiddleSetup(onSolved: (_) {}, nextLabel: () => 'ÉNIGME SUIVANTE', onNext: () {}, onSkip: () {}),
    );
    expect(find.byType(ResultOverlay), findsOneWidget);
    expect(find.text('ÉNIGME SUIVANTE'), findsOneWidget);
    expect(game.jokersUsed, isEmpty);
    expect(JokerKind.values, isNotEmpty);
    await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
  });
}

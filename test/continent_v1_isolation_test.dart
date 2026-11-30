// Étude de migration § 4.2 : jouer une énigme sur la carte du Continent ne
// réécrit jamais la navigation v1 sauvegardée (monde, niveau, file, révélation
// en attente, grille en cours, mondes joués). Une v1 de secours, une
// restauration Google, la reprise sur la carte et le classement relisent donc
// toujours la vraie progression v1.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/progress_leaderboard.dart';
import 'package:cine_devinette/services/save_service.dart';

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

const _navKeys = [
  'worldIndex',
  'currentLevelNumber',
  'remainingLevels',
  'solvedPending',
  'worldsPlayedHistory',
  'gameStarted',
  'level',
];

Map<String, Object?> _nav(Map<String, dynamic> json) => {for (final k in _navKeys) k: json[k]};

/// Joueur v1 en cours de monde 12 : mondes 1 et 3 finis, niveaux 1 à 3 du
/// monde 12 trouvés, une lettre révélée par un joker sur le niveau 4.
Future<GameState> _v1Player() async {
  final game = _newGame()..grantJokers(reveal: 3);
  game.worldsPlayedHistory = {1, 3, 12};
  game.worldIndex = 12;
  game.gameStarted = true;
  game.remainingLevels = [4, 5, 6, 7, 8, 9, 10];
  game.currentLevelNumber = 4;
  game.loadPuzzle();
  game.useRevealJoker();
  await game.flushSave();
  return game;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('une énigme de la carte, trouvée, ne change pas la navigation v1 sauvegardée', () async {
    final game = await _v1Player();
    final before = _nav(game.toJson());
    final scoreBefore = progressScoreOf(game);
    expect(scoreBefore, 20 + 3); // mondes 1 et 3 entiers, 3 niveaux du monde 12

    game.startSingle(5, 2);
    _typeAnswer(game);
    expect(game.validate(), 'solved');
    expect(game.hasPendingSolve, isTrue); // révélation de l'énigme de la carte en attente

    expect(_nav(game.toJson()), before);
    expect(progressScoreOf(game), scoreBefore);

    // Énigme suivante de la même zone : la copie v1 reste celle du départ.
    game.finishSingle();
    game.startSingle(5, 3);
    expect(_nav(game.toJson()), before);
  });

  test('app fermée en pleine énigme de la carte : la v1 relue est intacte', () async {
    final game = await _v1Player();
    final before = _nav(game.toJson());
    game.startSingle(20, 7);
    _typeAnswer(game);
    await game.flushSave();

    final reopened = _newGame();
    await reopened.restore();
    expect(_nav(reopened.toJson()), before);
    expect(reopened.singleMode, isFalse);
    expect(reopened.worldIndex, 12);
    expect(reopened.remainingLevels, [4, 5, 6, 7, 8, 9, 10]);
    expect(reopened.worldsPlayedHistory, {1, 3, 12});
  });

  test('retour à la carte : la navigation v1 et sa grille reprennent leur place', () async {
    final game = await _v1Player();
    final lockedBefore = Set.of(game.lockedSlots);
    expect(lockedBefore, isNotEmpty);

    game.startSingle(2, 6);
    game.leaveSingle();
    expect(game.singleMode, isFalse);
    expect(game.worldIndex, 12);
    expect(game.currentLevelNumber, 4);
    expect(game.remainingLevels, [4, 5, 6, 7, 8, 9, 10]);
    expect(game.worldsPlayedHistory, {1, 3, 12});

    // La v1 recharge son niveau 12-4 avec la lettre révélée par le joker.
    game.loadPuzzle();
    expect(game.lockedSlots, lockedBefore);
  });

  test('révélation v1 en attente gardée pendant une énigme de la carte', () async {
    final game = await _v1Player();
    _typeAnswer(game);
    expect(game.validate(), 'solved'); // 12-4 trouvé, révélation pas encore quittée
    await game.flushSave();
    final before = _nav(game.toJson());
    expect(before['solvedPending'], '12-4');
    final scoreBefore = progressScoreOf(game);

    game.startSingle(1, 1);
    expect(_nav(game.toJson()), before);
    expect(progressScoreOf(game), scoreBefore);
    game.leaveSingle();
    expect(game.hasPendingSolve, isTrue);
  });

  test('remise à zéro pendant le mode carte : plus de copie v1 figée', () async {
    final game = await _v1Player();
    game.startSingle(4, 1);
    await game.resetProgress();
    final json = game.toJson();
    expect(json['worldIndex'], 0);
    expect(json['worldsPlayedHistory'], isEmpty);
    expect(game.singleMode, isFalse);
  });
}

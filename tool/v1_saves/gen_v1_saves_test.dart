// Générateur des sauvegardes v1 RÉELLES (sortie 2.0.0, B2a ; étude de
// migration § 4.6, point 2). À lancer dans un checkout de la v1 (1.0.16,
// commit 99d91d8), jamais dans pt2-fusion :
//
//   git worktree add --detach ../v1-sauvegardes 99d91d8
//   cd ../v1-sauvegardes && flutter pub get
//   cp <pt2-fusion>/tool/v1_saves/gen_v1_saves_test.dart test/
//   V1_SAVES_OUT=<pt2-fusion>/test/fixtures/v1_saves flutter test test/gen_v1_saves_test.dart
//
// Chaque scénario joue la v1 par ses vraies fonctions (GameState, réglages,
// série, défi, énigme de la semaine), puis écrit tout le stockage local
// (SharedPreferences) dans un fichier JSON, avec ce que la 2.0.0 doit y
// retrouver. Lu par test/v1_saves_test.dart dans pt2-fusion.
import 'dart:convert';
import 'dart:io';

import 'package:cine_devinette/data/puzzles_data.dart';
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/progress_leaderboard.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _out = Platform.environment['V1_SAVES_OUT'] ?? '';

class _Launch {
  final SaveService save = SaveService();
  late final AppSettings settings;
  late final GameState game;
  late final StreakState streak;
  late final EnigmeState enigme;
  late final DefiState defi;
}

/// Un lancement de la v1, dans l'ordre de son main() (sans les services en ligne).
Future<_Launch> _launch({String? firstLanguage}) async {
  final l = _Launch();
  l.settings = AppSettings(saveService: l.save);
  final fresh = await l.save.loadSettings() == null;
  await l.settings.restore();
  if (fresh && firstLanguage != null) l.settings.beginOnboarding(deviceLanguage: firstLanguage);
  l.settings
    ..sfxOn = false
    ..vibrationsOn = false;
  await l.save.saveSettings(l.settings.toJson());
  l.game = GameState(adService: AdService(), saveService: l.save, settings: l.settings);
  await l.game.restore();
  if (l.settings.onboardingActive) {
    if (!l.game.gameStarted) l.game.enterWorld(0);
    if (!l.game.puzzleLoaded) l.game.loadPuzzle();
  }
  l.enigme = EnigmeState(saveService: l.save, settings: l.settings);
  await l.enigme.restore();
  l.defi = DefiState(saveService: l.save);
  await l.defi.restore();
  l.streak = StreakState(saveService: l.save);
  await l.streak.restore();
  return l;
}

void _typeAnswer(GameState game) {
  for (final s in game.slots.where((s) => !s.isSpace && !s.isAuto)) {
    game.onLetterTap(game.pool.firstWhere((t) => t.letter == s.char && !t.used && !t.eliminated));
  }
}

/// Résout le niveau en cours et passe au suivant ; renvoie le résultat de advanceAfterSolve.
String _solve(GameState game) {
  if (!game.puzzleLoaded) game.loadPuzzle();
  _typeAnswer(game);
  final v = game.validate();
  if (v != 'solved') throw StateError('niveau ${game.worldIndex}-${game.currentLevelNumber} : $v');
  final r = game.advanceAfterSolve();
  if (r == 'next-level' || r == 'tutorial-final-transition') game.loadPuzzle();
  return r;
}

/// Finit le monde en cours ; au choix suivant, prend la 1re option.
String _finishWorld(GameState game) {
  var r = '';
  while (true) {
    r = _solve(game);
    if (r.startsWith('world-choice') || r.startsWith('all-content-complete') || r == 'tutorial-complete') return r;
  }
}

Future<void> _write(String name, _Launch l, {Map<String, dynamic> extra = const {}}) async {
  await l.game.flushSave();
  await l.enigme.flushSave();
  await l.defi.flushSave();
  await l.save.saveSettings(l.settings.toJson());
  final prefs = await SharedPreferences.getInstance();
  final all = {for (final k in prefs.getKeys()) k: prefs.get(k)};
  final g = l.game;
  final doc = {
    '_doc': 'Sauvegarde v1 réelle produite par tool/v1_saves/gen_v1_saves_test.dart sur la v1 99d91d8 (1.0.16). '
        'prefs = tout le stockage local ; attendu = ce que la 2.0.0 doit y retrouver.',
    'scenario': name,
    'prefs': all,
    'attendu': {
      'score': progressScoreOf(g),
      'worldIndex': g.worldIndex,
      'currentLevel': g.currentLevelNumber,
      'remainingLevels': g.remainingLevels,
      'worldsPlayed': g.worldsPlayedHistory.toList(),
      'pendingSolve': g.hasPendingSolve,
      'isAdFree': g.adService.isAdFree,
      'onboardingActive': l.settings.onboardingActive,
      'locale': l.settings.locale,
      'jokers': {
        'reveal': g.revealCount,
        'eliminate': g.eliminateCount,
        'actor': g.actorCount,
        'character': g.characterCount,
        'hint': g.hintCount,
        'red': g.redJokerCount,
        'skip': g.skipJokerCount,
      },
      ...extra,
    },
  };
  File('$_out/$name.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert(doc));
}

void main() {
  setUpAll(() {
    if (_out.isEmpty) fail('V1_SAVES_OUT manquant');
    Directory(_out).createSync(recursive: true);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('tutoriel en cours (nouveau joueur, 1 énigme sur 4)', () async {
    final l = await _launch(firstLanguage: 'fr');
    expect(l.settings.onboardingActive, isTrue);
    _solve(l.game);
    await _write('tutoriel_en_cours', l);
  });

  test('tutoriel fini, monde 1 pas commencé', () async {
    final l = await _launch(firstLanguage: 'fr');
    expect(_finishWorld(l.game), 'tutorial-complete');
    l.game.enterWorld(1);
    l.game.loadPuzzle();
    await _write('tutoriel_fini', l);
  });

  test('milieu du monde 1, jokers joués sur la grille en cours', () async {
    final l = await _launch(firstLanguage: 'fr');
    _finishWorld(l.game);
    l.game.enterWorld(1);
    l.game.loadPuzzle();
    for (var i = 0; i < 4; i++) {
      _solve(l.game);
    }
    l.game
      ..revealCount = 2
      ..eliminateCount = 1;
    l.game.useRevealJoker();
    l.game.useEliminateJoker();
    await _write('milieu_monde_jokers', l);
  });

  test('énigme trouvée, SUIVANT pas encore touché', () async {
    final l = await _launch(firstLanguage: 'fr');
    _finishWorld(l.game);
    l.game.enterWorld(1);
    l.game.loadPuzzle();
    for (var i = 0; i < 6; i++) {
      _solve(l.game);
    }
    _typeAnswer(l.game);
    expect(l.game.validate(), 'solved');
    expect(l.game.hasPendingSolve, isTrue);
    await _write('resolu_en_attente', l);
  });

  test('niveau laissé de côté (passé, à reprendre)', () async {
    final l = await _launch(firstLanguage: 'fr');
    _finishWorld(l.game);
    l.game.enterWorld(1);
    l.game.loadPuzzle();
    _solve(l.game);
    _solve(l.game);
    l.game.skipCurrentLevel();
    l.game.loadPuzzle();
    _solve(l.game);
    await _write('niveau_passe', l);
  });

  test('3 mondes finis, le 4e commencé, série et défi', () async {
    final l = await _launch(firstLanguage: 'fr');
    _finishWorld(l.game);
    l.game.enterWorld(1);
    l.game.loadPuzzle();
    for (var w = 0; w < 3; w++) {
      final r = _finishWorld(l.game);
      expect(r, startsWith('world-choice'));
      l.game.chooseNextWorld(l.game.worldChoiceOptions.first);
      l.game.loadPuzzle();
    }
    for (var i = 0; i < 3; i++) {
      _solve(l.game);
    }
    l.streak.recordAction();
    l.defi.ensureFresh(DateTime.now().subtract(const Duration(days: 3)));
    // La sauvegarde Google se fait depuis les Réglages, hors de la partie :
    // la partie est déjà écrite sur le disque.
    await l.game.flushSave();
    final backup = await l.save.readAllForBackup();
    await _write('trois_mondes', l, extra: {'backup': backup});
  });

  test('sans pub acheté, beaucoup de jokers, joueur anglais', () async {
    final l = await _launch(firstLanguage: 'en');
    expect(l.settings.locale, 'en');
    _finishWorld(l.game);
    l.game.enterWorld(1);
    l.game.loadPuzzle();
    final r = _finishWorld(l.game);
    expect(r, startsWith('world-choice'));
    l.game.chooseNextWorld(l.game.worldChoiceOptions.last);
    l.game.loadPuzzle();
    _solve(l.game);
    l.game.adService.isAdFree = true;
    l.game.grantJokers(reveal: 7, eliminate: 5, actor: 4, character: 3, hint: 9, redJoker: 2, skip: 3);
    await _write('sans_pub_anglais', l);
  });

  test('tout le contenu fini', () async {
    final l = await _launch(firstLanguage: 'fr');
    _finishWorld(l.game);
    l.game.enterWorld(1);
    l.game.loadPuzzle();
    var guard = 0;
    while (true) {
      final r = _finishWorld(l.game);
      if (r.startsWith('all-content-complete')) break;
      expect(r, startsWith('world-choice'));
      l.game.chooseNextWorld(l.game.worldChoiceOptions.first);
      l.game.loadPuzzle();
      if (++guard > kWorlds.length + 2) fail('boucle des mondes');
    }
    expect(l.game.allWorldsCompleted, isTrue);
    await _write('tout_fini', l);
  });
}

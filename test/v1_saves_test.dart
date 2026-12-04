// Sauvegardes v1 RÉELLES (sortie 2.0.0, B2a ; étude de migration § 4.6,
// point 2) : test/fixtures/v1_saves/*.json, produites par le vrai code de la
// 1.0.16 (tool/v1_saves/gen_v1_saves_test.dart). Chacune passe par le
// lancement de la 2.0.0, dans l'ordre de main() (sans les services en ligne),
// puis par un 2e lancement.
import 'dart:convert';
import 'dart:io';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/fun_quiz.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/logic/v1_migration.dart';
import 'package:cine_devinette/continent/v1_reprise.dart';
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

final ContinentData _data = ContinentData(
  map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
      english: File('assets/continent/noms_en.json').readAsStringSync()),
  islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
  pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
  fun: FunQuiz.parse([
    for (final f in (jsonDecode(File(FunQuiz.indexPath).readAsStringSync()) as Map)['fichiers'] as List)
      File('assets/fun/$f').readAsStringSync()
  ]),
);

class _Launch {
  final SaveService save = SaveService();
  late final AppSettings settings;
  late final GameState game;
  late final MapProgress map;
  V1MigrationReport? report;
}

/// Un lancement de la 2.0.0 : l'ordre de main() jusqu'à runApp, sans Firebase,
/// pubs, achats ni notifications.
Future<_Launch> _launch() async {
  final l = _Launch();
  final adService = AdService();
  l.settings = AppSettings(saveService: l.save);
  final fresh = await l.save.loadSettings() == null;
  await l.settings.restore();
  if (fresh) l.settings.beginOnboarding(deviceLanguage: 'fr');
  await l.save.saveSettings(l.settings.toJson());
  l.game = GameState(adService: adService, saveService: l.save, settings: l.settings);
  await l.game.restore();
  adService.adsHeld = l.settings.onboardingActive;
  if (l.settings.onboardingActive && l.game.gameStarted && !l.game.inTutorial) {
    l.settings.endOnboarding();
    adService.adsHeld = false;
  }
  if (l.settings.onboardingActive) {
    if (!l.game.gameStarted) l.game.enterWorld(0);
    l.game.startOnboardingMeasure();
    if (!l.game.puzzleLoaded) l.game.loadPuzzle();
  }
  await EnigmeState(saveService: l.save, settings: l.settings).restore();
  await DefiState(saveService: l.save).restore();
  await StreakState(saveService: l.save).restore();
  l.map = MapProgress();
  await l.map.restore();
  if (!l.map.v1Migrated) {
    l.report = await guardV1Reprise(() => runV1Reprise(game: l.game, progress: l.map, data: _data));
  }
  return l;
}

Future<void> _close(_Launch l) async {
  await l.game.flushSave();
  await l.map.flushSave();
}

Map<String, int> _jokers(GameState g) => {
      'reveal': g.revealCount,
      'eliminate': g.eliminateCount,
      'actor': g.actorCount,
      'character': g.characterCount,
      'hint': g.hintCount,
      'red': g.redJokerCount,
      'skip': g.skipJokerCount,
    };

Map<String, Object> _prefsOf(Map<String, dynamic> raw) => {
      for (final e in raw.entries)
        e.key: switch (e.value) {
          final List<dynamic> list => list.cast<String>(),
          final Object v => v,
          null => throw StateError('valeur nulle : ${e.key}'),
        }
    };

void main() {
  final dir = Directory('test/fixtures/v1_saves');
  final files = dir.existsSync() ? (dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path))) : <File>[];

  test('les sauvegardes v1 réelles sont là (8 scénarios)', () {
    expect(files.length, greaterThanOrEqualTo(8));
  });

  for (final file in files) {
    final doc = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final name = doc['scenario'] as String;
    final want = doc['attendu'] as Map<String, dynamic>;
    final prefs = _prefsOf(doc['prefs'] as Map<String, dynamic>);

    test('$name : la 2.0.0 démarre, reprend la carte, garde la v1 intacte', () async {
      SharedPreferences.setMockInitialValues(prefs);
      takeV1RepriseError();
      final l = await _launch();
      expect(takeV1RepriseError(), isNull, reason: 'erreur pendant la reprise');
      expect(l.map.v1Migrated, isTrue);

      // La navigation v1 et le score de classement ne bougent pas.
      final g = l.game;
      expect(g.v1WorldIndex, want['worldIndex']);
      expect(g.v1CurrentLevel, want['currentLevel']);
      expect(g.v1RemainingLevels, want['remainingLevels']);
      expect(g.v1WorldsPlayed.toList()..sort(), (want['worldsPlayed'] as List).cast<int>().toList()..sort());
      expect(g.v1HasPendingSolve, want['pendingSolve']);
      expect(progressScoreOf(g), want['score']);
      expect(g.adService.isAdFree, want['isAdFree']);
      expect(l.settings.locale, want['locale']);

      // Énigmes reprises : chaque énigme v1 trouvée présente sur la carte y est trouvée.
      final solved = l.report?.solved ?? 0;
      expect(solved, want['score'], reason: 'énigmes v1 reprises');
      final rules = ContinentRules(map: _data.map, riddleKeys: _data.riddleKeys, statusOf: l.map.statusOf);
      expect(rules.stars, l.report?.stars ?? 0);
      expect(rules.stars, lessThanOrEqualTo(solved));
      if (solved >= 10) expect(rules.stars, greaterThan(0));

      // Jokers : ceux de la v1, plus le cadeau des anciens joueurs (D4).
      final before = (want['jokers'] as Map).cast<String, int>();
      final gift = solved > 0 ? {'reveal': 1, 'eliminate': 1, 'hint': 1} : const <String, int>{};
      expect(_jokers(g), {for (final e in before.entries) e.key: e.value + (gift[e.key] ?? 0)});

      // Les autres sauvegardes (série, défi, énigme de la semaine) ne sont pas réécrites.
      await _close(l);
      final after = await SharedPreferences.getInstance();
      for (final k in ['cine_devinette_streak_v1', 'cine_devinette_defi_v1', 'cine_devinette_enigme_v1']) {
        if (prefs.containsKey(k)) expect(after.get(k), prefs[k], reason: k);
      }

      // 2e lancement : pas de 2e reprise, ni de 2e cadeau, la carte est la même.
      final mapJson = jsonEncode(l.map.toJson());
      final jokers = _jokers(g);
      final again = await _launch();
      expect(again.report, isNull);
      expect(takeV1RepriseError(), isNull);
      expect(jsonEncode(again.map.toJson()), mapJson);
      expect(_jokers(again.game), jokers);
      expect(progressScoreOf(again.game), want['score']);
    });

    final backup = want['backup'];
    if (backup is Map<String, dynamic>) {
      test('$name : sa sauvegarde Google v1 restaurée sur une 2.0.0 neuve', () async {
        SharedPreferences.setMockInitialValues({});
        takeV1RepriseError();
        final fresh = await _launch();
        expect(fresh.report?.solved ?? 0, 0);
        await _close(fresh);
        // Restauration (Réglages) : la carte de l'appareil est effacée, puis
        // recalculée au lancement suivant à partir de la v1 restaurée.
        await fresh.save.writeAllFromBackup(backup);
        final p = await SharedPreferences.getInstance();
        expect(p.containsKey(MapProgress.storageKey), isFalse);
        final l = await _launch();
        expect(takeV1RepriseError(), isNull);
        expect(l.report?.solved, want['score']);
        expect(progressScoreOf(l.game), want['score']);
      });
    }
  }
}

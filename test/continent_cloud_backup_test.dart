// Sauvegarde Google et Continent (étude de migration § 4.4) : la carte part
// dans la sauvegarde ; une restauration la recharge ; une sauvegarde venue
// d'une v1 (sans carte) efface la carte de l'appareil et relance la reprise.
import 'dart:convert';
import 'dart:io';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/v1_reprise.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ContinentData _loadData() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
    );

GameState _newGame(SaveService save) {
  final settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false;
  return GameState(adService: NoAdService(), saveService: save, settings: settings);
}

/// Sauvegarde Google telle qu'une v1 l'écrit : mondes 1 et 2 finis, monde 3
/// commencé (niveaux 1 et 2 trouvés). Pas de clé `map`.
Map<String, dynamic> _v1Backup() => {
      'save': {
        'worldIndex': 3,
        'currentLevelNumber': 3,
        'remainingLevels': [3, 4, 5, 6, 7, 8, 9, 10],
        'worldsPlayedHistory': [1, 2, 3],
        'gameStarted': true,
        'revealCount': 4,
        'isAdFree': true,
      },
      'settings': {'locale': 'fr'},
    };

void main() {
  late ContinentData data;
  setUpAll(() => data = _loadData());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('la progression sur la carte part dans la sauvegarde Google', () async {
    final progress = MapProgress()..setStatus('1-1', RiddleStatus.found);
    await progress.flushSave();
    final backup = await SaveService().readAllForBackup();
    expect(backup['map'], isA<Map>());
    expect((backup['map'] as Map)['results'], {'1-1': RiddleStatus.found});
  });

  test('sauvegarde v1 restaurée : la carte de l\'appareil est effacée puis recalculée', () async {
    final save = SaveService();
    // Cet appareil avait déjà joué sur la carte, avec une autre partie.
    final old = MapProgress()..setStatus('24-1', RiddleStatus.found);
    old.finishV1Migration(solved: 0);
    await old.flushSave();

    await save.writeAllFromBackup(_v1Backup());
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(MapProgress.storageKey), isNull);

    final game = _newGame(save);
    await game.restore();
    final progress = MapProgress();
    await progress.reloadFromSave();
    expect(progress.v1Migrated, isFalse);
    expect(progress.statusOf('24-1'), RiddleStatus.todo);

    final report = await runV1Reprise(game: game, progress: progress, data: data);
    expect(report!.solved, 22);
    expect(progress.statusOf('2-10'), RiddleStatus.found);
    expect(progress.statusOf('3-2'), RiddleStatus.found);
    expect(progress.statusOf('3-3'), RiddleStatus.todo);
    expect(game.revealCount, 5); // 4 restaurés + 1 du cadeau de bienvenue
    expect(game.eliminateCount, 1);
    expect(game.hintCount, 1);
    expect(game.adService.isAdFree, isTrue);
    // La sauvegarde v1 n'est pas réécrite par la reprise.
    final v1 = jsonDecode(prefs.getString('flutter.cine_devinette_save_v1') ??
        prefs.getString('cine_devinette_save_v1')!) as Map<String, dynamic>;
    expect(v1['worldIndex'], 3);
    expect(v1['remainingLevels'], [3, 4, 5, 6, 7, 8, 9, 10]);
  });

  test('sauvegarde Continent restaurée : sa carte revient telle quelle, sans nouvelle reprise', () async {
    final save = SaveService();
    final other = MapProgress()..setStatus('7-4', RiddleStatus.found);
    other.finishV1Migration(solved: 12);
    final backup = {..._v1Backup(), 'map': other.toJson()};

    await save.writeAllFromBackup(backup);
    final game = _newGame(save);
    await game.restore();
    final progress = MapProgress();
    await progress.reloadFromSave();
    expect(progress.v1Migrated, isTrue);
    expect(progress.v1Solved, 12);
    expect(progress.statusOf('7-4'), RiddleStatus.found);
    expect(await runV1Reprise(game: game, progress: progress, data: data), isNull);
  });
}

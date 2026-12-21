// Copie de secours en ligne (relecture 2.2.0, constat 1) : Firestore refuse toute liste placée directement dans une
// liste, et refusait donc toute la copie, en silence, dès qu'une grille était en cours ou qu'une énigme du jour était
// trouvée. Le document envoyé est rendu sain par lib/services/cloud_backup_codec.dart ; la partie locale ne change pas.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/models/enigme.dart';
import 'package:cine_devinette/models/multiplayer.dart';
import 'package:cine_devinette/models/puzzle.dart';
import 'package:cine_devinette/services/advent_calendar.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/cloud_backup_codec.dart';
import 'package:cine_devinette/services/cloud_sync_service.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/multiplayer_matchmaking_service.dart';
import 'package:cine_devinette/services/multiplayer_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/streak_state.dart';

/// Chemins de toutes les listes placées directement dans une liste (ce que Firestore refuse). Parcours écrit ici, à
/// part de celui du code testé.
List<String> nestedListPaths(Object? node, [String path = '']) {
  final found = <String>[];
  if (node is Map) {
    for (final e in node.entries) {
      found.addAll(nestedListPaths(e.value, path.isEmpty ? '${e.key}' : '$path.${e.key}'));
    }
  } else if (node is List) {
    for (var i = 0; i < node.length; i++) {
      if (node[i] is List) found.add('$path[$i]');
      found.addAll(nestedListPaths(node[i], '$path[$i]'));
    }
  }
  return found;
}

/// Remplit la grille avec une seule lettre fausse (la première case libre), puis les bonnes : la validation échoue
/// à coup sûr, et les autres mots restent acquis.
void _typeWithOneMistake(TitleGrid grid) {
  final answer = {for (final s in grid.slots) s.char};
  var mistaken = false;
  for (var i = 0; i < grid.slots.length; i++) {
    final s = grid.slots[i];
    if (s.isSpace || s.isAuto || grid.guess[i] != null) continue;
    final tile = mistaken
        ? grid.pool.firstWhere((t) => !t.used && !t.eliminated && t.letter == s.char)
        : grid.pool.firstWhere((t) => !t.used && !t.eliminated && !answer.contains(t.letter));
    mistaken = true;
    grid.onLetterTap(tile);
  }
}

GameState _newGame(SaveService save) {
  final settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false;
  final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  // la sauvegarde programmée (600 ms) ne doit pas partir après la fin du test (voir red_joker_test)
  addTearDown(game.dispose);
  return game;
}

/// Une partie bien remplie, écrite sur le disque (simulé) par les vraies classes d'état, puis lue comme la copie de
/// secours la lit (SaveService.readAllForBackup).
Future<Map<String, dynamic>> _realisticBackup() async {
  final save = SaveService();
  final game = _newGame(save);
  final settings = game.settings;
  game.clock = () => DateTime(2026, 12, 10, 9);
  settings
    ..setLocale('fr')
    ..setPlayerId('Ciné [fan] 42')
    ..toggleTheme();
  game.grantJokers(reveal: 6, eliminate: 4, actor: 2, character: 2, hint: 3, redJoker: 1, skip: 1);

  // Jeu principal : une énigme essayée (un essai raté, des jokers) puis mise de côté par « Passer, j'y reviendrai ».
  game.enterWorld(1);
  game.loadPuzzle();
  expect(game.useRevealJoker(), isNotNull);
  _typeWithOneMistake(game);
  expect(game.validate(), 'wrong');
  expect(game.useEliminateJoker(), isNotEmpty);
  game.skipCurrentLevel();
  // L'énigme en cours : un indice, un essai raté, puis quelques lettres posées.
  expect(game.currentLevelNumber, 2);
  game.useHintJoker();
  _typeWithOneMistake(game);
  expect(game.validate(), 'wrong');
  game.onLetterTap(game.pool.firstWhere((t) => !t.used && !t.eliminated));

  // Carte : une énigme commencée sur la carte, quittée en cours (mise de côté elle aussi).
  game.startSingle(9, 3);
  _typeWithOneMistake(game);
  expect(game.validate(), 'wrong');
  game.leaveSingle();

  // Event Halloween : un pitch essayé puis passé, le suivant commencé (mêmes grilles de lettres que le jeu).
  final halloween = game.halloween..markVisited();
  halloween.loadCurrent();
  _typeWithOneMistake(halloween);
  expect(halloween.validate(), 'wrong');
  expect(halloween.skipCurrent(), isTrue);
  halloween.onLetterTap(halloween.pool.firstWhere((t) => !t.used && !t.eliminated));

  // Calendrier de l'Avent : une case trouvée, une autre commencée (un piège touché, un piège retiré par un joker).
  final advent = game.advent;
  expect(advent.open(1), isTrue);
  expect(advent.choose(kAdventAnswerId), AdventAnswer.solved);
  expect(advent.open(10), isTrue);
  expect(advent.choose(0), AdventAnswer.trap);
  expect(advent.removeTrap(), isNotNull);
  await game.flushSave();

  // La carte du Continent.
  final map = MapProgress()
    ..setStatus('1-1', RiddleStatus.found, attempts: 2)
    ..setStatus('1-2', RiddleStatus.failed, attempts: 3)
    ..setStatus('picto:alien', RiddleStatus.found)
    ..setBonus('1-1', true)
    ..setQcm('picto:heat', const PictoQcmState(hit: [1, 3], cut: [0], hint: true))
    ..advanceFunTurn('fun:3')
    ..markZonesNew([4, 5])
    ..markRegionsNew([2])
    ..claimZoneReward(1)
    ..claimRegionReward(1)
    ..setLastZone(2)
    ..setLastRegion(1)
    ..finishV1Migration(solved: 12, lastZone: 2);
  await map.flushSave();
  map.dispose();

  // Énigme du jour : trois suites de jours (deux jours, un trou de deux jours, un jour, un trou, aujourd'hui).
  var now = DateTime(2026, 12, 15, 9);
  final daily = DailyRiddleState(saveService: save, clock: () => now);
  await daily.load();
  for (final day in [15, 16, 19, 21]) {
    now = DateTime(2026, 12, day, 9);
    expect(await daily.solve(daily.today), isNotNull, reason: 'le $day décembre');
  }
  await daily.answerReminder(accepted: true, hour: 21);

  // Défi du jour.
  final defi = DefiState(saveService: save)
    ..currentIndex = 3
    ..currentDayStart = DateTime.utc(2026, 12, 10)
    ..officielDoneDayStart = DateTime.utc(2026, 12, 10)
    ..playedDefiIds = ['defi-1', 'defi-7']
    ..bestTimes = {'defi-1': 42, 'defi-7': 31};
  await defi.flushSave();

  // L'énigme de la semaine.
  final enigme = EnigmeState(saveService: save, settings: settings)
    ..currentIndex = 5
    ..currentWeekStart = DateTime.utc(2026, 12, 7)
    ..extraLettersFromAds = 2
    ..attemptsUsedToday = 1
    ..lastAttemptDay = DateTime.utc(2026, 12, 10)
    ..solved = true
    ..solvedDay = 3
    ..solveSeconds = 187
    ..rewardLabels = ['Révéler', 'Indice']
    ..participated = true
    ..scoreSubmitted = true
    ..pendingBilan = const EnigmeBilan(weekId: '2026-11-30', enigmeIndex: 4, solved: true, solveSeconds: 90, solvedDay: 2)
    ..historique = const [
      EnigmeHistoryEntry(weekId: '2026-11-30', sujet: 'Alien', solveSeconds: 90, solvedDay: 2, rang: 12, total: 340),
      EnigmeHistoryEntry(weekId: '2026-11-23', sujet: 'Heat', solveSeconds: 300, solvedDay: 5),
    ];
  await enigme.flushSave();
  enigme.dispose();

  // Multijoueur.
  final multiplayer =
      MultiplayerState(saveService: save, matchmaking: MultiplayerMatchmakingService(), settings: settings)
        ..eloRating = 1234
        ..matchesPlayed = 7
        ..matchesUsedToday = 2
        ..lastMatchDay = DateTime.utc(2026, 12, 10)
        ..historique = [
          MultiplayerMatchHistoryEntry(
              resultat: 'victoire', eloAvant: 1210, eloApres: 1234, date: DateTime.utc(2026, 12, 10, 8)),
          MultiplayerMatchHistoryEntry(
              resultat: 'defaite', eloAvant: 1225, eloApres: 1210, date: DateTime.utc(2026, 12, 9, 20)),
        ]
        ..historiquePioche = {'m-12', 'm-40'};
  await multiplayer.flushSave();

  // La série v1 (jours joués d'affilée).
  final streak = StreakState(saveService: save)
    ..currentStreak = 9
    ..lastActionDay = DateTime.utc(2026, 12, 10);
  await save.saveStreak(streak.toJson());

  await save.saveSettings(settings.toJson());
  await game.flushSave();
  return save.readAllForBackup();
}

/// La sauvegarde automatique telle que le vrai service la fait, sans Firestore : les documents envoyés sont gardés,
/// et la lecture rend [remote].
class _RecordingCloud extends CloudSyncService {
  final List<Map<String, dynamic>> sent = [];
  Map<String, dynamic>? remote;

  @override
  Future<bool> sendBackupDocument(Map<String, dynamic> document) async {
    sent.add(document);
    remote = document;
    return true;
  }

  @override
  Future<Map<String, dynamic>?> fetchBackupDocument() async => remote;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('copie réaliste, écrite par les vraies classes d\'état', () {
    late Map<String, dynamic> backup;
    setUp(() async => backup = await _realisticBackup());

    test('elle est bien remplie, et sans encodage elle contient les listes de listes que Firestore refuse', () {
      expect(backup.keys.toSet(), {'save', 'settings', 'enigme', 'defi', 'multiplayer', 'streak', 'map', 'daily'});
      final save = backup['save'] as Map<String, dynamic>;
      final level = save['level'] as Map<String, dynamic>;
      expect(level['key'], '1-2');
      expect(level['pool'], isNotEmpty);
      expect(level['attempts'], hasLength(1));
      expect((save['postponedLevels'] as Map).keys.toSet(), {'1-1', '9-3'});
      expect(((save['halloween'] as Map)['grids'] as Map).keys.toSet(), {'0', '1'});
      expect(((save['advent'] as Map)['cases'] as Map).keys, ['10']);
      expect((backup['map'] as Map)['qcm'], isNotEmpty);
      expect(((backup['daily'] as Map)['streak'] as Map)['runs'], [40, 41, 44, 44, 46, 46]);
      expect((backup['enigme'] as Map)['historique'], hasLength(2));
      expect((backup['multiplayer'] as Map)['historique'], hasLength(2));
      expect((backup['defi'] as Map)['bestTimes'], {'defi-1': 42, 'defi-7': 31});
      expect((backup['streak'] as Map)['currentStreak'], 9);

      // Le défaut : sans encodage, ce document est refusé en entier.
      final nested = nestedListPaths(backup);
      expect(nested, contains('save.level.pool[0]'));
      expect(nested, contains('save.level.attempts[0]'));
      expect(nested, contains('save.postponedLevels.1-1.pool[0]'));
      expect(nested, contains('save.postponedLevels.9-3.attempts[0]'));
      expect(nested, contains('save.halloween.grids.0.attempts[0]'));
      // Depuis la forme à plat de la série, l'énigme du jour n'en fait plus partie.
      expect(nested.where((p) => p.startsWith('daily')), isEmpty);
    });

    test('après encodage : plus aucune liste directement dans une liste, nulle part', () {
      final document = encodeBackupForFirestore(backup);
      expect(nestedListPaths(document), isEmpty);
      // Tout ce que Firestore doit écrire reste du JSON ordinaire.
      expect(() => jsonEncode(document), returnsNormally);
      expect(document.keys.toSet(), backup.keys.toSet());
    });

    test('la grille en cours et les grilles mises de côté partent en texte, sous de nouvelles clés', () {
      final original = jsonDecode(jsonEncode(backup)) as Map<String, dynamic>;
      final document = encodeBackupForFirestore(backup);
      final save = document['save'] as Map<String, dynamic>;
      expect(save.containsKey('level'), isFalse);
      expect(save.containsKey('postponedLevels'), isFalse);
      expect(jsonDecode(save['levelJson'] as String), (backup['save'] as Map)['level']);
      expect(jsonDecode(save['postponedLevelsJson'] as String), (backup['save'] as Map)['postponedLevels']);
      // Le reste de la partie ne change pas de forme (jokers, mondes, Avent...).
      for (final key in ['revealCount', 'remainingLevels', 'worldsPlayedHistory', 'advent', 'colorsSeen']) {
        expect(save[key], (backup['save'] as Map)[key], reason: key);
      }
      for (final section in ['settings', 'enigme', 'defi', 'multiplayer', 'streak', 'map', 'daily']) {
        expect(document[section], backup[section], reason: section);
      }
      // L'encodage ne touche pas à la copie locale qu'on lui donne.
      expect(backup, original);
    });

    test('aller-retour : encodage puis décodage rendent les données d\'origine', () {
      final document = encodeBackupForFirestore(backup);
      final back = decodeBackupFromFirestore(document);
      expect(back, backup);
      // Y compris après un passage par le texte (ce que fait l'écriture locale).
      expect(jsonDecode(jsonEncode(back)), jsonDecode(jsonEncode(backup)));
      // Décoder deux fois, ou décoder une copie jamais encodée, ne change rien.
      expect(decodeBackupFromFirestore(back), backup);
      expect(decodeBackupFromFirestore(backup), backup);
    });

    test('le service envoie le document encodé, et rend à la restauration la forme locale', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final cloud = _RecordingCloud();
      expect(await cloud.backup(backup), isTrue);
      expect(cloud.sent, hasLength(1));
      expect(nestedListPaths(cloud.sent.single), isEmpty);
      expect((cloud.sent.single['save'] as Map).containsKey('level'), isFalse);
      // Firestore ajoute la date d'écriture : elle ne gêne pas le décodage.
      cloud.remote = {...cloud.sent.single, 'updatedAt': DateTime.utc(2026, 12, 22)};
      final restored = (await cloud.restore())!;
      expect({...restored}..remove('updatedAt'), backup);
      debugDefaultTargetPlatformOverride = null;
    });

    test('nouveau téléphone : la grille en cours, les grilles mises de côté et la série reviennent', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final cloud = _RecordingCloud();
      await cloud.backup(backup);
      SharedPreferences.setMockInitialValues({});
      final save = SaveService();
      await save.writeAllFromBackup((await cloud.restore())!);
      debugDefaultTargetPlatformOverride = null;

      final game = _newGame(save);
      await game.restore();
      game.loadPuzzle();
      final level = (backup['save'] as Map)['level'] as Map;
      expect([for (final t in game.pool) [t.letter, t.used, t.eliminated, t.consumed]], level['pool']);
      expect(game.guess, level['guess']);
      expect(game.attemptRows, level['attempts']);
      expect(game.hintRevealed, isTrue);
      // L'énigme mise de côté par « Passer, j'y reviendrai » retrouve son essai et ses jokers.
      game.currentLevelNumber = 1;
      game.loadPuzzle();
      final postponed = ((backup['save'] as Map)['postponedLevels'] as Map)['1-1'] as Map;
      expect([for (final t in game.pool) [t.letter, t.used, t.eliminated, t.consumed]], postponed['pool']);
      expect(game.attemptRows, postponed['attempts']);
      expect(game.lockedSlots, isNotEmpty);

      final daily = DailyRiddleState(saveService: save, clock: () => DateTime(2026, 12, 21, 12));
      await daily.load();
      expect(daily.solvedToday, isTrue);
      expect(daily.streak.totalSolved, 4);
      expect(daily.streak.isSolved(41), isTrue);
      expect(daily.streak.isSolved(42), isFalse);
      expect((daily.reminderOn, daily.reminderHour), (true, 21));
    });

    test('une 2.1.x qui restaure ce document ne plante pas : simplement pas de grille en cours', () async {
      // La 2.1.1 écrit chaque section telle quelle (son writeAllFromBackup ne connaît ni le texte ni le marqueur), et
      // son GameState est le même fichier qu'ici (aucune différence avec release-2.1.1).
      final document = encodeBackupForFirestore(backup);
      SharedPreferences.setMockInitialValues({
        'cine_devinette_save_v1': jsonEncode(document['save']),
        'cine_devinette_settings_v1': jsonEncode(document['settings']),
      });
      final game = _newGame(SaveService());
      await game.restore();
      expect(game.worldIndex, 1);
      expect(game.currentLevelNumber, 2);
      expect(game.revealCount, (backup['save'] as Map)['revealCount']);
      game.loadPuzzle();
      expect(game.pool.any((t) => t.used || t.eliminated || t.consumed), isFalse, reason: 'grille neuve');
      expect(game.attemptRows, isEmpty);
      expect(game.canPostponeLevel, isTrue);
      game.skipCurrentLevel();
      // Les grilles de l'event Halloween, protégées par le filet de sécurité, sont ignorées sans erreur.
      game.halloween.loadCurrent();
      expect(game.halloween.pool.any((t) => t.used), isFalse);
      // Et sa sauvegarde suivante repart propre.
      await game.flushSave();
      final rewritten = (await SaveService().load())!;
      expect(rewritten.containsKey('levelJson'), isFalse);
      expect(rewritten.containsKey('postponedLevelsJson'), isFalse);
    });
  });

  group('filet de sécurité', () {
    test('une liste de listes ailleurs dans le document ne fait plus échouer la copie, et revient à l\'identique', () {
      final local = <String, dynamic>{
        'save': {
          'level': null,
          'postponedLevels': <String, dynamic>{},
          'halloween': {
            'grids': {
              '4': {
                'pool': [
                  ['A', true, false, false],
                  ['B', false, true, false],
                ],
                'attempts': [
                  [true, false],
                ],
                'guess': [0, null],
              },
            },
          },
        },
        'enigme': {
          'futur': [
            [1, 2],
            [3],
          ],
          'historique': [
            {
              'lignes': [
                [true],
                <dynamic>[],
              ],
            },
          ],
        },
        'vide': [<dynamic>[]],
        'profond': [
          [
            [
              [1],
            ],
          ],
        ],
        'simple': [1, 'deux', null, 3.5, true],
      };
      final document = encodeBackupForFirestore(local);
      expect(nestedListPaths(document), isEmpty);
      // Seule la liste fautive change de forme ; ce qui l'entoure reste lisible tel quel.
      final grid = (((document['save'] as Map)['halloween'] as Map)['grids'] as Map)['4'] as Map;
      expect(grid['pool'], {kBackupNestedListKey: '[["A",true,false,false],["B",false,true,false]]'});
      expect(grid['guess'], [0, null]);
      expect(document['simple'], [1, 'deux', null, 3.5, true]);
      expect(decodeBackupFromFirestore(document), local);
    });

    test('grille absente (énigme déjà trouvée) : l\'aller-retour garde la valeur nulle', () {
      final local = <String, dynamic>{
        'save': {'level': null, 'postponedLevels': <String, dynamic>{}, 'revealCount': 2},
      };
      final document = encodeBackupForFirestore(local);
      expect(document['save'], {'revealCount': 2, 'levelJson': 'null', 'postponedLevelsJson': '{}'});
      expect(decodeBackupFromFirestore(document), local);
    });

    test('document d\'une version d\'avant (ni texte ni marqueur) : inchangé', () {
      final v1 = <String, dynamic>{
        'save': {
          'worldIndex': 3,
          'level': null,
          'postponedLevels': <String, dynamic>{},
          'remainingLevels': [3, 4, 5],
        },
        'settings': {'locale': 'fr'},
        'updatedAt': DateTime.utc(2026, 11, 2),
      };
      expect(decodeBackupFromFirestore(v1), v1);
    });

    test('texte illisible : pas de grille en cours, jamais d\'erreur', () {
      final back = decodeBackupFromFirestore({
        'save': {
          'revealCount': 2,
          'levelJson': '{pas du json',
          'postponedLevelsJson': 12,
          'halloween': {
            'grids': {
              '0': {
                'answer': 'ALIEN',
                'pool': {kBackupNestedListKey: '[["A",'},
                'attempts': {kBackupNestedListKey: '{"pas": "une liste"}'},
              },
            },
          },
        },
      });
      final save = back['save'] as Map;
      expect(save.keys.toSet(), {'revealCount', 'halloween'});
      final grid = ((save['halloween'] as Map)['grids'] as Map)['0'] as Map;
      expect(grid, {'answer': 'ALIEN', 'pool': null, 'attempts': null});
    });

    test('une valeur impossible à écrire en texte est laissée de côté, le reste de la copie part', () {
      final document = encodeBackupForFirestore({
        'save': {'revealCount': 2, 'level': Object()},
        'defi': {
          'bestTimes': {'defi-1': 42},
          'bizarre': [
            [Object()],
          ],
        },
      });
      expect(document, {
        'save': {'revealCount': 2},
        'defi': {
          'bestTimes': {'defi-1': 42},
        },
      });
    });

    test('le pseudo du joueur ne peut pas se faire passer pour le marqueur', () {
      final local = <String, dynamic>{
        'settings': {'playerId': '{"$kBackupNestedListKey":"[[1]]"}', 'playerName': kBackupNestedListKey},
      };
      expect(decodeBackupFromFirestore(encodeBackupForFirestore(local)), local);
    });
  });
}

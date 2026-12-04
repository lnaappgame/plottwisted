// Reprise de la progression v1 sur la carte du Continent (étude de migration
// § 4.1 et § 4.6, décision D1 de Damien : chaque énigme v1 trouvée = 1 ★).
import 'dart:io';
import 'dart:math';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/logic/v1_migration.dart';
import 'package:cine_devinette/continent/v1_reprise.dart';
import 'package:cine_devinette/data/puzzles_data.dart';
import 'package:cine_devinette/services/progress_leaderboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ContinentData _loadData() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
    );

int _size(int n) => kWorlds.where((w) => w.number == n).firstOrNull?.puzzles.length ?? 0;

Set<String> _keys({
  Iterable<int> played = const [],
  int current = 0,
  Iterable<int> remaining = const [],
  String? pending,
}) =>
    v1SolvedKeys(
        worldsPlayed: played, currentWorld: current, remainingInCurrent: remaining, solvedPending: pending, worldSize: _size);

/// Mondes v1 finis dans l'ordre 1..n, puis le monde n+1 commencé avec [doneInNext] niveaux trouvés.
Set<String> _inOrder(int n, {int doneInNext = 0}) => _keys(
      played: [for (var w = 1; w <= n + 1; w++) w],
      current: n + 1,
      remaining: [for (var l = doneInNext + 1; l <= 10; l++) l],
    );

void main() {
  group('v1SolvedKeys : énigmes v1 trouvées', () {
    test('joueur dans le tutoriel : rien à reprendre', () {
      expect(_keys(current: 0, remaining: [2, 3, 4]), isEmpty);
    });

    test('monde 1 entamé : les niveaux sortis de la file sont trouvés', () {
      expect(_keys(played: [1], current: 1, remaining: [4, 5, 6, 7, 8, 9, 10]), {'1-1', '1-2', '1-3'});
    });

    test('niveau passé (« j\'y reviendrai ») : reste à faire', () {
      expect(_keys(played: [1], current: 1, remaining: [3, 5, 6, 7, 8, 9, 10, 2]), {'1-1', '1-4'});
    });

    test('révélation en attente : le niveau compte déjà', () {
      expect(_keys(played: [1], current: 1, remaining: [3, 4, 5, 6, 7, 8, 9, 10], pending: '1-3'), {'1-1', '1-2', '1-3'});
    });

    test('révélation du dernier niveau en attente : le monde est entier', () {
      expect(_keys(played: [1], current: 1, remaining: [10], pending: '1-10'), {for (var l = 1; l <= 10; l++) '1-$l'});
    });

    test('mondes finis + monde en cours vide (fin de monde, choix pas encore fait)', () {
      final keys = _keys(played: [1, 3, 12], current: 12, remaining: const []);
      expect(keys, hasLength(30));
      expect(keys, containsAll(['1-10', '3-1', '12-10']));
    });

    test('monde inconnu (sauvegarde d\'une version plus récente) : ignoré', () {
      expect(_keys(played: [1, 99], current: 99, remaining: [2]), {for (var l = 1; l <= 10; l++) '1-$l'});
    });

    test('révélation en attente d\'un autre monde : ignorée', () {
      expect(_keys(played: [2], current: 2, remaining: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], pending: '1-4'), isEmpty);
    });

    test('même total que le score du classement v1, sur 200 sauvegardes tirées au hasard', () {
      final rng = Random(2026);
      final numbers = [for (final w in kWorlds) w.number];
      for (var i = 0; i < 200; i++) {
        final played = (List.of(numbers)..shuffle(rng)).take(rng.nextInt(numbers.length + 1)).toList();
        final current = played.isEmpty || rng.nextInt(10) == 0 ? 0 : played[rng.nextInt(played.length)];
        final size = _size(current);
        final remaining = current == 0
            ? <int>[]
            : (List.generate(size, (l) => l + 1)..shuffle(rng)).take(rng.nextInt(size + 1)).toList();
        final level = remaining.isEmpty ? 1 : remaining.first;
        final pending = current > 0 && remaining.isNotEmpty && rng.nextBool() ? '$current-$level' : null;
        final keys = _keys(played: played, current: current, remaining: remaining, pending: pending);
        final score = progressScore(
          worldsPlayed: played,
          currentWorld: current,
          remainingInCurrent: remaining.length,
          pendingSolve: pending != null,
          worldSize: _size,
        );
        expect(keys.length, score, reason: 'sauvegarde $i : $played / $current / $remaining / $pending');
      }
    });
  });

  group('applyV1Migration : la carte après la reprise', () {
    late ContinentData data;
    setUpAll(() => data = _loadData());
    setUp(() => SharedPreferences.setMockInitialValues({}));

    V1MigrationReport? migrate(MapProgress p, Set<String> keys, {int world = 0, int level = 1}) => applyV1Migration(
          progress: p,
          map: data.map,
          riddleKeys: data.riddleKeys,
          solvedKeys: keys,
          currentWorld: world,
          currentLevel: level,
        );

    ContinentRules rulesOf(MapProgress p) => ContinentRules(
        map: data.map, riddleKeys: data.riddleKeys, statusOf: p.statusOf, liftStartOrder: p.v1Solved > 0);

    test('nouveau joueur : reprise notée, carte vide, pas de message', () {
      final p = MapProgress();
      final report = migrate(p, const {})!;
      expect(report.solved, 0);
      expect(p.v1Migrated, isTrue);
      expect(p.v1WelcomePending, isFalse);
      expect(rulesOf(p).stars, 0);
      expect(rulesOf(p).phase, StartPhase.depart); // ordre de départ imposé gardé
    });

    test('monde 1 fini : 10 ★, 2 zones conquises, aucune récompense redonnée', () {
      final p = MapProgress();
      final report = migrate(p, _inOrder(1), world: 2, level: 1)!;
      expect(report.solved, 10);
      expect(report.stars, 10);
      expect(report.zones, 2);
      expect(p.rewardedZones, hasLength(2)); // déjà récompensées : pas de joker de conquête
      expect(p.riddlesSinceAd, 0);
      expect(p.v1WelcomePending, isTrue);
      final rules = rulesOf(p);
      expect(rules.phase, StartPhase.free); // D3 : ordre de départ levé
      expect(rules.openZones, isNotEmpty);
      expect(p.newZones, rules.openZones);
    });

    test('la zone du monde v1 en cours devient la dernière zone jouée', () {
      final p = MapProgress();
      migrate(p, _inOrder(3, doneInNext: 7), world: 4, level: 8);
      final last = data.map.zoneById[p.lastZoneId]!;
      expect(last.world, 4);
      expect(last.half, 2);
    });

    test('mondes 1 à 35 finis : les 350 énigmes v1 sont sur la carte agrandie (étude : 250 avant)', () {
      final p = MapProgress();
      final report = migrate(p, _keys(played: [for (var w = 1; w <= 35; w++) w], current: 35, remaining: const []))!;
      expect(report.solved, 350);
      expect(report.stars, 350);
      expect(report.zones, 70);
    });

    test('une seule fois : un second appel ne change rien', () {
      final p = MapProgress();
      migrate(p, _inOrder(1));
      final before = p.toJson().toString();
      expect(migrate(p, _inOrder(10)), isNull);
      expect(p.toJson().toString(), before);
    });

    test('une énigme déjà trouvée sur la carte le reste', () {
      final p = MapProgress()..setStatus('5-3', RiddleStatus.found);
      migrate(p, _inOrder(1));
      expect(p.statusOf('5-3'), RiddleStatus.found);
      expect(p.statusOf('1-1'), RiddleStatus.found);
    });

    test('la reprise survit à la sauvegarde et à la relecture', () async {
      final p = MapProgress();
      migrate(p, _inOrder(2));
      await p.flushSave();
      final q = MapProgress();
      await q.restore();
      expect(q.v1Migrated, isTrue);
      expect(q.v1Solved, 20);
      expect(q.v1WelcomePending, isTrue);
      expect(q.statusOf('2-10'), RiddleStatus.found);
    });
  });

  group('guardV1Reprise : la reprise ne bloque jamais le lancement (B1, 2.0.0)', () {
    test('une erreur est gardée pour Crashlytics, une seule fois, et la carte reste non reprise', () async {
      final progress = MapProgress();
      final report = await guardV1Reprise(() async {
        progress.importFoundKeys({'1-1'});
        throw StateError('sauvegarde v1 inattendue');
      });
      expect(report, isNull);
      expect(progress.v1Migrated, isFalse); // retentée au lancement suivant
      final err = takeV1RepriseError();
      expect(err, isNotNull);
      expect(err!.error, isA<StateError>());
      expect(takeV1RepriseError(), isNull);
    });

    test('sans erreur : le rapport passe, rien en attente', () async {
      final report = await guardV1Reprise(() async => const V1MigrationReport(solved: 3, stars: 3, zones: 0));
      expect(report?.solved, 3);
      expect(takeV1RepriseError(), isNull);
    });

    test("reprise retentée après une erreur à mi-chemin : même carte que d'un seul coup", () async {
      SharedPreferences.setMockInitialValues({});
      final data = _loadData();
      final keys = _inOrder(3, doneInNext: 4);
      final once = MapProgress();
      applyV1Migration(progress: once, map: data.map, riddleKeys: data.riddleKeys, solvedKeys: keys, currentWorld: 4, currentLevel: 5);
      final twice = MapProgress();
      await guardV1Reprise(() async {
        twice.importFoundKeys(keys);
        throw StateError('coupure');
      });
      takeV1RepriseError();
      applyV1Migration(progress: twice, map: data.map, riddleKeys: data.riddleKeys, solvedKeys: keys, currentWorld: 4, currentLevel: 5);
      expect(twice.toJson(), once.toJson());
    });
  });
}

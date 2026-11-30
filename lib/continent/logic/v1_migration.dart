import '../data/continent_map.dart';
import 'continent_rules.dart';
import 'map_progress.dart';

// Reprise de la progression v1 sur la carte du Continent (étude de migration
// § 4.1 ; décision D1 de Damien, 30/11/2026 : chaque énigme trouvée dans la v1
// donne directement son ★ sur la carte).

/// Clés « monde-niveau » des énigmes v1 trouvées, déduites de la navigation v1
/// sauvegardée.
///
/// La v1 ne garde aucune liste d'énigmes résolues. On reprend donc la formule
/// du score du classement (`progressScore`), niveau par niveau :
/// - chaque monde de [worldsPlayed] autre que le monde en cours est fini en
///   entier (on ne quitte un monde qu'après son dernier niveau) ;
/// - dans le monde en cours, les niveaux qui ne sont plus dans
///   [remainingInCurrent] sont trouvés ;
/// - plus le niveau de [solvedPending] (trouvé, révélation pas encore quittée :
///   il est encore dans la liste des restants).
///
/// Le tutoriel (monde 0) ne compte pas. Un monde inconnu de cette version
/// (taille 0) ne donne rien. Toutes les clés sont reprises, même celles des
/// énigmes absentes de la carte : elles comptent dès que leur zone existe.
Set<String> v1SolvedKeys({
  required Iterable<int> worldsPlayed,
  required int currentWorld,
  required Iterable<int> remainingInCurrent,
  required String? solvedPending,
  required int Function(int world) worldSize,
}) {
  final keys = <String>{};
  for (final w in worldsPlayed.toSet()) {
    if (w <= 0 || w == currentWorld) continue;
    final size = worldSize(w);
    for (var l = 1; l <= size; l++) {
      keys.add('$w-$l');
    }
  }
  if (currentWorld > 0) {
    final size = worldSize(currentWorld);
    final remaining = remainingInCurrent.toSet();
    for (var l = 1; l <= size; l++) {
      if (!remaining.contains(l)) keys.add('$currentWorld-$l');
    }
    final pending = _parseKey(solvedPending);
    if (pending != null && pending.world == currentWorld && pending.level >= 1 && pending.level <= size) {
      keys.add('$currentWorld-${pending.level}');
    }
  }
  return keys;
}

({int world, int level})? _parseKey(String? key) {
  if (key == null) return null;
  final parts = key.split('-');
  if (parts.length != 2) return null;
  final w = int.tryParse(parts[0]), l = int.tryParse(parts[1]);
  if (w == null || l == null) return null;
  return (world: w, level: l);
}

/// Ce que la reprise a donné, pour le message d'accueil et la mesure.
class V1MigrationReport {
  /// Énigmes v1 reprises (carte ou non).
  final int solved;

  /// ★ sur la carte après la reprise.
  final int stars;

  /// Zones conquises après la reprise.
  final int zones;
  const V1MigrationReport({required this.solved, required this.stars, required this.zones});
}

/// Applique la reprise à la carte, une seule fois (au premier lancement du
/// Continent, avant toute énigme jouée sur la carte). Renvoie null si elle a
/// déjà eu lieu.
///
/// - Chaque clé de [solvedKeys] devient « trouvée ». Une énigme déjà trouvée
///   sur la carte le reste ; le compteur de pubs n'avance pas.
/// - Aucune récompense redonnée : la v1 a déjà donné celles de fin de monde et
///   de palier. Les zones et régions conquises par la reprise sont notées
///   « déjà récompensées », sans joker.
/// - Les zones jouables après la reprise sont marquées « nouvelles », et la
///   zone écrite du monde v1 en cours devient la dernière zone jouée (la
///   flèche de zone conseillée part de là).
V1MigrationReport? applyV1Migration({
  required MapProgress progress,
  required ContinentMap map,
  required Map<int, List<String>> riddleKeys,
  required Set<String> solvedKeys,
  int currentWorld = 0,
  int currentLevel = 1,
}) {
  if (progress.v1Migrated) return null;
  progress.importFoundKeys(solvedKeys);
  final rules = ContinentRules(
    map: map,
    riddleKeys: riddleKeys,
    statusOf: progress.statusOf,
    liftStartOrder: solvedKeys.isNotEmpty,
  );
  progress.rewardedZones.addAll(rules.conquered);
  for (final r in map.regions) {
    if (!r.reserve && rules.regionComplete(r.id)) progress.rewardedRegions.add(r.id);
  }
  int? lastZone;
  if (currentWorld > 0) {
    final half = currentLevel <= 5 ? 1 : 2;
    lastZone = map.zones.where((z) => z.isWritten && z.world == currentWorld && (z.half ?? 1) == half).firstOrNull?.id;
  }
  if (solvedKeys.isNotEmpty) progress.markZonesNew(rules.openZones);
  progress.finishV1Migration(solved: solvedKeys.length, lastZone: lastZone);
  return V1MigrationReport(solved: solvedKeys.length, stars: rules.stars, zones: rules.conquered.length);
}

import 'dart:async';

import '../data/puzzles_data.dart';
import '../services/analytics_service.dart';
import '../services/game_state.dart';
import 'data/continent_data.dart';
import 'logic/map_progress.dart';
import 'logic/v1_migration.dart';

/// Reprise de la progression v1 sur la carte, si elle n'a pas encore eu lieu :
/// au lancement (avant toute énigme jouée sur la carte), ou après la
/// restauration d'une sauvegarde Google venue d'une v1 (sans carte). Lit la
/// navigation v1 sauvegardée, jamais celle d'une énigme de la carte.
Future<V1MigrationReport?> runV1Reprise({
  required GameState game,
  required MapProgress progress,
  required ContinentData data,
  AnalyticsService? analytics,
}) async {
  final report = applyV1Migration(
    progress: progress,
    map: data.map,
    riddleKeys: data.riddleKeys,
    solvedKeys: v1SolvedKeys(
      worldsPlayed: game.v1WorldsPlayed,
      currentWorld: game.v1WorldIndex,
      remainingInCurrent: game.v1RemainingLevels,
      solvedPending: game.v1SolvedPending,
      worldSize: (n) => kWorlds.where((w) => w.number == n).firstOrNull?.puzzles.length ?? 0,
    ),
    currentWorld: game.v1WorldIndex,
    currentLevel: game.v1CurrentLevel,
  );
  if (report == null) return null;
  // La grille v1 en cours (lettres, jokers joués) suit sur la carte.
  game.shareV1GridWithMap();
  // Cadeau de bienvenue des anciens joueurs (choix par défaut D4).
  if (report.solved > 0) game.grantJokers(reveal: 1, eliminate: 1, hint: 1);
  if (analytics != null) {
    unawaited(analytics.logV1Migration(solved: report.solved, stars: report.stars, zones: report.zones));
  }
  await progress.flushSave();
  return report;
}

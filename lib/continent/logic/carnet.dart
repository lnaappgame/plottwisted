import '../data/continent_data.dart';
import '../data/continent_map.dart';
import 'continent_rules.dart';

/// Les films déjà trouvés d'une zone, dans l'ordre de la zone.
class CarnetZone {
  final MapZone zone;
  final List<ZoneRiddle> found;

  /// Nombre de films de la zone, trouvés ou non.
  final int total;
  const CarnetZone(this.zone, this.found, this.total);
}

/// Une région du Carnet : ses zones où au moins un film est trouvé.
class CarnetRegion {
  final MapRegion region;
  final List<CarnetZone> zones;
  const CarnetRegion(this.region, this.zones);

  int get films => zones.fold(0, (n, z) => n + z.found.length);
}

/// Le Carnet (2.2.0, demande de joueurs : « relire les énigmes déjà
/// validées ») : tous les films déjà trouvés sur la carte, rangés par région
/// (dans l'ordre d'ouverture) puis par zone. Classe pure, sans Flutter.
///
/// - Un film = une énigme écrite ou un Storyboard. Les questions des
///   mini-zones fun ne sont pas des films : elles n'y entrent pas (elles
///   comptent pourtant pour 1 ★ chacune, d'où [funFound]).
/// - Un film pas encore trouvé n'apparaît nulle part : aucun spoiler.
/// - Rien n'est écrit : le Carnet ne fait que lire la progression.
class Carnet {
  final List<CarnetRegion> regions;

  /// Films trouvés.
  final int films;

  /// Films de la carte (350 énigmes écrites et 140 Storyboards en 2.1).
  final int total;

  /// Questions des mini-zones fun trouvées dans la langue du jeu : des
  /// étoiles qui ne sont pas des films.
  final int funFound;

  const Carnet({required this.regions, required this.films, required this.total, required this.funFound});

  bool get isEmpty => films == 0;

  /// La zone compte pour le Carnet : écrite ou en images, avec ses énigmes.
  static bool isFilmZone(ContinentData data, MapZone z) =>
      (z.isWritten || z.isPictos) && data.riddlesOf(z.id).isNotEmpty;

  static Carnet build(ContinentData data, int Function(String key) statusOf, {String locale = 'fr'}) {
    final map = data.map;
    // Régions dans l'ordre d'ouverture, puis celles que `ordre` ne cite pas.
    final ids = <int>[
      ...map.order,
      for (final r in map.regions)
        if (!map.order.contains(r.id)) r.id
    ];
    final regions = <CarnetRegion>[];
    var films = 0, total = 0, funFound = 0;
    for (final id in ids) {
      final region = map.regionById[id];
      if (region == null || region.reserve) continue;
      final zones = <CarnetZone>[];
      for (final z in map.zonesOf(id)) {
        final riddles = data.riddlesOf(z.id);
        if (z.isFun) {
          if (!data.funHiddenIn(z, locale)) {
            funFound += riddles.where((r) => statusOf(r.key) == RiddleStatus.found).length;
          }
          continue;
        }
        if (!isFilmZone(data, z)) continue;
        total += riddles.length;
        final found = [
          for (final r in riddles)
            if (statusOf(r.key) == RiddleStatus.found) r
        ];
        if (found.isEmpty) continue;
        films += found.length;
        zones.add(CarnetZone(z, found, riddles.length));
      }
      if (zones.isNotEmpty) regions.add(CarnetRegion(region, zones));
    }
    return Carnet(regions: regions, films: films, total: total, funFound: funFound);
  }
}

import 'dart:math' as math;

import '../data/continent_map.dart';

/// État d'une énigme dans la progression du Continent.
abstract final class RiddleStatus {
  static const todo = 0;
  static const found = 1; // trouvée : 1 ★
  static const failed = 2; // ratée (ou réponse révélée par un joker) : à retenter
  static const skipped = 3; // passée, à reprendre
}

/// Ce qu'on peint sur une zone.
enum ZoneState {
  reserve, // terres inconnues : brume blanche
  regionLocked, // région pas encore ouverte : voile sombre
  locked, // zone pas encore ouverte dans une région ouverte : voile léger, nom caché
  open, // jouable
  fresh, // jouable et nouvellement ouverte (liseré doré épais, ruban NOUVELLE)
  conquered, // 5 ★ : teinte de la région
  soon, // zone en images dont les images ne sont pas encore prêtes : « Bientôt », fermée
}

/// Ordre de départ : zone de départ seule, puis zone des premières images
/// seule, puis ouverture libre selon les règles.
enum StartPhase { depart, premiere, free }

/// Règles d'ouverture du Continent, reprises du prototype web (classe pure,
/// sans Flutter, testable). Recalculées à chaque changement de progression.
///
/// - 1 ★ par énigme trouvée ; une zone est conquise quand toutes ses énigmes
///   (5) sont trouvées.
/// - Une région est ouverte si elle n'est pas en réserve ET (★ totales ≥
///   seuil de son rang dans `ordre` OU une de ses zones est déjà touchée ou
///   conquise).
/// - Au tout début : la zone de départ seule ; une fois conquise, la zone des
///   premières images seule ; ensuite, les règles ci-dessous.
/// - Une zone est jouable si sa région est ouverte et : déjà touchée, OU porte
///   d'entrée de sa région, OU une voisine conquise, OU une voisine pictos qui
///   touche elle-même une zone conquise, OU (île sans voisine) au moins la
///   moitié des autres zones écrites de sa région conquises.
class ContinentRules {
  final ContinentMap map;

  /// Clés des énigmes de chaque zone jouable (écrite ou pictos), dans l'ordre.
  final Map<int, List<String>> riddleKeys;
  final int Function(String key) statusOf;

  /// Outil de test de la version interne : tout ouvrir (sauf la réserve).
  final bool openAll;

  /// Ancien joueur de la v1 dont la progression a été reprise : pas d'ordre de
  /// départ imposé, ses zones suivent tout de suite les règles normales (choix
  /// par défaut D3 de la version de test).
  final bool liftStartOrder;

  ContinentRules({
    required this.map,
    required this.riddleKeys,
    required this.statusOf,
    this.openAll = false,
    this.liftStartOrder = false,
  }) {
    _compute();
  }

  final Map<int, int> zoneStars = {};
  final Set<int> touched = {};
  final Set<int> conquered = {};
  final Set<int> openRegions = {};

  /// Zones jouables et pas encore conquises.
  final Set<int> openZones = {};
  int stars = 0;
  int totalStars = 0;

  /// Étape de l'ordre de départ imposé (voir _compute).
  StartPhase phase = StartPhase.free;

  static final Expando<Map<int, List<int>>> _gatesCache = Expando();

  /// Portes d'entrée de chaque région : ses 2 zones écrites les plus proches
  /// (vue de dessus) du centre de la région précédente dans `ordre` ; pour la
  /// première région (le Cœur), les 2 plus proches de la zone de départ.
  static Map<int, List<int>> gatesFor(ContinentMap map) {
    final cached = _gatesCache[map];
    if (cached != null) return cached;
    final start = map.startZone;
    final out = <int, List<int>>{};
    for (final r in map.regions) {
      if (r.reserve) continue;
      final k = map.order.indexOf(r.id);
      final prev = k > 0 ? map.regionById[map.order[k - 1]] : null;
      final ref = prev?.top ?? start.top;
      final written = map.zonesOf(r.id).where((z) => z.isWritten).toList()
        ..sort((a, b) => (a.top - ref).distance.compareTo((b.top - ref).distance));
      out[r.id] = [for (final z in written.take(2)) z.id];
    }
    _gatesCache[map] = out;
    return out;
  }

  bool _hasRiddles(MapZone z) => (riddleKeys[z.id] ?? const []).isNotEmpty;

  void _compute() {
    for (final z in map.zones) {
      final keys = riddleKeys[z.id] ?? const <String>[];
      if (z.isReserve || keys.isEmpty) continue;
      var n = 0;
      var t = false;
      for (final k in keys) {
        final s = statusOf(k);
        if (s == RiddleStatus.found) n++;
        if (s != RiddleStatus.todo) t = true;
      }
      zoneStars[z.id] = n;
      stars += n;
      totalStars += keys.length;
      if (t) touched.add(z.id);
      if (n == keys.length) conquered.add(z.id);
    }
    for (final r in map.regions) {
      if (r.reserve) continue;
      if (openAll) {
        openRegions.add(r.id);
        continue;
      }
      final threshold = map.thresholdFor(r.id);
      final started = r.zoneIds.any((id) => conquered.contains(id) || touched.contains(id));
      if (started || (threshold != null && stars >= threshold)) openRegions.add(r.id);
    }
    // Ordre de départ imposé (26/11/2026) : d'abord la zone de départ seule
    // (l'écrit le plus simple), puis la zone des premières images seule, pour
    // que le joueur découvre les deux types d'énigmes ; ensuite les règles
    // normales.
    if (!openAll && !liftStartOrder) {
      final start = map.startZone, first = map.premiereZone;
      if (!conquered.contains(start.id)) {
        if (openRegions.contains(start.regionId) && _hasRiddles(start)) openZones.add(start.id);
        phase = StartPhase.depart;
        return;
      }
      if (first != null && _hasRiddles(first) && !conquered.contains(first.id)) {
        if (openRegions.contains(first.regionId)) openZones.add(first.id);
        phase = StartPhase.premiere;
        return;
      }
    }
    final gates = gatesFor(map);
    bool passable(MapZone v) =>
        (v.isPictos || v.isFun) && openRegions.contains(v.regionId) && v.neighbors.any(conquered.contains);
    for (final z in map.zones) {
      if (z.isReserve || !_hasRiddles(z) || conquered.contains(z.id)) continue;
      if (!openRegions.contains(z.regionId)) continue;
      if (openAll || _zoneOpens(z, gates, passable)) openZones.add(z.id);
    }
  }

  bool _zoneOpens(MapZone z, Map<int, List<int>> gates, bool Function(MapZone) passable) {
    if (touched.contains(z.id)) return true;
    if ((gates[z.regionId] ?? const []).contains(z.id)) return true;
    for (final id in z.neighbors) {
      final v = map.zoneById[id];
      if (v == null) continue;
      if (conquered.contains(id) || passable(v)) return true;
    }
    if (z.neighbors.isEmpty) {
      // Île sans voisine : ouverte à la moitié des autres zones écrites de sa région.
      final others = map.zonesOf(z.regionId).where((o) => o.isWritten && o.id != z.id).toList();
      final done = others.where((o) => conquered.contains(o.id)).length;
      return others.isNotEmpty && done * 2 >= others.length;
    }
    return false;
  }

  bool regionOpen(int regionId) => openRegions.contains(regionId);

  /// La zone peut être ouverte (fiche) : jouable ou déjà conquise.
  bool zoneAccessible(int zoneId) => openZones.contains(zoneId) || conquered.contains(zoneId);

  ZoneState stateOf(int zoneId, {Set<int> fresh = const {}}) {
    final z = map.zoneById[zoneId];
    if (z == null || z.isReserve) return ZoneState.reserve;
    if (!openRegions.contains(z.regionId)) return ZoneState.regionLocked;
    if ((z.isPictos || z.isFun) && !_hasRiddles(z)) return ZoneState.soon;
    if (conquered.contains(zoneId)) return ZoneState.conquered;
    if (openZones.contains(zoneId)) return fresh.contains(zoneId) ? ZoneState.fresh : ZoneState.open;
    return ZoneState.locked;
  }

  int starsIn(int zoneId) => zoneStars[zoneId] ?? 0;
  int riddleCount(int zoneId) => riddleKeys[zoneId]?.length ?? 0;

  Iterable<MapZone> _playableIn(int regionId) => map.zonesOf(regionId).where(_hasRiddles);

  int regionStars(int regionId) => _playableIn(regionId).fold(0, (n, z) => n + starsIn(z.id));
  int regionTotalStars(int regionId) => _playableIn(regionId).fold(0, (n, z) => n + riddleCount(z.id));
  int regionConquered(int regionId) => _playableIn(regionId).where((z) => conquered.contains(z.id)).length;
  int regionZoneCount(int regionId) => _playableIn(regionId).length;

  /// Région terminée à 100 % : toutes ses zones jouables conquises (les
  /// zones « Bientôt », sans énigmes, ne comptent pas).
  bool regionComplete(int regionId) {
    final n = regionZoneCount(regionId);
    return n > 0 && regionConquered(regionId) == n;
  }

  /// Zones écrites jouables : les « énigmes principales » (celles de la v1,
  /// 70 zones et 350 énigmes en 2.1).
  Iterable<MapZone> get _mainZones => map.zones.where((z) => z.isWritten && !z.isReserve && _hasRiddles(z));
  int get mainZoneCount => _mainZones.length;
  int get mainRiddleCount => _mainZones.fold(0, (n, z) => n + riddleCount(z.id));

  /// Toutes les énigmes principales trouvées : chaque zone écrite conquise.
  bool get mainRiddlesComplete {
    final zones = _mainZones.toList();
    return zones.isNotEmpty && zones.every((z) => conquered.contains(z.id));
  }

  /// Toute la carte : chaque zone jouable conquise (Storyboards et mini-zones
  /// fun comprises ; les zones « Bientôt » ne comptent pas).
  bool get mapComplete {
    final zones = map.zones.where((z) => !z.isReserve && _hasRiddles(z)).toList();
    return zones.isNotEmpty && zones.every((z) => conquered.contains(z.id));
  }

  /// Part du continent conquise (zones conquises / zones jouables), 0-1.
  double get continentShare {
    final playable = map.zones.where((z) => !z.isReserve && _hasRiddles(z)).length;
    return playable == 0 ? 0 : conquered.length / playable;
  }

  /// Zone conseillée : jouable, pas conquise, la plus proche (vue de dessus)
  /// de la dernière zone jouée (à défaut, de la zone de départ). Restreinte à
  /// [inRegion] si donnée.
  MapZone? recommendedZone({int? lastZoneId, int? inRegion}) {
    final from = map.zoneById[lastZoneId ?? -1]?.top ?? map.startZone.top;
    MapZone? best;
    var bestD = double.infinity;
    for (final id in openZones) {
      final z = map.zoneById[id]!;
      if (inRegion != null && z.regionId != inRegion) continue;
      // Une zone déjà commencée passe devant (on finit ce qu'on commence).
      // Une mini-zone fun pas encore commencée passe derrière les vraies
      // énigmes : « Continuer » et la flèche « ICI » ne mènent à un quiz fun
      // que s'il ne reste rien d'autre d'ouvert (retour de Thierry, 06/12 :
      // les « Titres absurdes », « bof »).
      final started = touched.contains(id);
      final d = (z.top - from).distance - (started ? 10000 : 0) + (z.isFun && !started ? 5000 : 0);
      if (d < bestD) {
        bestD = d;
        best = z;
      }
    }
    return best;
  }

  /// Étoiles manquantes pour la prochaine région fermée dans l'ordre, ou null.
  ({MapRegion region, int missing})? nextLockedRegion() {
    for (final id in map.order) {
      final r = map.regionById[id];
      if (r == null || r.reserve || openRegions.contains(id)) continue;
      final t = map.thresholdFor(id) ?? 0;
      return (region: r, missing: math.max(0, t - stars));
    }
    return null;
  }
}

/// Ce que change un résultat d'énigme sur la carte (pour les toasts, rubans
/// « NOUVELLE » et récompenses).
class RecordEffect {
  final bool zoneConquered;
  final Set<int> newZones;
  final Set<int> newRegions;
  final bool starGained;

  /// Régions qui viennent d'être terminées à 100 %.
  final Set<int> completedRegions;

  /// Cette énigme vient de finir toutes les énigmes principales (les zones
  /// écrites) : vrai une seule fois, au moment où le joueur les finit. Une
  /// progression reprise de la v1, déjà complète, ne le déclenche pas.
  final bool mainRiddlesCompleted;

  /// Cette énigme vient de finir toute la carte.
  final bool mapCompleted;
  const RecordEffect({
    required this.zoneConquered,
    required this.newZones,
    required this.newRegions,
    required this.starGained,
    this.completedRegions = const {},
    this.mainRiddlesCompleted = false,
    this.mapCompleted = false,
  });

  static RecordEffect diff(ContinentRules before, ContinentRules after, int zoneId) => RecordEffect(
        zoneConquered: !before.conquered.contains(zoneId) && after.conquered.contains(zoneId),
        newZones: after.openZones.difference(before.openZones).difference(before.conquered),
        newRegions: after.openRegions.difference(before.openRegions),
        starGained: after.stars > before.stars,
        completedRegions: {
          for (final r in after.map.regions)
            if (!r.reserve && after.regionComplete(r.id) && !before.regionComplete(r.id)) r.id
        },
        mainRiddlesCompleted: !before.mainRiddlesComplete && after.mainRiddlesComplete,
        mapCompleted: !before.mapComplete && after.mapComplete,
      );
}

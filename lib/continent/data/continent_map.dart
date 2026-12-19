import 'dart:convert';
import 'dart:ui' show Color, Offset, Rect;

import 'package:flutter/services.dart' show AssetBundle;

/// Données de la carte du Continent, lues dans `assets/continent/map.json`
/// (exportées par l'outil de carte de PT prime). Rien n'est en dur dans le
/// code : pour agrandir le continent (nouvelles zones, nouvelle région, un
/// continent voisin), on change ces fichiers et les images/masques associés.
///
/// Deux repères coexistent dans map.json :
/// - `x`, `y` : vue de dessus (sert aux distances : portes d'entrée, zone
///   conseillée) ;
/// - `ex`, `ey`, `cadre` : repère projeté (la vue 3/4 peinte), de taille
///   [repere] (896 × 960) — l'image `continent.webp` en est un multiple.

/// written : énigmes écrites de la v1 ; pictos : Storyboards ; fun : mini-zone
/// fun (quiz, map.json v3, Projet 1B) ; reserve : terres pas encore ouvertes.
enum ZoneKind { written, pictos, fun, reserve }

ZoneKind _kindOf(String? type) => switch (type) {
      'écrit' => ZoneKind.written,
      'pictos' => ZoneKind.pictos,
      'fun' => ZoneKind.fun,
      _ => ZoneKind.reserve,
    };

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
List<int> _ints(Object? v) => [for (final e in (v as List?) ?? const []) (e as num).toInt()];

class MapRegion {
  final int id;
  final String nom;

  /// Nom anglais (facultatif dans map.json ; à défaut, le nom français).
  final String nomUs;
  final Color color;
  final bool reserve;
  final Offset top; // vue de dessus
  final Offset label; // repère projeté
  final List<int> neighbors;
  final List<int> zoneIds;

  /// Cadre du gros plan dans le repère projeté (x0, y0, x1, y1) ; null pour
  /// les régions de réserve, qui n'ont pas de gros plan.
  final Rect? frame;

  /// La région a une seconde toile, « du soir » (`"soir": true` dans
  /// map.json) : son gros plan change de lumière avec l'heure (voir
  /// IslandLight). Seule l'Île Prime Time en a une (2.2.0).
  final bool dusk;

  const MapRegion({
    required this.id,
    required this.nom,
    required this.nomUs,
    required this.color,
    required this.reserve,
    required this.top,
    required this.label,
    required this.neighbors,
    required this.zoneIds,
    required this.frame,
    this.dusk = false,
  });

  String nameFor(String locale) => locale == 'en' && nomUs.isNotEmpty ? nomUs : nom;

  factory MapRegion.fromJson(Map<String, dynamic> j, {String nomUs = ''}) {
    final c = _ints(j['couleur']);
    final cadre = (j['cadre'] as List?)?.map((e) => (e as num).toDouble()).toList();
    return MapRegion(
      id: (j['id'] as num).toInt(),
      nom: j['nom'] as String? ?? '',
      nomUs: j['nomUs'] as String? ?? nomUs,
      color: c.length >= 3 ? Color.fromARGB(255, c[0], c[1], c[2]) : const Color(0xFF999999),
      reserve: j['reserve'] == true,
      top: Offset(_d(j['x']), _d(j['y'])),
      label: Offset(_d(j['ex']), _d(j['ey'])),
      neighbors: _ints(j['v']),
      zoneIds: _ints(j['zones']),
      frame: cadre != null && cadre.length == 4 ? Rect.fromLTRB(cadre[0], cadre[1], cadre[2], cadre[3]) : null,
      dusk: j['soir'] == true,
    );
  }
}

class MapZone {
  final int id;
  final String nom;
  final String monde;
  final ZoneKind kind;
  final int regionId;
  final Offset top; // vue de dessus
  final Offset label; // repère projeté
  final List<int> neighbors;

  /// Numéro du `GameWorld` (zones écrites), null sinon.
  final int? world;

  /// Moitié du monde (1 : niveaux 1-5, 2 : niveaux 6-10), null sinon.
  final int? half;

  /// Indices 0-9 des énigmes du monde (niveau = indice + 1), vide sinon.
  final List<int> q;

  /// Zones en images (map.json v2) : la liste exacte des films (5 par zone).
  /// Vide : images pas encore prêtes, zone « Bientôt ». Null : champ absent
  /// (map.json v1), répartition automatique (voir assignPictos).
  final List<String>? pictos;

  /// Zone de départ (seule ouverte au tout début) et zone des premières
  /// images (seule ouverte ensuite) : champs "depart" et "premiere".
  final bool depart;
  final bool premiere;

  /// Nom anglais (fichier noms_en.json), vide sinon.
  final String nomUs;

  /// Mini-zone fun : le genre de quiz (« absurde », « betisier »,
  /// « anecdotes »), null pour les autres zones.
  final String? funKind;

  const MapZone({
    required this.id,
    required this.nom,
    required this.monde,
    required this.kind,
    required this.regionId,
    required this.top,
    required this.label,
    required this.neighbors,
    required this.world,
    required this.half,
    required this.q,
    this.pictos,
    this.depart = false,
    this.premiere = false,
    this.nomUs = '',
    this.funKind,
  });

  bool get isWritten => kind == ZoneKind.written;
  bool get isPictos => kind == ZoneKind.pictos;
  bool get isFun => kind == ZoneKind.fun;
  bool get isReserve => kind == ZoneKind.reserve;

  factory MapZone.fromJson(Map<String, dynamic> j, {String nomUs = ''}) => MapZone(
        id: (j['id'] as num).toInt(),
        nom: j['nom'] as String? ?? '',
        monde: j['monde'] as String? ?? '',
        kind: _kindOf(j['type'] as String?),
        regionId: (j['r'] as num).toInt(),
        top: Offset(_d(j['x']), _d(j['y'])),
        label: Offset(_d(j['ex']), _d(j['ey'])),
        neighbors: _ints(j['v']),
        world: (j['m'] as num?)?.toInt(),
        half: (j['h'] as num?)?.toInt(),
        q: _ints(j['q']),
        pictos: (j['pictos'] as List?)?.map((e) => e as String).toList(),
        depart: j['depart'] == true,
        premiere: j['premiere'] == true,
        nomUs: j['nomUs'] as String? ?? nomUs,
        funKind: j['fun'] as String?,
      );
}

class ContinentMap {
  final int version;

  /// Taille du repère projeté (896 × 960).
  final double repereW, repereH;

  /// Inclinaison de la vue en degrés (15).
  final double tilt;

  /// Ordre d'ouverture des régions et étoiles totales requises pour le
  /// k-ième rang de cet ordre.
  final List<int> order;
  final List<int> thresholds;
  final List<MapRegion> regions;
  final List<MapZone> zones;

  /// Nom de la zone de départ (porte du Cœur), facultatif dans map.json.
  final String startZoneName;

  late final Map<int, MapRegion> regionById = {for (final r in regions) r.id: r};
  late final Map<int, MapZone> zoneById = {for (final z in zones) z.id: z};

  ContinentMap({
    required this.version,
    required this.repereW,
    required this.repereH,
    required this.tilt,
    required this.order,
    required this.thresholds,
    required this.regions,
    required this.zones,
    this.startZoneName = 'Blockbusters · 1',
  });

  static const assetPath = 'assets/continent/map.json';

  /// [english] : noms anglais à part (noms_en.json : {"regions": {"id": nom}, "zones": {"id": nom}}),
  /// pour qu'un nouvel export de map.json ne les efface pas.
  factory ContinentMap.fromJson(Map<String, dynamic> j, {Map<String, dynamic>? english}) {
    final enRegions = (english?['regions'] as Map?)?.cast<String, dynamic>() ?? const {};
    final enZones = (english?['zones'] as Map?)?.cast<String, dynamic>() ?? const {};
    final repere = (j['repere'] as List?)?.map((e) => (e as num).toDouble()).toList() ?? const [896.0, 960.0];
    return ContinentMap(
      version: (j['version'] as num?)?.toInt() ?? 1,
      repereW: repere[0],
      repereH: repere[1],
      tilt: _d(j['inclinaison'] ?? 15),
      order: _ints(j['ordre']),
      thresholds: _ints(j['seuils']),
      regions: [
        for (final r in (j['regions'] as List))
          MapRegion.fromJson((r as Map).cast<String, dynamic>(), nomUs: enRegions['${r['id']}'] as String? ?? '')
      ],
      zones: [
        for (final z in (j['zones'] as List))
          MapZone.fromJson((z as Map).cast<String, dynamic>(), nomUs: enZones['${z['id']}'] as String? ?? '')
      ],
    );
  }

  factory ContinentMap.parse(String source, {String? english}) => ContinentMap.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
      english: english == null ? null : jsonDecode(english) as Map<String, dynamic>);

  static const englishAssetPath = 'assets/continent/noms_en.json';

  static Future<ContinentMap> load(AssetBundle bundle) async =>
      ContinentMap.parse(await bundle.loadString(assetPath, cache: false));

  /// Étoiles totales requises pour ouvrir [regionId] (null : hors de l'ordre
  /// d'ouverture, jamais ouverte par les étoiles).
  int? thresholdFor(int regionId) {
    final k = order.indexOf(regionId);
    if (k < 0 || k >= thresholds.length) return null;
    return thresholds[k];
  }

  /// Les zones écrites et pictos (celles qui portent des énigmes).
  Iterable<MapZone> get playableZones => zones.where((z) => !z.isReserve);

  Iterable<MapZone> zonesOf(int regionId) => (regionById[regionId]?.zoneIds ?? const <int>[])
      .map((id) => zoneById[id])
      .whereType<MapZone>();

  /// Zone de départ : champ "depart" de map.json, sinon celle nommée
  /// [startZoneName], sinon la première écrite.
  late final MapZone startZone = zones.where((z) => z.depart).firstOrNull ??
      zones.firstWhere((z) => z.nom == startZoneName, orElse: () => zones.firstWhere((z) => z.isWritten));

  /// Zone des premières images (ouverte seule après la zone de départ) :
  /// champ "premiere", sinon celle nommée « Premières images », sinon aucune.
  late final MapZone? premiereZone =
      zones.where((z) => z.premiere).firstOrNull ?? zones.where((z) => z.nom == 'Premières images').firstOrNull;

  /// Position d'une étiquette (repère projeté) en pixels de l'image du
  /// continent de largeur [imageW].
  Offset onContinent(Offset label, double imageW, double imageH) =>
      Offset(label.dx * imageW / repereW, label.dy * imageH / repereH);

  /// Position d'une étiquette (repère projeté) en pixels du gros plan de la
  /// région [r], de taille [imageW] × [imageH].
  static Offset onRegion(MapRegion r, Offset label, double imageW, double imageH) {
    final f = r.frame!;
    return Offset((label.dx - f.left) / f.width * imageW, (label.dy - f.top) / f.height * imageH);
  }
}

/// Un lieu spécial autour du continent (`assets/continent/iles.json`) :
/// défi du jour, énigme de la semaine, roue, arène, événements, frise...
class MapIsland {
  final String id;
  final String nom;
  final String nomUs;
  final String symbol;

  /// Position en fraction de l'image du continent (0-1).
  final Offset at;

  /// Couleurs du médaillon (dégradé).
  final Color color1, color2;

  const MapIsland({
    required this.id,
    required this.nom,
    required this.nomUs,
    required this.symbol,
    required this.at,
    required this.color1,
    required this.color2,
  });

  String nameFor(String locale) => locale == 'en' && nomUs.isNotEmpty ? nomUs : nom;

  static Color _hex(Object? v, Color fallback) {
    if (v is! String) return fallback;
    final s = v.replaceFirst('#', '');
    final n = int.tryParse(s, radix: 16);
    if (n == null) return fallback;
    return Color(s.length <= 6 ? 0xFF000000 | n : n);
  }

  factory MapIsland.fromJson(Map<String, dynamic> j) => MapIsland(
        id: j['id'] as String,
        nom: j['nom'] as String? ?? '',
        nomUs: j['nomUs'] as String? ?? '',
        symbol: j['sym'] as String? ?? '?',
        at: Offset(_d(j['fx']), _d(j['fy'])),
        color1: _hex(j['c1'], const Color(0xFF2C3F7A)),
        color2: _hex(j['c2'], const Color(0xFF0B1233)),
      );

  static const assetPath = 'assets/continent/iles.json';

  static List<MapIsland> parseList(String source) => [
        for (final e in (jsonDecode(source) as Map<String, dynamic>)['iles'] as List)
          MapIsland.fromJson((e as Map).cast<String, dynamic>())
      ];
}

/// Un grand décor peint dans un gros plan (`assets/continent/decors.json`) :
/// palais, phare, avion, tentes... Les étiquettes et les pastilles de la carte
/// s'en écartent, à tous les niveaux de zoom (jamais d'« autocollant » posé sur
/// un décor). Un fichier à part : map.json reste celui de l'outil de carte.
class MapDecor {
  final int regionId;
  final String name;

  /// Emprise du décor, dans le repère projeté de map.json (`ex`, `ey`).
  final Rect rect;

  const MapDecor({required this.regionId, required this.name, required this.rect});

  /// `x`, `y` : centre ; `rx`, `ry` : demi-largeur et demi-hauteur.
  factory MapDecor.fromJson(Map<String, dynamic> j) => MapDecor(
        regionId: (j['r'] as num).toInt(),
        name: j['nom'] as String? ?? '',
        rect: Rect.fromCenter(
            center: Offset(_d(j['x']), _d(j['y'])), width: 2 * _d(j['rx']), height: 2 * _d(j['ry'])),
      );

  static const assetPath = 'assets/continent/decors.json';

  static List<MapDecor> parseList(String source) => [
        for (final e in (jsonDecode(source) as Map<String, dynamic>)['decors'] as List)
          MapDecor.fromJson((e as Map).cast<String, dynamic>())
      ];
}

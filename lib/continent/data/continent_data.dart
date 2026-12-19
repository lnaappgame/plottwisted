import 'dart:async';
import 'dart:math' show min;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show AssetBundle;

import '../../data/puzzles_data.dart';
import '../../models/puzzle.dart';
import '../logic/continent_rules.dart';
import '../naming.dart';
import '../logic/map_progress.dart';
import '../logic/red_name_bonus.dart';
import 'continent_map.dart';
import 'fun_quiz.dart';
import 'id_mask.dart';
import 'pictos.dart';

/// Une énigme d'une zone : écrite (un niveau d'un monde de la v1) ou en pictos.
sealed class ZoneRiddle {
  /// Position dans la zone (0-4).
  final int index;
  const ZoneRiddle(this.index);

  /// Clé de progression (voir MapProgress).
  String get key;
}

class WrittenRiddle extends ZoneRiddle {
  final GameWorld gameWorld;
  final int level; // 1-10
  const WrittenRiddle(super.index, this.gameWorld, this.level);

  int get world => gameWorld.number;
  Puzzle get puzzle => gameWorld.puzzles[level - 1];

  @override
  String get key => writtenKey(world, level);

  static String writtenKey(int world, int level) => '$world-$level';
}

class PictoZoneRiddle extends ZoneRiddle {
  final PictoRiddle picto;
  const PictoZoneRiddle(super.index, this.picto);

  @override
  String get key => picto.key;
}

/// Nombre de cases (de questions à trouver) d'une mini-zone fun.
const int kFunSlots = 5;

/// Une case d'une mini-zone fun (Projet 1B). Les 5 cases sont stables (la
/// progression les retient, 1 ★ chacune) ; chacune prend sa question dans la
/// réserve de la zone, et une question ratée cède sa place à la suivante de
/// la réserve (voir MapProgress.funTurnOf) : on ne rejoue jamais une question
/// dont on a déjà vu la réponse en éliminant.
class FunZoneRiddle extends ZoneRiddle {
  final int zoneId;
  final List<FunQuestion> pool;
  const FunZoneRiddle(super.index, this.zoneId, this.pool);

  @override
  String get key => 'fun:$zoneId:$index';

  /// Question de la case après [turn] questions ratées.
  FunQuestion questionAt(int turn) => pool[(index + kFunSlots * turn) % pool.length];
}

/// Tout ce que le Continent lit dans ses fichiers : la carte, les îles, les
/// pictos (et leur répartition dans les zones pictos), les énigmes de chaque
/// zone. Chargé une fois au démarrage (quelques dizaines de Ko de JSON).
class ContinentData {
  final ContinentMap map;
  final List<MapIsland> islands;
  final List<PictoRiddle> pictos;
  final Map<int, List<PictoRiddle>> pictosByZone;

  /// Questions des mini-zones fun (vide : les mini-zones restent « Bientôt »).
  final FunQuiz fun;

  /// Grands décors des gros plans, que les étiquettes laissent visibles.
  final List<MapDecor> decors;
  final Map<int, List<ZoneRiddle>> _riddles = {};

  ContinentData(
      {required this.map,
      required this.islands,
      required this.pictos,
      this.fun = FunQuiz.empty,
      this.decors = const []})
      : pictosByZone = _pictosByZone(map, pictos) {
    for (final z in map.zones) {
      _riddles[z.id] = _buildRiddles(z);
    }
  }

  /// map.json v2 : chaque zone en images donne la liste exacte de ses films
  /// (liste vide = images pas encore prêtes). Sinon (v1), répartition stable
  /// dans l'ordre de pictos.json (voir assignPictos).
  static Map<int, List<PictoRiddle>> _pictosByZone(ContinentMap map, List<PictoRiddle> pictos) {
    final zones = map.zones.where((z) => z.isPictos).toList();
    if (zones.every((z) => z.pictos == null)) return assignPictos(zones.map((z) => z.id), pictos);
    final byFilm = {for (final p in pictos) p.film: p};
    return {
      for (final z in zones) z.id: [for (final f in z.pictos ?? const <String>[]) if (byFilm[f] case final p?) p]
    };
  }

  /// Réserve de questions de chaque mini-zone fun : les questions d'un genre
  /// sont distribuées une à une entre les zones de ce genre, dans l'ordre
  /// d'ouverture des régions (jamais deux fois la même question sur la carte).
  /// Seules les questions en français comptent pour l'instant (version de test
  /// en français, décision de PT prime du 30/11).
  late final Map<int, List<FunQuestion>> funPools = () {
    final out = <int, List<FunQuestion>>{};
    int rank(MapZone z) {
      final k = map.order.indexOf(z.regionId);
      return k < 0 ? 1 << 20 : k;
    }

    final byKind = <String, List<MapZone>>{};
    for (final z in map.zones.where((z) => z.isFun && z.funKind != null)) {
      byKind.putIfAbsent(z.funKind!, () => []).add(z);
    }
    for (final e in byKind.entries) {
      final zones = e.value..sort((a, b) => rank(a).compareTo(rank(b)));
      final questions = fun.of(e.key).where((q) => q.hasLang('fr')).toList();
      for (var j = 0; j < zones.length; j++) {
        out[zones[j].id] = [for (var i = j; i < questions.length; i += zones.length) questions[i]];
      }
    }
    return out;
  }();

  /// Zone en images dont les images ne sont pas encore prêtes, ou mini-zone
  /// fun sans contenu : « Bientôt ».
  bool isComingSoon(MapZone z) => (z.isPictos || z.isFun) && riddlesOf(z.id).isEmpty;

  /// Les énigmes écrites présentes dans une zone de la carte. Les autres (en
  /// réserve pour plus tard) ne doivent apparaître nulle part, pas même comme
  /// mauvaise réponse du bonus « nom rouge ».
  late final List<Puzzle> activePuzzles = [
    for (final list in _riddles.values)
      for (final r in list)
        if (r is WrittenRiddle) r.puzzle
  ];

  final Map<String, List<String>> _filmPools = {};

  /// Films proposés comme mauvaises réponses du bonus « nom rouge ».
  List<String> filmPool(String locale) =>
      _filmPools.putIfAbsent(locale, () => RedNameBonus.filmPoolFrom(activePuzzles, locale));

  List<ZoneRiddle> _buildRiddles(MapZone z) {
    switch (z.kind) {
      case ZoneKind.reserve:
        return const [];
      case ZoneKind.fun:
        // Mini-zone fun : 5 cases, ou « Bientôt » tant que son genre n'a pas
        // de questions.
        final pool = funPools[z.id] ?? const <FunQuestion>[];
        return [for (var i = 0; i < min(kFunSlots, pool.length); i++) FunZoneRiddle(i, z.id, pool)];
      case ZoneKind.pictos:
        final list = pictosByZone[z.id] ?? const [];
        return [for (var i = 0; i < list.length; i++) PictoZoneRiddle(i, list[i])];
      case ZoneKind.written:
        final w = kWorlds.where((g) => g.number == z.world).firstOrNull;
        if (w == null) return const [];
        return [
          for (final q in z.q)
            if (q >= 0 && q < w.puzzles.length) WrittenRiddle(z.q.indexOf(q), w, q + 1)
        ];
    }
  }

  List<ZoneRiddle> riddlesOf(int zoneId) => _riddles[zoneId] ?? const [];

  late final Map<int, List<String>> riddleKeys = {
    for (final e in _riddles.entries)
      if (e.value.isNotEmpty) e.key: [for (final r in e.value) r.key]
  };

  /// Mini-zone fun dont les questions n'existent pas toutes dans [locale] :
  /// masquée sur la carte de cette langue (ni étiquette, ni étoiles, ni
  /// toucher ; sortie 2.0.0, B4). Au 05/12 : en anglais, les Titres absurdes
  /// (français seulement) et les Anecdotes (pas encore écrites) sont masqués,
  /// le Bêtisier (écrit dans les deux langues) reste. Une mini-zone fun reste
  /// un passage entre ses voisines (voir ContinentRules), jouée ou non.
  bool funHiddenIn(MapZone z, String locale) {
    if (!z.isFun || locale == 'fr') return false;
    final pool = funPools[z.id] ?? const <FunQuestion>[];
    return pool.isEmpty || !pool.every((q) => q.hasLang(locale));
  }

  final Map<String, Map<int, List<String>>> _riddleKeysByLocale = {};

  /// [riddleKeys] sans les zones masquées dans [locale] : les étoiles, les
  /// totaux et les régions terminées de la carte de cette langue.
  Map<int, List<String>> riddleKeysFor(String locale) => locale == 'fr'
      ? riddleKeys
      : _riddleKeysByLocale.putIfAbsent(
          locale,
          () => {
                for (final e in riddleKeys.entries)
                  if (!funHiddenIn(map.zoneById[e.key]!, locale)) e.key: e.value
              });

  static final RegExp _numbered = RegExp(r'·\s*(\d+)\s*$');

  /// Nom affiché d'une zone :
  /// - zone écrite : le monde de la v1 dans la langue du joueur + sa moitié
  ///   (« Remake · 1 ») ;
  /// - zone en images numérotée (« Storyboard · 2 » dans map.json) : le nom
  ///   commun [kStoryboardName] + son numéro, pour qu'il change d'une ligne ;
  /// - sinon (« Premières images ») : le nom de map.json, ou son nom anglais.
  String zoneName(MapZone z, String locale) {
    if (z.isWritten) {
      final w = kWorlds.where((g) => g.number == z.world).firstOrNull;
      if (w != null) return '${w.categoryLabelFor(locale)} · ${z.half ?? 1}';
    }
    if (z.isPictos) {
      final n = _numbered.firstMatch(z.nom)?.group(1);
      if (n != null) return '$kStoryboardName · $n';
    }
    return locale == 'en' && z.nomUs.isNotEmpty ? z.nomUs : z.nom;
  }

  static Future<ContinentData> load(AssetBundle bundle) async {
    final results = await Future.wait([
      bundle.loadString(ContinentMap.assetPath, cache: false),
      bundle.loadString(MapIsland.assetPath, cache: false),
      bundle.loadString(PictoRiddle.listAssetPath, cache: false),
    ]);
    String? english;
    try {
      english = await bundle.loadString(ContinentMap.englishAssetPath, cache: false);
    } catch (_) {
      // Facultatif : à défaut, noms français.
    }
    String? traps;
    try {
      traps = await bundle.loadString(PictoRiddle.trapsAssetPath, cache: false);
    } catch (_) {
      // Facultatif : à défaut, pièges de secours (voir PictoRiddle.attachTraps).
    }
    var fun = FunQuiz.empty;
    try {
      fun = await FunQuiz.load(bundle);
    } catch (_) {
      // Facultatif : à défaut, les mini-zones fun restent « Bientôt ».
    }
    var decors = const <MapDecor>[];
    try {
      decors = MapDecor.parseList(await bundle.loadString(MapDecor.assetPath, cache: false));
    } catch (_) {
      // Facultatif : à défaut, les étiquettes ne s'écartent que les unes des autres.
    }
    return ContinentData(
      map: ContinentMap.parse(results[0], english: english),
      islands: MapIsland.parseList(results[1]),
      pictos: PictoRiddle.attachTraps(PictoRiddle.parseList(results[2]), traps),
      fun: fun,
      decors: decors,
    );
  }
}

/// Le Continent en jeu : ses données + la progression du joueur, et les
/// règles recalculées quand la progression change.
class ContinentGame {
  final MapProgress progress;
  ContinentData? _data;
  Future<ContinentData>? _loading;

  ContinentGame(this.progress, {ContinentData? data}) : _data = data;

  /// Messages à montrer quand la carte redevient visible (zone conquise,
  /// région débloquée), ajoutés pendant une partie.
  final List<MapEventMessage> pendingEvents = [];

  /// Zone tout juste conquise : le gros plan la fait briller à son retour.
  int? justConquered;

  /// Régions terminées à 100 % à fêter au retour sur le continent, avec le
  /// libellé de leur récompense.
  final List<({int regionId, String reward})> regionCelebrations = [];

  // ─── Outils de test (version interne seulement) ───
  // Les étoiles qu'ils donnent ne comptent pas pour la pub forcée.

  /// Marque trouvées toutes les énigmes des zones jouables de la région de la
  /// zone conseillée, sauf la dernière de cette zone (la dernière se joue en
  /// vrai, pour voir la fin de région).
  int debugAlmostCompleteRegion() {
    final z = rules.recommendedZone(lastZoneId: progress.lastZoneId);
    if (z == null) return 0;
    final ads = progress.riddlesSinceAd;
    final keep = data.riddlesOf(z.id).lastWhere((r) => progress.statusOf(r.key) != RiddleStatus.found);
    var n = 0;
    for (final other in data.map.zonesOf(z.regionId)) {
      for (final r in data.riddlesOf(other.id)) {
        if (identical(r, keep)) continue;
        if (progress.statusOf(r.key) == RiddleStatus.found) continue;
        record(other, r, RiddleStatus.found);
        n++;
      }
    }
    progress.riddlesSinceAd = ads;
    progress.setLastZone(z.id);
    return n;
  }

  /// Marque trouvées toutes les énigmes de la zone conseillée sauf une ;
  /// renvoie le nombre d'énigmes marquées.
  int debugAlmostConquer() {
    final z = rules.recommendedZone(lastZoneId: progress.lastZoneId);
    if (z == null) return 0;
    final ads = progress.riddlesSinceAd;
    final todo = data.riddlesOf(z.id).where((r) => progress.statusOf(r.key) != RiddleStatus.found).toList();
    var n = 0;
    for (final r in todo.take(todo.length - 1)) {
      record(z, r, RiddleStatus.found);
      n++;
    }
    progress.riddlesSinceAd = ads;
    progress.setLastZone(z.id);
    return n;
  }

  /// Marque trouvées [count] énigmes des zones ouvertes autres que la zone
  /// conseillée (pour approcher le seuil d'une région). Jamais la dernière
  /// énigme d'une zone : la conquête se joue en vrai.
  int debugAddStars(int count) {
    final keep = rules.recommendedZone(lastZoneId: progress.lastZoneId)?.id;
    final last = progress.lastZoneId;
    final ads = progress.riddlesSinceAd;
    var n = 0;
    // Zones des régions déjà ouvertes seulement (toucher une zone d'une région
    // fermée l'ouvrirait, et fausserait le test du seuil d'étoiles).
    final ids = [
      for (final z in data.map.zones)
        if (!z.isReserve && rules.regionOpen(z.regionId) && data.riddlesOf(z.id).isNotEmpty) z.id
    ]..sort();
    for (final id in ids) {
      if (n >= count) break;
      if (id == keep) continue;
      final z = data.map.zoneById[id]!;
      for (final r in data.riddlesOf(id)) {
        if (n >= count) break;
        if (progress.statusOf(r.key) == RiddleStatus.found) continue;
        final left = data.riddlesOf(id).where((x) => progress.statusOf(x.key) != RiddleStatus.found).length;
        if (left <= 1) break;
        record(z, r, RiddleStatus.found);
        n++;
      }
    }
    if (last != null) progress.setLastZone(last);
    progress.riddlesSinceAd = ads;
    return n;
  }

  ContinentData get data => _data!;
  bool get isLoaded => _data != null;

  Future<ContinentData> ensureLoaded(AssetBundle bundle) {
    if (_data != null) return Future.value(_data);
    return _loading ??= ContinentData.load(bundle).then((d) => _data = d);
  }

  ContinentRules? _rules;
  int _rulesRevision = -1;

  /// Langue du contenu de la carte (réglage du jeu) : les mini-zones fun sans
  /// question dans cette langue sont masquées (voir ContinentData.funHiddenIn).
  String get locale => _locale;
  String _locale = 'fr';
  set locale(String value) {
    if (value == _locale) return;
    _locale = value;
    _rules = null;
  }

  /// La zone est masquée sur la carte de la langue du jeu.
  bool hidden(MapZone z) => data.funHiddenIn(z, _locale);

  ContinentRules get rules {
    if (_rules == null || _rulesRevision != progress.revision) {
      _rules = ContinentRules(
        map: data.map,
        riddleKeys: data.riddleKeysFor(_locale),
        statusOf: progress.statusOf,
        openAll: progress.openAll,
        liftStartOrder: progress.v1Solved > 0,
      );
      _rulesRevision = progress.revision;
    }
    return _rules!;
  }

  /// Enregistre le résultat d'une énigme et note ce qui vient de s'ouvrir
  /// (zones et régions « nouvelles »).
  RecordEffect record(MapZone zone, ZoneRiddle riddle, int status, {int? attempts}) {
    final before = rules;
    progress.setStatus(riddle.key, status, attempts: attempts);
    progress.setLastZone(zone.id);
    final after = rules;
    final effect = RecordEffect.diff(before, after, zone.id);
    progress.markZonesNew(effect.newZones);
    progress.markRegionsNew(effect.newRegions);
    return effect;
  }

  /// Prochaine énigme non trouvée de la zone après [fromIndex] (en boucle),
  /// ou null si toutes sont trouvées.
  ZoneRiddle? nextUnsolved(int zoneId, {int fromIndex = -1}) {
    final list = data.riddlesOf(zoneId);
    for (var k = 1; k <= list.length; k++) {
      final r = list[(fromIndex + k) % list.length];
      if (progress.statusOf(r.key) != RiddleStatus.found) return r;
    }
    return null;
  }
}

/// Cache des images et masques de la carte (décodés une seule fois). Les
/// gros plans de région pèsent ~19 Mo décodés : on n'en garde que deux.
class MapAssets {
  MapAssets._();

  static final Map<String, Future<IdMask>> _masks = {};
  static final Map<String, Future<ui.Image>> _images = {};
  static final List<String> _imageOrder = [];

  static Future<IdMask> mask(AssetBundle bundle, String asset) => _masks.putIfAbsent(asset, () async {
        final bytes = await bundle.load(asset);
        return IdMask.fromPng(Uint8List.sublistView(bytes));
      });

  static Future<ui.Image> image(AssetBundle bundle, String asset) {
    _imageOrder
      ..remove(asset)
      ..add(asset);
    // Le continent reste toujours en mémoire ; des gros plans, seuls les deux
    // derniers. Pas de dispose() : un écran peut encore peindre une image
    // sortie du cache, elle sera libérée quand plus personne ne la tient.
    while (_imageOrder.where((a) => a != continentImage).length > 2) {
      final old = _imageOrder.firstWhere((a) => a != continentImage);
      _imageOrder.remove(old);
      _images.remove(old);
    }
    return _images.putIfAbsent(asset, () async {
      final bytes = await bundle.load(asset);
      final codec = await ui.instantiateImageCodec(Uint8List.sublistView(bytes));
      final frame = await codec.getNextFrame();
      return frame.image;
    });
  }

  static const String continentImage = 'assets/continent/continent.webp';
  static const String continentMask = 'assets/continent/continent_ids.png';
  static String regionImage(int id) => 'assets/continent/r$id.webp';

  /// Toile du soir d'une région qui en a une (MapRegion.dusk) : même cadre,
  /// même masque que la toile du jour.
  static String regionDuskImage(int id) => 'assets/continent/r${id}_soir.webp';
  static String regionMask(int id) => 'assets/continent/r${id}_ids.png';
}

/// Un message de la carte (zone conquise, région débloquée...).
class MapEventMessage {
  final String icon;
  final String title;
  final String body;
  const MapEventMessage({required this.icon, required this.title, required this.body});
}

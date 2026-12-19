import 'dart:ui' as ui;

import 'package:flutter/services.dart' show AssetBundle;

import '../data/continent_data.dart';
import '../data/continent_map.dart';
import '../data/id_mask.dart';
import '../logic/continent_rules.dart';
import 'map_overlay.dart';
import 'map_view.dart';

/// Image + masque d'une carte (continent entier, ou gros plan d'une région
/// posé sur son cadre) et son calque d'état, recalculé seulement quand un
/// état de zone change. Tout est exprimé dans le repère de la carte
/// (repère projeté de map.json) : [rect] est le rectangle couvert.
class MapLayers {
  final String imageAsset;
  final String maskAsset;
  final bool continent;
  final ui.Rect rect;

  /// Toile du soir du gros plan (null pour toutes les régions sauf celles qui
  /// en ont une, voir MapRegion.dusk). Chargée seulement quand il fait soir.
  final String? duskAsset;

  MapLayers(
      {required this.imageAsset,
      required this.maskAsset,
      required this.continent,
      required this.rect,
      this.duskAsset});

  factory MapLayers.continentOf(ContinentMap map) => MapLayers(
        imageAsset: MapAssets.continentImage,
        maskAsset: MapAssets.continentMask,
        continent: true,
        rect: ui.Rect.fromLTWH(0, 0, map.repereW, map.repereH),
      );

  factory MapLayers.regionOf(MapRegion r) => MapLayers(
        imageAsset: MapAssets.regionImage(r.id),
        maskAsset: MapAssets.regionMask(r.id),
        continent: false,
        rect: r.frame!,
        duskAsset: r.dusk ? MapAssets.regionDuskImage(r.id) : null,
      );

  ui.Image? image;
  ui.Image? dusk;
  IdMask? mask;
  ui.Image? overlay;
  String? _signature;
  String? _pending;

  // Calques déjà calculés (par masque) : le continent est le même sur la carte
  // et sous les gros plans, inutile de le recalculer en changeant d'écran.
  static final Map<String, (String, ui.Image)> _cache = {};

  bool get ready => image != null && mask != null;

  Future<void> load(AssetBundle bundle) async {
    final results = await Future.wait([
      MapAssets.image(bundle, imageAsset),
      MapAssets.mask(bundle, maskAsset),
    ]);
    image = results[0] as ui.Image;
    mask = results[1] as IdMask;
  }

  /// Charge la toile du soir si la région en a une (une seule fois).
  Future<void> loadDusk(AssetBundle bundle) async {
    final asset = duskAsset;
    if (asset == null || dusk != null) return;
    dusk = await MapAssets.image(bundle, asset);
  }

  /// Recalcule le calque si nécessaire ; vrai s'il a changé.
  Future<bool> refresh(ContinentMap map, ContinentRules rules, Set<int> fresh) async {
    final m = mask;
    if (m == null) return false;
    final tables = OverlayTables.from(map, rules, fresh);
    final sig = tables.signature;
    if (sig == _signature || sig == _pending) return false;
    final cached = _cache[maskAsset];
    if (cached != null && cached.$1 == sig) {
      _signature = sig;
      overlay = cached.$2;
      return true;
    }
    _pending = sig;
    final img = await buildOverlayImage(m, tables, continent: continent);
    if (_pending != sig) return false; // un calcul plus récent est parti entre-temps
    _pending = null;
    _signature = sig;
    overlay = img;
    _cache[maskAsset] = (sig, img);
    return true;
  }

  /// La couche à peindre (null tant que l'image n'est pas chargée).
  /// [duskOpacity] : part de la toile du soir par-dessus celle du jour (0 à 1),
  /// sans effet tant que la toile du soir n'est pas chargée.
  MapLayer? layer({bool feather = false, double duskOpacity = 0}) {
    final img = image;
    if (img == null) return null;
    final night = duskOpacity > 0 ? dusk : null;
    return MapLayer(
        image: img,
        overlay: overlay,
        rect: rect,
        feather: feather,
        dusk: night,
        duskOpacity: night == null ? 0 : duskOpacity.clamp(0.0, 1.0));
  }

  /// Id de zone sous un point de la carte (0 = mer ou hors du rectangle).
  int zoneAt(ui.Offset point) {
    final m = mask;
    if (m == null || !rect.contains(point)) return 0;
    return m.idAtFraction((point.dx - rect.left) / rect.width, (point.dy - rect.top) / rect.height);
  }
}

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show kIsWeb;

import '../data/continent_map.dart';
import '../data/id_mask.dart';
import '../logic/continent_rules.dart';

/// Codes d'état peints au pixel (mêmes valeurs que le prototype web).
abstract final class PaintState {
  static const sea = 0;
  static const reserve = 1; // brume blanche
  static const open = 2; // léger voile chaud
  static const conquered = 3; // teinte de la région
  static const locked = 4; // voile plus léger (région ouverte)
  static const fresh = 5; // nouvelle : liseré doré épais
  static const regionLocked = 6; // voile sombre

  static int of(ZoneState s) => switch (s) {
        ZoneState.reserve => reserve,
        ZoneState.regionLocked => regionLocked,
        ZoneState.locked || ZoneState.soon => locked,
        ZoneState.open => open,
        ZoneState.fresh => fresh,
        ZoneState.conquered => conquered,
      };
}

/// Tables d'état de la carte (une entrée par id de zone, 0-255).
class OverlayTables {
  final Uint8List state = Uint8List(256);
  final Uint8List color = Uint8List(256 * 3);
  final Int16List region = Int16List(256)..fillRange(0, 256, -1);

  OverlayTables.from(ContinentMap map, ContinentRules rules, Set<int> fresh) {
    for (final z in map.zones) {
      if (z.id < 0 || z.id > 255) continue;
      state[z.id] = PaintState.of(rules.stateOf(z.id, fresh: fresh));
      // Région terminée à 100 % : peinte en or.
      final c = !z.isReserve && rules.regionComplete(z.regionId)
          ? const Color(0xFFE2B33C)
          : map.regionById[z.regionId]?.color;
      if (c != null) {
        color[z.id * 3] = (c.r * 255).round();
        color[z.id * 3 + 1] = (c.g * 255).round();
        color[z.id * 3 + 2] = (c.b * 255).round();
      }
      region[z.id] = z.regionId;
    }
  }

  /// Signature (pour ne recalculer le calque que si un état a changé).
  String get signature => '${String.fromCharCodes(state)}|${String.fromCharCodes(color)}';
}

/// Les deux couches calculées au pixel : la brume (floutée ensuite) et le
/// calque net (teintes + frontières).
typedef OverlayBuffers = ({Uint8List brume, Uint8List sharp});

/// Calcul pur (exécuté dans un isolat) des couches de la carte, d'après le
/// masque et les tables d'état. [continent] : vue d'ensemble (frontières plus
/// fines, voiles plus légers) ou gros plan d'une région.
OverlayBuffers computeOverlay(
    Uint8List ids, int w, int h, Uint8List state, Uint8List color, Int16List region, bool continent) {
  final brume = Uint8List(w * h * 4);
  final sharp = Uint8List(w * h * 4);
  void put(Uint8List b, int p, int r, int g, int bl, int a) {
    b[p] = r;
    b[p + 1] = g;
    b[p + 2] = bl;
    b[p + 3] = a;
  }

  // Couleur « source sur destination » (non prémultipliée).
  void over(Uint8List b, int p, int r, int g, int bl, int a) {
    final da = b[p + 3];
    if (da == 0 || a == 255) {
      put(b, p, r, g, bl, a);
      return;
    }
    final sa = a / 255, dA = da / 255;
    final outA = sa + dA * (1 - sa);
    int mix(int s, int d) => ((s * sa + d * dA * (1 - sa)) / outA).round();
    put(b, p, mix(r, b[p]), mix(g, b[p + 1]), mix(bl, b[p + 2]), (outA * 255).round());
  }

  for (var i = 0; i < w * h; i++) {
    final id = ids[i];
    if (id == 0) continue;
    final p = i * 4;
    switch (state[id]) {
      case PaintState.reserve:
        put(brume, p, 236, 240, 246, 215);
      case PaintState.regionLocked:
        put(brume, p, 16, 12, 10, 150);
      case PaintState.locked:
        put(brume, p, 16, 12, 10, continent ? 110 : 140);
      case PaintState.conquered:
        put(sharp, p, color[id * 3], color[id * 3 + 1], color[id * 3 + 2], 120);
      case PaintState.open:
      case PaintState.fresh:
        put(sharp, p, 255, 236, 180, 22);
    }
  }

  // Frontières : zones en trait clair fin, régions en trait sombre plus
  // épais, liseré doré épais autour des terres nouvellement ouvertes.
  final ep = continent ? 2 : 3;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      final id = ids[i];
      if (id == 0) continue;
      var zb = false, rb = false, nb = false;
      final rid = region[id];
      for (var k = 1; k <= ep; k++) {
        for (var d = 0; d < 4; d++) {
          final v = switch (d) {
            0 => x - k >= 0 ? ids[i - k] : id,
            1 => y - k >= 0 ? ids[i - w * k] : id,
            2 => x + k < w ? ids[i + k] : id,
            _ => y + k < h ? ids[i + w * k] : id,
          };
          if (v != id && v != 0) {
            if (k == 1) zb = true;
            if (region[v] != rid) rb = true;
          }
        }
      }
      final st = state[id];
      if (st == PaintState.fresh) {
        const k2 = 4;
        nb = (x - k2 >= 0 && ids[i - k2] != id) ||
            (y - k2 >= 0 && ids[i - w * k2] != id) ||
            (x + k2 < w && ids[i + k2] != id) ||
            (y + k2 < h && ids[i + w * k2] != id) ||
            (x - 1 >= 0 && ids[i - 1] != id) ||
            (y - 1 >= 0 && ids[i - w] != id);
      }
      final p = i * 4;
      if (nb) {
        over(sharp, p, 255, 214, 120, 255);
      } else if (rb) {
        over(sharp, p, 40, 28, 18, st == PaintState.reserve ? 90 : (st == PaintState.regionLocked ? 140 : 200));
      } else if (zb && st == PaintState.open) {
        over(sharp, p, 240, 200, 110, 230);
      } else if (zb && (!continent || st >= PaintState.open)) {
        over(sharp, p, 255, 255, 255,
            st == PaintState.reserve || st == PaintState.regionLocked ? 40 : (continent ? 90 : 150));
      }
    }
  }
  // decodeImageFromPixels attend des couleurs prémultipliées par l'alpha.
  _premultiply(brume);
  _premultiply(sharp);
  return (brume: brume, sharp: sharp);
}

void _premultiply(Uint8List b) {
  for (var p = 0; p < b.length; p += 4) {
    final a = b[p + 3];
    if (a == 255) continue;
    if (a == 0) {
      b[p] = 0;
      b[p + 1] = 0;
      b[p + 2] = 0;
      continue;
    }
    b[p] = (b[p] * a + 127) ~/ 255;
    b[p + 1] = (b[p + 1] * a + 127) ~/ 255;
    b[p + 2] = (b[p + 2] * a + 127) ~/ 255;
  }
}

Future<ui.Image> _decode(Uint8List rgba, int w, int h) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}

/// Calque d'état de la carte, à la résolution du masque : brume floutée +
/// teintes et frontières nettes, réunies en une seule image.
Future<ui.Image> buildOverlayImage(IdMask mask, OverlayTables tables, {required bool continent}) async {
  final ids = mask.ids, w = mask.width, h = mask.height;
  final state = tables.state, color = tables.color, region = tables.region;
  // Pas d'isolat dans un navigateur (version web de test) : le calcul se fait
  // sur place, ce qui reste rapide à la résolution du masque.
  final buffers = kIsWeb
      ? computeOverlay(ids, w, h, state, color, region, continent)
      : await Isolate.run(() => computeOverlay(ids, w, h, state, color, region, continent));
  final brume = await _decode(buffers.brume, w, h);
  final sharp = await _decode(buffers.sharp, w, h);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final sigma = continent ? 3.0 : 4.0;
  canvas.drawImage(brume, ui.Offset.zero, ui.Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma));
  canvas.drawImage(sharp, ui.Offset.zero, ui.Paint());
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  brume.dispose();
  sharp.dispose();
  return image;
}

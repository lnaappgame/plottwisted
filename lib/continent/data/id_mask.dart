import 'dart:typed_data';

// ZLib du paquet archive : celui du système sur Android et iOS, en Dart pur sur
// le web (dart:io n'existe pas dans le navigateur ; version web de test, 1B).
import 'package:archive/archive.dart' show ZLibDecoder;

/// Masque d'identifiants d'une carte : un octet par pixel, valeur = id de
/// zone (0 = mer). Décodé UNE fois depuis le PNG 8 bits exporté par l'outil
/// de carte, en Dart pur (pas de passage par le décodeur d'images du moteur,
/// qui pourrait appliquer une correction de couleur et fausser les ids).
class IdMask {
  final int width;
  final int height;
  final Uint8List ids;

  const IdMask(this.width, this.height, this.ids);

  /// Id de zone au pixel (x, y) du masque, 0 hors du masque.
  int idAt(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) return 0;
    return ids[y * width + x];
  }

  /// Id de zone au point [fx], [fy] exprimé en fraction (0-1) du masque.
  int idAtFraction(double fx, double fy) => idAt((fx * width).floor(), (fy * height).floor());

  /// Décode un PNG non entrelacé de profondeur 8 bits (niveaux de gris, avec
  /// ou sans alpha, RVB ou RVBA : on garde le premier canal).
  factory IdMask.fromPng(Uint8List png) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    for (var i = 0; i < 8; i++) {
      if (png[i] != signature[i]) throw const FormatException('Masque : pas un PNG');
    }
    final bd = ByteData.sublistView(png);
    var pos = 8;
    int width = 0, height = 0, bitDepth = 0, colorType = 0, interlace = 0;
    final idat = BytesBuilder(copy: false);
    while (pos + 8 <= png.length) {
      final len = bd.getUint32(pos);
      final type = String.fromCharCodes(png.sublist(pos + 4, pos + 8));
      final data = Uint8List.sublistView(png, pos + 8, pos + 8 + len);
      if (type == 'IHDR') {
        width = bd.getUint32(pos + 8);
        height = bd.getUint32(pos + 12);
        bitDepth = png[pos + 16];
        colorType = png[pos + 17];
        interlace = png[pos + 20];
      } else if (type == 'IDAT') {
        idat.add(data);
      } else if (type == 'IEND') {
        break;
      }
      pos += 12 + len;
    }
    if (bitDepth != 8 || interlace != 0) {
      throw FormatException('Masque : PNG non pris en charge (profondeur $bitDepth, entrelacement $interlace)');
    }
    final channels = switch (colorType) {
      0 => 1, // niveaux de gris
      4 => 2, // gris + alpha
      2 => 3, // RVB
      6 => 4, // RVBA
      _ => throw FormatException('Masque : type de couleur $colorType non pris en charge'),
    };
    final raw = const ZLibDecoder().decodeBytes(idat.takeBytes());
    final stride = width * channels;
    if (raw.length < height * (stride + 1)) throw const FormatException('Masque : données tronquées');
    final out = Uint8List(width * height);
    var prev = Uint8List(stride);
    var cur = Uint8List(stride);
    var src = 0;
    for (var y = 0; y < height; y++) {
      final filter = raw[src++];
      for (var i = 0; i < stride; i++) {
        final x = raw[src++];
        final a = i >= channels ? cur[i - channels] : 0;
        final b = prev[i];
        final c = i >= channels ? prev[i - channels] : 0;
        int v;
        switch (filter) {
          case 0:
            v = x;
          case 1:
            v = x + a;
          case 2:
            v = x + b;
          case 3:
            v = x + ((a + b) >> 1);
          case 4:
            final p = a + b - c;
            final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
            v = x + ((pa <= pb && pa <= pc) ? a : (pb <= pc ? b : c));
          default:
            throw FormatException('Masque : filtre PNG $filter inconnu');
        }
        cur[i] = v & 0xFF;
      }
      final row = y * width;
      for (var xPix = 0; xPix < width; xPix++) {
        out[row + xPix] = cur[xPix * channels];
      }
      final t = prev;
      prev = cur;
      cur = t;
    }
    return IdMask(width, height, out);
  }
}

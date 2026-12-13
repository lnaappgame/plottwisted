import 'dart:convert';
import 'dart:math';

/// Nombre de pièges d'un Storyboard : le QCM propose le bon titre et 3 pièges.
const int kPictoTraps = 3;

/// Un Storyboard (`assets/pictos/pictos.json`) : une image composée
/// (histoire en 4 cases, équation, ombres...) dont il faut trouver le titre
/// parmi 4 réponses (QCM) : le bon titre et 3 pièges (`pieges.json`).
class PictoRiddle {
  final String film; // identifiant stable (nom du fichier image sans extension)
  final String pid;

  /// Format : 'H4' histoire en 4 cases, 'EQ' équation A + B = ?, 'OC'
  /// ombres chinoises, 'AA'...
  final String format;
  final String titre;
  final String titreUs;

  /// Description des cases : sert d'indice (joker Indice) et de légende à la
  /// révélation.
  final String texte;

  /// La même description en anglais (US), affichée quand l'appli est en anglais.
  final String texteUs;
  final String image;

  /// Les 3 pièges du QCM : de vrais films ou séries, sous leur titre officiel
  /// en France ([traps]) et aux États-Unis ([trapsUs]). Voir [attachTraps].
  final List<String> traps;
  final List<String> trapsUs;

  const PictoRiddle({
    required this.film,
    required this.pid,
    required this.format,
    required this.titre,
    required this.titreUs,
    required this.texte,
    this.texteUs = '',
    required this.image,
    this.traps = const [],
    this.trapsUs = const [],
  });

  String get assetPath => 'assets/pictos/$image';
  String titleFor(String locale) => locale == 'en' && titreUs.isNotEmpty ? titreUs : titre;
  String texteFor(String locale) => locale == 'en' && texteUs.isNotEmpty ? texteUs : texte;
  List<String> trapsFor(String locale) => locale == 'en' && trapsUs.length >= kPictoTraps ? trapsUs : traps;

  /// Clé de progression (voir MapProgress).
  String get key => 'picto:$film';

  /// Les réponses du QCM (le bon titre et les pièges) dans un ordre mélangé
  /// mais stable : tiré du nom du film, il est le même à chaque ouverture,
  /// et la bonne réponse est à la même place en français et en anglais.
  ({List<String> choices, int answer}) qcmFor(String locale) {
    final items = [titleFor(locale), ...trapsFor(locale).take(kPictoTraps)];
    final order = List<int>.generate(items.length, (i) => i)..shuffle(Random(stableSeed('qcm:$film')));
    return (choices: [for (final i in order) items[i]], answer: order.indexOf(0));
  }

  PictoRiddle withTraps(List<String> fr, List<String> en) => PictoRiddle(
        film: film,
        pid: pid,
        format: format,
        titre: titre,
        titreUs: titreUs,
        texte: texte,
        texteUs: texteUs,
        image: image,
        traps: List.unmodifiable(fr),
        trapsUs: List.unmodifiable(en),
      );

  factory PictoRiddle.fromJson(Map<String, dynamic> j) => PictoRiddle(
        film: j['film'] as String,
        pid: j['pid'] as String? ?? '',
        format: j['fmt'] as String? ?? '',
        titre: j['titre'] as String? ?? '',
        titreUs: j['titreUs'] as String? ?? '',
        texte: j['texte'] as String? ?? '',
        texteUs: j['texteUs'] as String? ?? '',
        image: j['image'] as String? ?? '${j['film']}.webp',
      );

  static const listAssetPath = 'assets/pictos/pictos.json';
  static const trapsAssetPath = 'assets/pictos/pieges.json';

  static List<PictoRiddle> parseList(String source) => [
        for (final e in jsonDecode(source) as List) PictoRiddle.fromJson((e as Map).cast<String, dynamic>())
      ];

  /// Donne à chaque Storyboard ses 3 pièges lus dans [source] (pieges.json :
  /// `{"<film>": {"fr": [3 titres], "en": [3 titres]}}`). Un film absent du
  /// fichier (ou un fichier illisible) reçoit à la place les titres de 3
  /// autres Storyboards, tirés au hasard mais toujours les mêmes : le QCM
  /// reste jouable en attendant ses vrais pièges.
  static List<PictoRiddle> attachTraps(List<PictoRiddle> pictos, String? source) {
    var json = const <String, dynamic>{};
    if (source != null) {
      try {
        json = (jsonDecode(source) as Map).cast<String, dynamic>();
      } catch (_) {
        // Fichier illisible : pièges de secours ci-dessous.
      }
    }
    List<String> read(Object? entry, String lang) {
      final list = entry is Map ? entry[lang] : null;
      if (list is! List) return const [];
      return [
        for (final t in list)
          if (t is String && t.trim().isNotEmpty) t.trim()
      ];
    }

    final out = <PictoRiddle>[];
    for (final p in pictos) {
      var fr = read(json[p.film], 'fr');
      var en = read(json[p.film], 'en');
      if (fr.length < kPictoTraps || en.length < kPictoTraps) {
        final others = [
          for (final o in pictos)
            if (o.film != p.film) o
        ]..shuffle(Random(stableSeed('pieges:${p.film}')));
        final pick = others.take(kPictoTraps).toList();
        if (fr.length < kPictoTraps) fr = [for (final o in pick) o.titre];
        if (en.length < kPictoTraps) en = [for (final o in pick) o.titleFor('en')];
      }
      out.add(p.withTraps(fr.take(kPictoTraps).toList(), en.take(kPictoTraps).toList()));
    }
    return out;
  }
}

/// Graine de hasard stable tirée d'une chaîne (le hashCode de Dart n'est pas
/// garanti identique d'un lancement à l'autre).
int stableSeed(String s) {
  var h = 0x811C9DC5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0x7FFFFFFF;
  }
  return h;
}

/// Nombre de pictos par zone pictos (une zone = 5 énigmes, comme les zones écrites).
const int kPictosPerZone = 5;

/// Répartition stable des pictos entre les zones pictos de la carte : les
/// zones sont prises par id croissant, et chacune reçoit les 5 pictos
/// suivants dans l'ordre de pictos.json. En v0, 8 zones × 5 = 40 pictos sont
/// jouables ; les 60 autres restent EN RÉSERVE pour les prochaines zones
/// pictos (ajouter une zone pictos à map.json lui donne automatiquement les
/// 5 pictos suivants, sans changer ceux des zones existantes).
Map<int, List<PictoRiddle>> assignPictos(Iterable<int> pictosZoneIds, List<PictoRiddle> pictos) {
  final ids = pictosZoneIds.toList()..sort();
  final out = <int, List<PictoRiddle>>{};
  for (var k = 0; k < ids.length; k++) {
    final start = k * kPictosPerZone;
    if (start >= pictos.length) {
      out[ids[k]] = const [];
      continue;
    }
    final end = (start + kPictosPerZone).clamp(0, pictos.length);
    out[ids[k]] = pictos.sublist(start, end);
  }
  return out;
}

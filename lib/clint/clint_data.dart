import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../continent/data/pictos.dart' show stableSeed;

/// Île Clint Eastwood (2.2.0) : l'hommage et ses 40 questions (QCM), lus dans
/// assets/ile_clint/ile.json.
const String kClintAsset = 'assets/ile_clint/ile.json';
const String kClintImageDir = 'assets/ile_clint/';

enum ClintStyle { enigme, storyboard, cv, annonce, casting, chiffres }

ClintStyle _styleOf(String s) => ClintStyle.values.firstWhere((v) => v.name == s, orElse: () => ClintStyle.enigme);

List<String> _strings(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];

/// Le texte d'accueil de l'île.
class ClintTribute {
  final String titre, titreUs, texte, texteUs;
  const ClintTribute({required this.titre, required this.titreUs, required this.texte, required this.texteUs});

  String titleFor(String locale) => locale == 'en' && titreUs.isNotEmpty ? titreUs : titre;
  String textFor(String locale) => locale == 'en' && texteUs.isNotEmpty ? texteUs : texte;

  factory ClintTribute.fromJson(Map<String, dynamic> j) => ClintTribute(
        titre: j['titre'] as String? ?? '',
        titreUs: j['titreUs'] as String? ?? '',
        texte: j['texte'] as String? ?? '',
        texteUs: j['texteUs'] as String? ?? '',
      );
}

/// Un personnage d'une énigme : son nom (rouge, bleu...) dans le pitch.
class ClintName {
  final String color, real, realUs;
  const ClintName({required this.color, required this.real, required this.realUs});
  String nameFor(String locale) => locale == 'en' && realUs.isNotEmpty ? realUs : real;

  factory ClintName.fromJson(Map<String, dynamic>? j) => ClintName(
        color: j?['color'] as String? ?? 'red',
        real: j?['real'] as String? ?? '',
        realUs: j?['realUs'] as String? ?? '',
      );
}

/// Les 4 réponses, dans un ordre mélangé mais stable, avec l'index du bon choix.
typedef ClintChoices = ({List<String> choices, int answer});

class ClintQuestion {
  final String id;
  final ClintStyle style;
  final Map<String, dynamic> raw;
  const ClintQuestion(this.id, this.style, this.raw);

  factory ClintQuestion.fromJson(Map<String, dynamic> j) =>
      ClintQuestion(j['id'] as String, _styleOf(j['style'] as String? ?? ''), j);

  bool get _isBlock => style != ClintStyle.enigme && style != ClintStyle.storyboard;

  Map<String, dynamic> _block(String locale) =>
      ((locale == 'en' ? raw['en'] : raw['fr']) ?? raw['fr']) as Map<String, dynamic>;

  String _loc(String locale, String fr, String us) {
    final v = locale == 'en' ? raw[us] as String? : null;
    return (v != null && v.isNotEmpty) ? v : (raw[fr] as String? ?? '');
  }

  /// Ordre mélangé stable (graine tirée de l'id) : le même en français et en
  /// anglais, donc la bonne réponse est à la même place dans les deux langues.
  List<int> get _order => List<int>.generate(4, (i) => i)..shuffle(Random(stableSeed('clint:$id')));

  ClintChoices choicesFor(String locale) {
    final List<String> items;
    final int bon;
    if (_isBlock) {
      items = _strings(_block(locale)['choix']);
      bon = (raw['bon'] as num).toInt();
    } else {
      items = [
        _loc(locale, 'film', 'filmUs'),
        ..._strings(locale == 'en' && raw['piegesUs'] != null ? raw['piegesUs'] : raw['pieges']),
      ];
      bon = 0;
    }
    final order = _order;
    return (choices: [for (final i in order) items[i]], answer: order.indexOf(bon));
  }

  /// La bonne réponse en clair.
  String answerFor(String locale) {
    final c = choicesFor(locale);
    return c.choices[c.answer];
  }

  // ─── Corps selon le style ───
  String questionFor(String locale) {
    if (_isBlock) return _block(locale)['q'] as String? ?? '';
    final en = locale == 'en';
    return style == ClintStyle.storyboard
        ? (en ? 'Which film is behind these four frames?' : 'Quel film se cache derrière ces quatre cases ?')
        : (en ? 'Which film is hiding behind this riddle?' : 'Quel film se cache derrière cette énigme ?');
  }

  // enigme
  String pitchFor(String locale) => _loc(locale, 'pitch', 'pitchUs');
  ClintName get p1 => ClintName.fromJson(raw['p1'] as Map<String, dynamic>?);
  ClintName get p2 => ClintName.fromJson(raw['p2'] as Map<String, dynamic>?);
  String revealFor(String locale) => _loc(locale, 'reveal', 'revealUs');
  String revelationFor(String locale) => _loc(locale, 'revelation', 'revelationUs');

  // storyboard
  String get image => raw['image'] as String? ?? 'sb_$id.webp';
  String get imageAsset => '$kClintImageDir$image';
  String captionFor(String locale) => _loc(locale, 'texte', 'texteUs');
  List<String> captionFrames(String locale) =>
      [for (final s in captionFor(locale).split('→')) s.trim()].where((s) => s.isNotEmpty).toList();

  // cv / casting
  List<String> linesFor(String locale) => _strings(_block(locale)['lignes']);
  List<String> namesFor(String locale) => _strings(_block(locale)['noms']);
  // annonce
  String headFor(String locale) => _block(locale)['tete'] as String? ?? '';
  String adFor(String locale) => _block(locale)['texte'] as String? ?? '';
  // chiffres : paires [nombre, légende]
  List<(String, String)> numbersFor(String locale) => [
        for (final p in (_block(locale)['nombres'] as List? ?? const [])) ('${(p as List)[0]}', '${p[1]}'),
      ];

  /// Révélation (après la réponse) : explication du bloc, ou texte de l'énigme.
  String explanationFor(String locale) {
    if (_isBlock) return _block(locale)['expl'] as String? ?? '';
    final parts = <String>[
      if (style == ClintStyle.enigme) revealFor(locale),
      if (style == ClintStyle.storyboard) captionFor(locale),
      revelationFor(locale),
    ].where((s) => s.isNotEmpty);
    return parts.join('\n\n');
  }
}

class ClintIsland {
  final ClintTribute tribute;
  final List<ClintQuestion> questions;
  const ClintIsland({required this.tribute, required this.questions});

  static const int expected = 40;

  factory ClintIsland.parse(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    return ClintIsland(
      tribute: ClintTribute.fromJson(j['hommage'] as Map<String, dynamic>),
      questions: [for (final q in j['questions'] as List) ClintQuestion.fromJson(q as Map<String, dynamic>)],
    );
  }

  static Future<ClintIsland> load() async => ClintIsland.parse(await rootBundle.loadString(kClintAsset));
}

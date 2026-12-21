import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L'offre de bienvenue (2.2.0, validée par Damien le 20/12/2026) : ce que le
/// jeu sait d'elle sur cet appareil, et quand il peut la montrer.
///
/// - Une fenêtre, une seule fois, au retour sur la carte après la 3e zone
///   conquise (voir RegionScreen). Jamais pendant une énigme, jamais au
///   premier lancement.
/// - Puis 48 heures en tête de la Boutique, avec un compte à rebours. Ensuite
///   elle disparaît pour de bon.
/// - Achetée, elle ne revient plus (achat unique : voir kWelcomePack).
/// - Éteinte tant que l'interrupteur à distance [enabled] ne l'allume pas
///   (Remote Config, valeur embarquée : éteinte ; voir loadRemoteFlags).
///
/// Le moment de la fenêtre est réglable à distance ([afterZones]) : dès qu'un
/// nombre de zones est conquis (3, valeur embarquée, validée par Damien le
/// 20/12/2026), ou après la fête d'une région terminée (0).
///
/// L'état est gardé à part de la partie (SharedPreferences, [storageKey]) :
/// remettre la partie à zéro ne ramène pas l'offre.
/// La phrase d'accroche de la fenêtre de l'offre.
enum WelcomeLede {
  /// « Ta première région est conquise. »
  firstRegion,

  /// « Encore une région conquise. » (offre allumée après la première)
  anotherRegion,

  /// « Tes premières zones sont conquises. »
  firstZones,

  /// « Encore une zone conquise. » (offre allumée alors que le joueur est déjà loin)
  anotherZone,
}

class WelcomeOffer extends ChangeNotifier {
  static const storageKey = 'pt_welcome_offer_v1';

  /// Durée de l'offre dans la Boutique après la fenêtre.
  static const window = Duration(hours: 48);

  WelcomeOffer({bool enabled = false}) : _enabled = enabled;

  bool _enabled;

  /// Interrupteur à distance. Éteint dans le binaire.
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    notifyListeners();
  }

  /// Valeur embarquée de [afterZones].
  static const defaultAfterZones = 3;

  int _afterZones = defaultAfterZones;

  /// Réglage à distance du moment de la fenêtre : N > 0 = au retour sur la
  /// carte après une conquête, dès que N zones sont conquises (3, valeur
  /// embarquée) ; 0 = seulement après la fête d'une région terminée.
  int get afterZones => _afterZones;
  set afterZones(int value) {
    final v = value < 0 ? 0 : value;
    if (v == _afterZones) return;
    _afterZones = v;
    notifyListeners();
  }

  /// Le moment est-il venu ? [regionCelebrated] : on sort de la fête d'une
  /// région terminée ; sinon on revient d'une zone tout juste conquise.
  /// [zonesConquered] : zones conquises en tout.
  bool isMoment({required bool regionCelebrated, required int zonesConquered}) =>
      _afterZones == 0 ? regionCelebrated : zonesConquered >= _afterZones;

  /// La phrase d'accroche de la fenêtre, selon ce que le joueur vient de
  /// réussir. [regionsDone] : régions terminées en tout.
  WelcomeLede ledeFor({required bool regionCelebrated, required int regionsDone, required int zonesConquered}) {
    if (regionCelebrated) return regionsDone <= 1 ? WelcomeLede.firstRegion : WelcomeLede.anotherRegion;
    return zonesConquered <= _afterZones ? WelcomeLede.firstZones : WelcomeLede.anotherZone;
  }

  /// Moment où la fenêtre a été montrée (UTC), null si jamais.
  DateTime? shownAt;

  /// Le pack est acheté (ou retrouvé par une restauration).
  bool owned = false;

  /// La fenêtre peut s'ouvrir : offre allumée, article chargé depuis le store
  /// ([productReady] : sans prix, rien à vendre), jamais montrée, pas achetée.
  bool canShowWindow({required bool productReady}) => _enabled && productReady && shownAt == null && !owned;

  /// Temps qui reste à l'offre dans la Boutique à [now] ; null hors de ses
  /// 48 heures (pas encore montrée, finie, achetée, éteinte, article absent).
  Duration? remaining(DateTime now, {required bool productReady}) {
    final start = shownAt;
    if (!_enabled || !productReady || owned || start == null) return null;
    final left = start.add(window).difference(now.toUtc());
    // Horloge reculée : jamais plus de 48 heures.
    if (left <= Duration.zero) return null;
    return left > window ? window : left;
  }

  /// La fenêtre vient d'être montrée : les 48 heures commencent. Une seule fois.
  void markShown(DateTime now) {
    if (shownAt != null) return;
    shownAt = now.toUtc();
    _changed();
  }

  /// Le pack est à ce joueur : l'offre ne se montre plus.
  void markOwned() {
    if (owned) return;
    owned = true;
    _changed();
  }

  void _changed() {
    notifyListeners();
    flushSave();
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'shownAt': shownAt?.millisecondsSinceEpoch,
        'owned': owned,
      };

  void applyJson(Map<String, dynamic> j) {
    final at = (j['shownAt'] as num?)?.toInt();
    shownAt = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at, isUtc: true);
    owned = j['owned'] == true;
  }

  Future<void> flushSave() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(toJson()));
    } catch (_) {
      // Jamais bloquant.
    }
  }

  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null) return;
      applyJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // État illisible : l'offre repart de zéro plutôt que de planter.
    }
  }

  /// Le compte à rebours du bandeau : « 33 h 25 », ou « 12 min » sous l'heure.
  /// Arrondi à la minute supérieure (jamais « 0 min » tant qu'il reste du temps).
  static String countdown(Duration left) {
    final minutes = (left.inSeconds + 59) ~/ 60;
    final h = minutes ~/ 60, m = minutes % 60;
    if (h == 0) return '$m min';
    return '$h h ${m.toString().padLeft(2, '0')}';
  }
}

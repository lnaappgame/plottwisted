import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L'offre de bienvenue (2.2.0, validée par Damien le 20/12/2026) : ce que le
/// jeu sait d'elle sur cet appareil, et quand il peut la montrer.
///
/// - Une fenêtre, une seule fois, juste après la fête d'une région terminée
///   (voir ContinentScreen). Jamais pendant une énigme, jamais au premier
///   lancement.
/// - Puis 48 heures en tête de la Boutique, avec un compte à rebours. Ensuite
///   elle disparaît pour de bon.
/// - Achetée, elle ne revient plus (achat unique : voir kWelcomePack).
/// - Éteinte tant que l'interrupteur à distance [enabled] ne l'allume pas
///   (Remote Config, valeur embarquée : éteinte ; voir loadRemoteFlags).
///
/// L'état est gardé à part de la partie (SharedPreferences, [storageKey]) :
/// remettre la partie à zéro ne ramène pas l'offre.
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

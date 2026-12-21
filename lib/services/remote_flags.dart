import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'welcome_offer.dart';

/// Interrupteurs à distance (Firebase Remote Config, 2.2.0) : l'offre de
/// bienvenue (allumée ou non) et son moment.
///
/// Règles du studio :
/// - la valeur embarquée est ÉTEINTE : sans réponse de Firebase (hors ligne,
///   première session, erreur), rien ne s'allume ;
/// - en première session, ce sont donc les valeurs du binaire qui comptent ;
/// - l'offre de bienvenue ne s'allume qu'après l'accord de Damien, de Cowork
///   et de PT prime.
/// Sécurité des données : d'après Firebase (play-data-disclosure, lu le
/// 20/12/2026), le SDK Remote Config envoie de lui-même le code pays, le code
/// langue, le fuseau horaire, la version de la plateforme et du système,
/// l'identifiant Firebase de l'appli, le nom du paquet et la version du SDK,
/// et il dépend du SDK Firebase installations. La fiche Play est relue par
/// PT prime avant la sortie (point bloquant de la check-list).
abstract final class RemoteFlags {
  /// Clé Remote Config de l'offre de bienvenue (booléen).
  static const welcomeOffer = 'welcome_offer_enabled';

  /// Clé Remote Config du moment de l'offre (entier) : N > 0 = dès que N zones
  /// sont conquises (valeur embarquée : 3) ; 0 = après la fête d'une région
  /// terminée.
  static const welcomeOfferAfterZones = 'welcome_offer_after_zones';

  static const Map<String, dynamic> defaults = {
    welcomeOffer: false,
    welcomeOfferAfterZones: WelcomeOffer.defaultAfterZones,
  };
}

void _apply(FirebaseRemoteConfig rc, WelcomeOffer offer) {
  // Le moment d'abord : l'offre ne s'allume jamais avec un ancien réglage.
  offer.afterZones = rc.getInt(RemoteFlags.welcomeOfferAfterZones);
  offer.enabled = rc.getBool(RemoteFlags.welcomeOffer);
}

/// Lit les interrupteurs et les applique à [offer]. À appeler une fois
/// Firebase prêt, sans attendre : jamais bloquant, jamais d'erreur vers le jeu.
Future<void> loadRemoteFlags(WelcomeOffer offer) async {
  try {
    final rc = FirebaseRemoteConfig.instance;
    await rc.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 10),
      minimumFetchInterval: const Duration(hours: 12),
    ));
    await rc.setDefaults(RemoteFlags.defaults);
    // D'abord les valeurs déjà reçues à un lancement précédent, puis les
    // nouvelles si le réseau répond.
    _apply(rc, offer);
    await rc.fetchAndActivate();
    _apply(rc, offer);
  } catch (e) {
    debugPrint('Interrupteurs à distance : $e');
  }
}

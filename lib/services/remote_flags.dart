import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'welcome_offer.dart';

/// Interrupteurs à distance (Firebase Remote Config, 2.2.0). Un seul pour
/// l'instant : l'offre de bienvenue.
///
/// Règles du studio :
/// - la valeur embarquée est ÉTEINTE : sans réponse de Firebase (hors ligne,
///   première session, erreur), rien ne s'allume ;
/// - en première session, ce sont donc les valeurs du binaire qui comptent ;
/// - l'offre de bienvenue ne s'allume qu'après l'accord de Damien, de Cowork
///   et de PT prime.
/// Remote Config n'envoie que l'identifiant d'installation Firebase, déjà
/// utilisé par Analytics, Crashlytics et App Check.
abstract final class RemoteFlags {
  /// Clé Remote Config de l'offre de bienvenue (booléen).
  static const welcomeOffer = 'welcome_offer_enabled';

  static const Map<String, dynamic> defaults = {welcomeOffer: false};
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
    offer.enabled = rc.getBool(RemoteFlags.welcomeOffer);
    await rc.fetchAndActivate();
    offer.enabled = rc.getBool(RemoteFlags.welcomeOffer);
  } catch (e) {
    debugPrint('Interrupteurs à distance : $e');
  }
}

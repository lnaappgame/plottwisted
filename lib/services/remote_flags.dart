import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'welcome_jokers.dart';
import 'welcome_offer.dart';

/// Interrupteurs à distance (Firebase Remote Config, 2.2.0) : l'offre de
/// bienvenue (allumée ou non) et son moment, et les jokers de bienvenue d'un
/// joueur neuf (nombre de Révéler, Éliminer, Personnage ; embarqué : 1/1/1).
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

  /// Clés Remote Config des jokers de bienvenue d'un joueur NEUF, crédités à la fin du tutoriel (entiers, valeur
  /// embarquée : 1 de chaque ; 0 = pas de ce joker, tout à 0 = pas de cadeau ni de ligne dans le texte de fin de
  /// tutoriel ; plafond : WelcomeJokers.maxEach). Voir WelcomeJokers.
  static const welcomeJokersReveal = 'welcome_jokers_reveal';
  static const welcomeJokersEliminate = 'welcome_jokers_eliminate';
  static const welcomeJokersCharacter = 'welcome_jokers_character';

  /// Île Clint Eastwood (hommage, 2.2.0) : visible sur la carte (booléen ; embarqué : allumée). Coupable à
  /// distance sans nouvelle version.
  static const islandClint = 'island_clint_enabled';

  /// Dernière valeur lue (embarquée : allumée).
  static bool clintIslandEnabled = true;

  static const Map<String, dynamic> defaults = {
    islandClint: true,
    welcomeOffer: false,
    welcomeOfferAfterZones: WelcomeOffer.defaultAfterZones,
    welcomeJokersReveal: 1,
    welcomeJokersEliminate: 1,
    welcomeJokersCharacter: 1,
  };
}

/// Intervalle minimal entre deux lectures auprès de Firebase : au lancement
/// et à chaque retour au premier plan (en deçà, Firebase répond depuis sa
/// copie locale, sans réseau). Un interrupteur coupé s'éteint ainsi en une
/// heure environ chez un joueur qui rouvre le jeu.
const kRemoteFlagsFetchInterval = Duration(hours: 1);

/// Source des valeurs (Firebase Remote Config ; un faux dans les tests).
abstract class RemoteFlagSource {
  Future<void> configure(Duration minimumFetchInterval);
  Future<void> setDefaults(Map<String, dynamic> defaults);
  Future<void> fetchAndActivate();
  bool getBool(String key);
  int getInt(String key);
}

class _FirebaseFlagSource implements RemoteFlagSource {
  FirebaseRemoteConfig get _rc => FirebaseRemoteConfig.instance;
  @override
  Future<void> configure(Duration minimumFetchInterval) => _rc.setConfigSettings(
      RemoteConfigSettings(fetchTimeout: const Duration(seconds: 10), minimumFetchInterval: minimumFetchInterval));
  @override
  Future<void> setDefaults(Map<String, dynamic> defaults) => _rc.setDefaults(defaults);
  @override
  Future<void> fetchAndActivate() => _rc.fetchAndActivate();
  @override
  bool getBool(String key) => _rc.getBool(key);
  @override
  int getInt(String key) => _rc.getInt(key);
}

void _apply(RemoteFlagSource rc, WelcomeOffer offer) {
  // Le moment d'abord : l'offre ne s'allume jamais avec un ancien réglage.
  offer.afterZones = rc.getInt(RemoteFlags.welcomeOfferAfterZones);
  offer.enabled = rc.getBool(RemoteFlags.welcomeOffer);
  try {
    RemoteFlags.clintIslandEnabled = rc.getBool(RemoteFlags.islandClint);
  } catch (e) {
    debugPrint('Île Clint (réglage distant) : $e');
  }
  // Jokers de bienvenue : lecture tolérante (bornée de 0 à WelcomeJokers.maxEach) ; une erreur laisse les valeurs en
  // vigueur (embarquées tant que rien n'a été reçu).
  try {
    WelcomeJokers.current = WelcomeJokers.tolerant(
      rc.getInt(RemoteFlags.welcomeJokersReveal),
      rc.getInt(RemoteFlags.welcomeJokersEliminate),
      rc.getInt(RemoteFlags.welcomeJokersCharacter),
    );
  } catch (e) {
    debugPrint('Jokers de bienvenue (réglage distant) : $e');
  }
}

bool _flagsStarted = false;
Future<void>? _flagsRunning;

/// Lit les interrupteurs et les applique à [offer]. À appeler une fois
/// Firebase prêt, sans attendre : jamais bloquant, jamais d'erreur vers le jeu.
/// Une seule lecture à la fois. Éteindre ou allumer pendant qu'une fenêtre
/// est ouverte ou qu'un achat est en cours ne touche ni la livraison ni la
/// restauration (elles ne lisent pas l'interrupteur).
Future<void> loadRemoteFlags(WelcomeOffer offer, {RemoteFlagSource? source}) {
  _flagsStarted = true;
  return _flagsRunning ??= _load(offer, source ?? _FirebaseFlagSource()).whenComplete(() => _flagsRunning = null);
}

/// Relecture au retour au premier plan : seulement une fois la première
/// lecture lancée (Firebase prêt, pas de version interne).
Future<void> refreshRemoteFlags(WelcomeOffer offer, {RemoteFlagSource? source}) async {
  if (!_flagsStarted) return;
  await loadRemoteFlags(offer, source: source);
}

Future<void> _load(WelcomeOffer offer, RemoteFlagSource rc) async {
  try {
    await rc.configure(kRemoteFlagsFetchInterval);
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

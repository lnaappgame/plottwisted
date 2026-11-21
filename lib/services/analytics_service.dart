import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;

/// Fine enveloppe autour de Firebase Analytics — jamais bloquant, jamais
/// d'exception remontée à l'appelant (même philosophie que les autres
/// services réseau de l'app : Firestore, matchmaking...). Sert uniquement à
/// comprendre la rétention et le tunnel de conversion une fois en
/// production ; aucune décision de gameplay n'en dépend jamais.
///
/// Le geste RGPD lui-même (activer/couper la collecte selon le consentement)
/// vit dans main.dart, pas ici : `logEvent` appelé pendant que la collecte
/// est coupée est un no-op silencieux côté SDK Firebase, donc cette classe
/// n'a pas besoin de connaître l'état du consentement.
class AnalyticsService {
  bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> logLevelCompleted({required int world, required int level, required String difficulty}) =>
      _log('level_completed', {'world': world, 'level': level, 'difficulty': difficulty});

  Future<void> logSkipJokerUsed({required int world, required int level}) =>
      _log('skip_joker_used', {'world': world, 'level': level});

  Future<void> logDefiCompleted({required bool bonus, required int seconds}) =>
      _log('defi_completed', {'bonus': bonus, 'seconds': seconds});

  Future<void> logEnigmeSolved({required int day}) => _log('enigme_solved', {'day': day});

  Future<void> logMultiplayerMatchResult({required String result, required int eloApres}) =>
      _log('multiplayer_match_result', {'result': result, 'elo_apres': eloApres});

  Future<void> logAdWatched({required String type, String? placement}) =>
      _log('ad_watched', {'type': type, if (placement != null) 'placement': placement});

  /// Mode Soirée : issue de la pub d'une manche (shown, closed, failed,
  /// skipped, timeout).
  Future<void> logPartyAd({required int round, required String result}) =>
      _log('party_ad', {'round': round, 'result': result});

  /// Mode Soirée : une « page de pub (pour rire) » entre deux manches
  /// (fausse pub humoristique, id de la pub). Ce n'est pas une pub AdMob.
  Future<void> logPartyFakeAd({required String id}) => _log('party_fake_ad', {'id': id});

  /// Le joueur vient de terminer le tout dernier niveau du tout dernier
  /// monde disponible (Jeu principal) — pas de nouveau contenu à proposer
  /// tant qu'une mise à jour n'en ajoute pas. [worldCount] = nombre de
  /// mondes qui existaient à cet instant, pour distinguer plus tard les
  /// joueurs ayant fini un catalogue étendu de ceux ayant fini l'actuel.
  Future<void> logAllContentCompleted({required int worldCount}) =>
      _log('all_content_completed', {'world_count': worldCount});

  Future<void> logPurchase({required String productId}) => _log('purchase_completed', {'product_id': productId});

  /// Un pitch de l'event Halloween trouvé ([pitch] = index de 0 à 29, [solved] = total trouvé).
  Future<void> logHalloweenPitchSolved({required int pitch, required int solved}) =>
      _log('halloween_pitch_solved', {'pitch': pitch, 'solved': solved});

  /// Un tour de la bobine du jour : [segment] = index dans kWheelSegments.
  Future<void> logWheelSpin({required bool afterAd, required int segment}) =>
      _log('wheel_spin', {'after_ad': afterAd ? 1 : 0, 'segment': segment});

  // ─── Mode Soirée ───

  /// Début d'une partie (ou d'une revanche). [mode] : 'single' (un seul
  /// téléphone) ou 'connected' (salon en ligne, phase 2).
  Future<void> logPartyStart({required String mode, required int teams, required int players, required bool family}) =>
      _log('party_start', {'mode': mode, 'teams': teams, 'players': players, 'family': family ? 1 : 0});

  /// Fin d'une manche : [round] de 1 à 3, 4 pour la finale.
  Future<void> logPartyRound({required int round, required int seconds}) =>
      _log('party_round', {'round': round, 'seconds': seconds});

  /// Un joueur entre dans une soirée connectée ([via] : 'code' ; 'qr' quand
  /// le QR code sera là). Une seule fois par joueur et par salon : un retour
  /// après une coupure ne compte pas.
  Future<void> logPartyJoin({required String via}) => _log('party_join', {'via': via});

  /// Fin d'une partie, envoyée en quittant l'écran de fin : [rematch] vrai
  /// si les joueurs ont choisi « Revanche ? ».
  Future<void> logPartyEnd({required int seconds, required bool rematch}) =>
      _log('party_end', {'seconds': seconds, 'rematch': rematch ? 1 : 0});

  /// Un partage lancé depuis le jeu ([content] : 'party_score' pour le
  /// score d'une soirée).
  Future<void> logShare({required String content}) => _log('share', {'content': content});

  Future<void> _log(String name, Map<String, Object> params) async {
    if (!_supported) return;
    try {
      await FirebaseAnalytics.instance.logEvent(name: name, parameters: params);
    } catch (_) {}
  }
}

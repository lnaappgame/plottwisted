import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform, visibleForTesting;
import 'internal_build.dart';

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
/// Nom de l'événement d'une case du calendrier de l'Avent trouvée (jamais un
/// nom réservé par Firebase : voir test/advent_calendar_test.dart).
const kAdventCaseSolvedEvent = 'advent_case_solved';

class AnalyticsService {
  // Version interne : jamais de lecture ni d'écriture dans le Firestore de la vraie PT.
  bool get _supported => !kInternalBuild &&
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> logLevelCompleted({required int world, required int level, required String difficulty}) =>
      _log('level_completed', {'world': world, 'level': level, 'difficulty': difficulty});

  Future<void> logSkipJokerUsed({required int world, required int level}) =>
      _log('skip_joker_used', {'world': world, 'level': level});

  /// Défi du jour terminé : [bonus] = défi bonus (1) ou non (0). Jamais de
  /// booléen dans les paramètres : Firebase n'accepte que du texte ou des
  /// nombres (en debug, un booléen fait échouer l'assertion du plugin).
  Future<void> logDefiCompleted({required bool bonus, required int seconds}) =>
      _log('defi_completed', {'bonus': bonus ? 1 : 0, 'seconds': seconds});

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

  /// Offre ponctuelle (2.2.0 : l'offre de bienvenue, [offer] = identifiant de
  /// l'article). Montrée : [place] = `window` (la fenêtre, une seule fois) ou
  /// `shop` (le bandeau de la Boutique, une fois par ouverture). Tous les
  /// paramètres sont du texte (règle GA4 du studio).
  Future<void> logOfferShown({required String offer, required String place}) =>
      _log('offer_shown', {'offer': offer, 'place': place});

  /// Offre refermée par « Plus tard » (ou le retour du téléphone).
  Future<void> logOfferDismissed({required String offer, required String place}) =>
      _log('offer_dismissed', {'offer': offer, 'place': place});

  /// Offre achetée et livrée.
  Future<void> logOfferPurchased({required String offer}) => _log('offer_purchased', {'offer': offer});

  /// Un pitch de l'event Halloween trouvé ([pitch] = index de 0 à 29, [solved] = total trouvé).
  Future<void> logHalloweenPitchSolved({required int pitch, required int solved}) =>
      _log('halloween_pitch_solved', {'pitch': pitch, 'solved': solved});

  /// Une case du calendrier de l'Avent trouvée : [day] = numéro de la case (1
  /// à 25), [onTime] = trouvée le jour même (1) ou rattrapée plus tard (0).
  Future<void> logAdventCaseSolved({required int day, required bool onTime}) =>
      _log(kAdventCaseSolvedEvent, {'day': day, 'on_time': onTime ? 1 : 0});

  /// Un tour de la bobine du jour : [segment] = index dans kWheelSegments.
  Future<void> logWheelSpin({required bool afterAd, required int segment}) =>
      _log('wheel_spin', {'after_ad': afterAd ? 1 : 0, 'segment': segment});

  // ─── Mesure du premier lancement et du consentement (1.0.16, B4) ───

  /// Début du premier lancement (tutoriel).
  Future<void> logTutorialBegin() => _log('tutorial_begin', {});

  /// Une étape du premier lancement franchie ([step] à partir de 1).
  Future<void> logTutorialStep({required int step, required String stepName}) =>
      _log('tutorial_step', {'step': step, 'step_name': stepName});

  /// Fin du tutoriel ; [seconds] = temps de jeu au premier plan.
  Future<void> logTutorialComplete({required int seconds}) => _log('tutorial_complete', {'seconds': seconds});

  /// Jokers de bienvenue crédités à la fin du tutoriel d'un joueur neuf (2.2.0) : le nombre de chaque joker, en
  /// texte (règle GA4 du studio : une dimension en nombre s'affiche « (not set) »).
  Future<void> logWelcomeJokers({required int reveal, required int eliminate, required int character}) =>
      _log('welcome_jokers', {'reveal': '$reveal', 'eliminate': '$eliminate', 'character': '$character'});

  /// Île Clint Eastwood (2.2.0) : [step] = open ou finish ; [score] = questions trouvées sur 40 (texte : règle
  /// GA4 du studio, un nombre en dimension s'affiche « (not set) »). Rien sur le joueur.
  Future<void> logClintIsland({required String step, required int score}) =>
      _log('clint_island', {'step': step, 'score': score});

  /// Reprise de la progression v1 sur la carte du Continent (une fois par
  /// appareil) : énigmes v1 reprises, ★ et zones conquises sur la carte.
  Future<void> logV1Migration({required int solved, required int stars, required int zones}) =>
      _log('v1_migration', {'solved': solved, 'stars': stars, 'zones': zones});

  // ─── Carte du Continent (2.0.0) : rétention par région et par type de zone ───
  // Identifiants de map.json (région, zone) et du fichier des Storyboards
  // (film) : rien sur le joueur. Les énigmes écrites gardent level_completed.

  /// Entrée dans le gros plan d'une région (depuis le continent, ou en
  /// glissant d'une région à l'autre) ; [stars] = ★ du joueur sur la carte.
  Future<void> logMapRegionEnter({required int region, required int stars}) =>
      _log('map_region_enter', {'region': region, 'stars': stars});

  /// Région débloquée par le seuil d'étoiles.
  Future<void> logMapRegionUnlock({required int region, required int stars}) =>
      _log('map_region_unlock', {'region': region, 'stars': stars});

  /// Région terminée à 100 %.
  Future<void> logMapRegionComplete({required int region, required int stars}) =>
      _log('map_region_complete', {'region': region, 'stars': stars});

  /// Toutes les énigmes principales trouvées (zones écrites de la carte :
  /// 350 énigmes en 2.1). Même nom que la fin du contenu de la v1, qui
  /// comptait les mêmes énigmes : une seule ligne dans GA4 pour « combien de
  /// joueurs ont tout fini ». Envoyé une fois, à l'énigme qui termine.
  /// [riddles] et [zones] = taille du contenu principal à cet instant (il
  /// grandira avec les mises à jour).
  Future<void> logMainRiddlesCompleted({required int riddles, required int zones, required int stars}) =>
      _log(mainRiddlesCompletedEvent, {'riddles': riddles, 'zones': zones, 'stars': stars});
  static const mainRiddlesCompletedEvent = 'all_content_completed';

  /// Toute la carte conquise (Storyboards et mini-zones fun comprises).
  Future<void> logMapCompleted({required int zones, required int stars}) =>
      _log(mapCompletedEvent, {'zones': zones, 'stars': stars});
  static const mapCompletedEvent = 'map_completed';

  /// Zone conquise (toutes ses énigmes trouvées) ; [kind] = `written`,
  /// `pictos` ou `fun`.
  Future<void> logMapZoneConquered(
          {required int zone, required int region, required String kind, required int stars}) =>
      _log('map_zone_conquered', {'zone': zone, 'region': region, 'kind': kind, 'stars': stars});

  /// Réponse finale à un Storyboard : [result] = `found` ou `failed` ;
  /// [attempts] = réponses données (1 = du premier coup).
  Future<void> logMapStoryboard(
          {required int zone, required String film, required String result, required int attempts}) =>
      _log('map_storyboard', {'zone': zone, 'film': film, 'result': result, 'attempts': attempts});

  /// Réponse à une question d'une mini-zone fun ; [kind] = genre du quiz
  /// (`absurde`, `betisier`…), [result] = `found` ou `failed`.
  Future<void> logMapFunAnswer(
          {required int zone, required String kind, required String result, required int attempts}) =>
      _log('map_fun_answer', {'zone': zone, 'kind': kind, 'result': result, 'attempts': attempts});

  /// Énigme passée sur la carte ; [kind] comme pour une zone.
  Future<void> logMapRiddleSkip({required int zone, required String kind}) =>
      _log('map_riddle_skip', {'zone': zone, 'kind': kind});

  /// Bouton « Continuer » du continent : droit à la prochaine énigme de la
  /// zone conseillée.
  Future<void> logMapContinue({required int zone, required int region}) =>
      _log('map_continue', {'zone': zone, 'region': region});

  /// Le joueur ouvre le Carnet (films déjà trouvés, 2.2.0) ; [films] = le
  /// nombre de films qu'il y trouve, envoyé en texte (une dimension GA4 en
  /// nombre s'affiche « (not set) »).
  Future<void> logMapCarnetOpen({required int films}) => _log('map_carnet_open', {'films': '$films'});

  // ─── Énigme du jour (2.2.0) : mesures demandées par PT prime le 21/12. Les
  // valeurs partent en texte (une dimension GA4 en nombre s'affiche
  // « (not set) »). [number] = le numéro affiché (« n° 71 »). ───

  /// L'énigme du jour est montrée ; [catchUp] = c'est le rattrapage d'hier.
  Future<void> logDailyShown({required int number, required bool catchUp}) =>
      _log('daily_shown', {'number': '$number', 'catch_up': catchUp ? 'oui' : 'non'});

  /// L'énigme du jour est trouvée ; [streak] = la série juste après.
  Future<void> logDailySolved({required int number, required int streak, required bool catchUp}) =>
      _log('daily_solved', {'number': '$number', 'streak': '$streak', 'catch_up': catchUp ? 'oui' : 'non'});

  /// L'invitation unique à l'énigme du jour (fenêtre après la 2e zone conquise) : [choice] = `play` ou `later`
  /// (texte). `daily_invite` n'est pas un nom réservé par Firebase.
  Future<void> logDailyInvite({required String choice}) => _log('daily_invite', {'choice': choice});

  /// Réponse à la proposition de rappel (ou changement dans les Réglages) ;
  /// [hour] = l'heure choisie, 0 à 23.
  ///
  /// [systemBlocked] : le joueur a dit oui mais le téléphone refuse les notifications ; `accepted` vaut alors
  /// `refus_systeme` (texte), à part des vrais oui.
  Future<void> logReminderOptin(
          {required bool accepted, required int hour, required String place, bool systemBlocked = false}) =>
      _log('reminder_optin', {
        'accepted': systemBlocked ? 'refus_systeme' : (accepted ? 'oui' : 'non'),
        'hour': '$hour',
        'place': place,
      });

  /// Le joueur a touché un rappel de l'énigme du jour (qui a ouvert l'énigme) ; [cold] : l'appli était fermée.
  /// `reminder_open` : le nom `notification_open` est réservé par Firebase (voir [isReservedName]).
  Future<void> logReminderOpen({required bool cold}) => _log('reminder_open', {'launch': cold ? 'cold' : 'warm'});

  /// Le joueur sort du tutoriel avec « J'ai déjà joué ».
  Future<void> logTutorialSkip({required int seconds}) => _log('tutorial_skip', {'seconds': seconds});

  /// Un niveau commence (monde 0 = tutoriel).
  Future<void> logLevelStart({required int world, required int level}) =>
      _log('level_start', {'world': world, 'level': level});

  /// Un niveau est laissé sans être résolu : [reason] = `postpone` (« Passer,
  /// revenir plus tard ») ou `skip_tutorial` (« J'ai déjà joué »).
  Future<void> logLevelAbandon({required int world, required int level, required int seconds, required String reason}) =>
      _log('level_abandon', {'world': world, 'level': level, 'seconds': seconds, 'reason': reason});

  /// Ouverture (ou lecture sans fenêtre) du consentement : [trigger] =
  /// `already_set`, `first_success`, `video` ou `fallback` (règle C7).
  Future<void> logConsentPrompt({required String trigger, required int seconds}) =>
      _log('consent_prompt', {'trigger': trigger, 'seconds': seconds});

  // ─── Classement sur l'avancée (1.0.16) ───

  /// Écran du classement ouvert : [rankBucket] = tranche du rang affiché
  /// (`top10`, `top50`, `top100`, `top1000`, `more`, `none` sans niveau
  /// résolu, `offline` si indisponible) ; [joined] = le joueur y apparaît.
  /// Jamais le rang exact ni le pseudo.
  Future<void> logLeaderboardOpen({required String rankBucket, required bool joined}) =>
      _log('leaderboard_open', {'rank_bucket': rankBucket, 'joined': joined ? 1 : 0});

  /// Le joueur choisit d'apparaître dans le classement.
  Future<void> logLeaderboardJoin() => _log('leaderboard_join', {});

  /// Le joueur se retire du classement.
  Future<void> logLeaderboardLeave() => _log('leaderboard_leave', {});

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

  // ─── Envoi, avec mise en mémoire avant la réponse au consentement ───

  /// Événements d'avant la réponse au consentement : gardés en mémoire sur le
  /// téléphone, rien ne part. Après l'accord ils partent (une fois) ; après un
  /// refus ils sont effacés.
  static final List<(String, Map<String, Object>)> _beforeConsent = [];
  static bool _consentDecided = false;
  static bool _analyticsAllowed = false;

  /// Au plus 200 événements en attente (les suivants sont ignorés).
  static const maxBeforeConsent = 200;

  /// Nombre d'événements en attente de la réponse (tests).
  @visibleForTesting
  static int get waitingCount => _beforeConsent.length;

  /// Envoi réel d'un événement à Firebase (remplacé dans les tests).
  @visibleForTesting
  static Future<void> Function(String name, Map<String, Object> parameters) sender =
      (name, parameters) => FirebaseAnalytics.instance.logEvent(name: name, parameters: parameters);

  /// Force la prise en charge de la plateforme (tests, hôte sans Firebase).
  @visibleForTesting
  static bool? supportedOverride;

  @visibleForTesting
  static void resetForTests() {
    _beforeConsent.clear();
    _consentDecided = false;
    _analyticsAllowed = false;
    supportedOverride = null;
  }

  /// Noms réservés par Firebase : jamais envoyés (un `logEvent` avec l'un
  /// d'eux est rejeté, et `session_start` a déjà fait planter un jeu du studio).
  static bool isReservedName(String name) {
    const reserved = {
      'ad_activeview', 'ad_click', 'ad_exposure', 'ad_impression', 'ad_query', 'adunit_exposure', //
      'app_background', 'app_clear_data', 'app_exception', 'app_remove', 'app_store_refund', //
      'app_store_subscription_cancel', 'app_store_subscription_convert', 'app_store_subscription_renew', //
      'app_update', 'app_upgrade', 'dynamic_link_app_open', 'dynamic_link_first_open', 'error', 'first_open', //
      'first_visit', 'in_app_purchase', 'notification_dismiss', 'notification_foreground', 'notification_open', //
      'notification_receive', 'os_update', 'screen_view', 'session_start', 'user_engagement', //
    };
    return reserved.contains(name) ||
        name.startsWith('firebase_') ||
        name.startsWith('google_') ||
        name.startsWith('ga_');
  }

  /// La réponse au consentement est connue : ce qui attendait part si la
  /// mesure est permise, sinon c'est effacé. Les changements suivants
  /// (« Options de confidentialité des pubs ») passent aussi par ici.
  static void consentDecided(bool analyticsOn) {
    _consentDecided = true;
    _analyticsAllowed = analyticsOn;
    final waiting = List.of(_beforeConsent);
    _beforeConsent.clear();
    if (!analyticsOn) return;
    for (final (name, params) in waiting) {
      _send(name, params);
    }
  }

  static void _send(String name, Map<String, Object> params) {
    try {
      unawaited(sender(name, params).catchError((Object _) {}));
    } catch (_) {}
  }

  /// Paramètres déclarés (ou prévus) en dimensions personnalisées de GA4 : ils partent en texte, sous le même nom.
  /// Un nombre y donne « (not set) » : relevé du 20/11, « Monde » et « Niveau » vides sur tous les level_completed.
  /// Déclarés par PT prime : world, level (14/11), step, joined, seconds (p90) ; prévus pour la carte : region, zone ;
  /// riddles (taille du contenu principal à la fin de toutes les énigmes, 17/12).
  /// Les autres nombres (stars, attempts, solved…) restent des nombres, pour des métriques.
  static const dimensionParams = {'world', 'level', 'step', 'joined', 'seconds', 'region', 'zone', 'riddles', 'score'};

  static Map<String, Object> asDimensions(Map<String, Object> params) => {
        for (final MapEntry(:key, :value) in params.entries)
          key: dimensionParams.contains(key) && value is num ? '$value' : value,
      };

  Future<void> _log(String name, Map<String, Object> rawParams) async {
    final params = asDimensions(rawParams);
    if (!(supportedOverride ?? _supported)) return;
    if (isReservedName(name)) return;
    if (!_consentDecided) {
      if (_beforeConsent.length < maxBeforeConsent) _beforeConsent.add((name, params));
      return;
    }
    if (!_analyticsAllowed) return;
    _send(name, params);
  }
}

import 'dart:async';
import 'dart:ui';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry, kDebugMode, kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'continent/data/continent_data.dart';
import 'continent/logic/map_progress.dart';
import 'continent/v1_reprise.dart';
import 'continent/ui/common.dart' show regionBackdrop;
import 'continent/ui/continent_screen.dart';
import 'continent/ui/daily_reminder_link.dart';
import 'continent/ui/welcome_offer_ui.dart' show WelcomeThanksHost;
import 'l10n/app_localizations.dart';
import 'screens/intro_teaser_screen.dart';
import 'services/ad_service.dart';
import 'screens/game_screen.dart';
import 'services/advent_calendar.dart';
import 'services/internal_build.dart';
import 'services/no_ad_service.dart';
import 'services/simulated_ad_service.dart';
import 'services/analytics_service.dart';
import 'services/app_settings.dart';
import 'services/tcf_consent.dart';
import 'services/cloud_sync_service.dart';
import 'services/consent_flow.dart';
import 'services/defi_state.dart';
import 'services/enigme_state.dart';
import 'services/game_state.dart';
import 'services/leaderboard_service.dart';
import 'services/multiplayer_matchmaking_service.dart';
import 'services/multiplayer_state.dart';
import 'services/notification_service.dart';
import 'services/daily_riddle_state.dart';
import 'services/progress_leaderboard.dart';
import 'services/progress_leaderboard_firestore.dart';
import 'services/purchase_delivery.dart';
import 'services/purchase_service.dart';
import 'services/remote_flags.dart';
import 'services/review_service.dart';
import 'services/save_service.dart';
import 'services/sound_service.dart';
import 'services/streak_state.dart';
import 'services/welcome_offer.dart';
import 'theme/app_theme.dart';
import 'widgets/blurred_backdrop.dart';
import 'widgets/tablet_scale.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Polices embarquées (assets/google_fonts/) : google_fonts ne télécharge plus
  // rien au lancement. En 1.0.15, les joueurs hors ligne au démarrage
  // récoltaient une erreur « Failed host lookup fonts.gstatic.com »
  // (Crashlytics : 17 fois chez 7 joueurs) et un texte en police de secours.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    for (final famille in const ['BebasNeue', 'LibreFranklin', 'Lexend']) {
      yield LicenseEntryWithLineBreaks(
        [famille],
        await rootBundle.loadString('assets/google_fonts/OFL-$famille.txt'),
      );
    }
  });
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final analytics = AnalyticsService();
  // Version interne (--dart-define=INTERNAL_BUILD=true) : aucune pub réelle,
  // une pub récompensée est accordée tout de suite (voir NoAdService). Version
  // web de test (WEB_TEST) : pubs simulées, aux mêmes moments que les vraies.
  final adService = kWebTest
      ? SimulatedAdService(analytics: analytics)
      : kInternalBuild
          ? NoAdService(analytics: analytics)
          : AdService(analytics: analytics);
  final saveService = SaveService();
  final appSettings = AppSettings(saveService: saveService);
  // Toute première ouverture du jeu sur cet appareil (1.0.16, B1) : aucune
  // préférence enregistrée. Un joueur existant a déjà les siennes, donc ne
  // voit jamais le premier lancement allégé.
  final freshInstall = await saveService.loadSettings() == null;
  await appSettings.restore();
  if (freshInstall) {
    // Langue du téléphone au tout premier lancement (fr* = français, sinon anglais).
    appSettings.beginOnboarding(deviceLanguage: PlatformDispatcher.instance.locale.languageCode);
  }
  ForegroundClock.instance.start();
  // Persiste immédiatement (plutôt que d'attendre un premier changement de
  // réglage, qui peut ne jamais arriver) : sinon firstLaunchDay et playerId,
  // générés "maintenant" à la construction ci-dessus, ne sont jamais écrits
  // sur disque tant que le joueur ne touche aucun réglage. Résultat observé
  // en prod : firstLaunchDay se réinitialise à "aujourd'hui" à chaque
  // lancement à froid, donc defiIndexFor() (voir defi_service.dart) reste
  // bloqué sur l'index 0 pour toujours — Défi du jour ne change jamais.
  await saveService.saveSettings(appSettings.toJson());
  final gameState =
      GameState(adService: adService, saveService: saveService, settings: appSettings, analytics: analytics);
  await gameState.restore();
  // Aucune pub avant la fin du tutoriel du premier lancement.
  adService.adsHeld = appSettings.onboardingActive;
  // Garde-fou : un joueur qui a déjà quitté le tutoriel n'est plus en premier lancement.
  if (appSettings.onboardingActive && gameState.gameStarted && !gameState.inTutorial) {
    appSettings.endOnboarding();
    adService.adsHeld = false;
  }
  if (appSettings.onboardingActive) {
    // Premier lancement : on arrive directement dans l'énigme 0-1 (sans
    // animation, sans accueil, sans écran « Monde 0 »), chargée avant le
    // premier affichage. La mesure du début passe avant celle de l'énigme.
    if (!gameState.gameStarted) gameState.enterWorld(0);
    gameState.startOnboardingMeasure();
    if (!gameState.puzzleLoaded) gameState.loadPuzzle();
  }
  final enigmeState = EnigmeState(saveService: saveService, settings: appSettings, analytics: analytics);
  await enigmeState.restore();
  final defiState = DefiState(saveService: saveService, analytics: analytics);
  await defiState.restore();
  final leaderboardService = LeaderboardService();
  // Classement sur l'avancée (1.0.16) : état local chargé avant l'affichage
  // (l'interrupteur garde sa dernière valeur lue), serveur lu plus tard,
  // une fois Firebase prêt (voir _initBackgroundServices).
  final progressLeaderboard = ProgressLeaderboard(
    backend: FirestoreProgressLeaderboardBackend(),
    saveService: saveService,
    scoreSource: () => progressScoreOf(gameState),
    langSource: () => appSettings.locale,
    // Un seul pseudo : « Ton pseudo » de l'accueil.
    pseudoSource: () => appSettings.playerId,
    onPseudoChosen: appSettings.setPlayerId,
    analytics: analytics,
  );
  await progressLeaderboard.restore();
  gameState.onLevelSolved = progressLeaderboard.onLevelSolved;
  final multiplayerMatchmaking = MultiplayerMatchmakingService();
  final multiplayerState = MultiplayerState(
      saveService: saveService, matchmaking: multiplayerMatchmaking, settings: appSettings, analytics: analytics);
  await multiplayerState.restore();

  // Série de jours consécutifs joués (tous modes confondus) — récompense
  // câblée ici plutôt que dans StreakState pour éviter toute dépendance
  // croisée entre services (voir streak_state.dart).
  final streakState = StreakState(saveService: saveService);
  await streakState.restore();
  final reviewService = ReviewService();
  streakState.onMilestoneReached = (palier) {
    // Premier moment de vraie fidélité (3 jours de suite joués) : bon point
    // d'ancrage pour la demande d'avis native du store, une seule fois par
    // installation (voir consumeReviewRequestPending) — calendrier actif ou non.
    // Jamais pendant le tutoriel (1.0.16).
    if (palier == 3 && appSettings.consumeReviewRequestPending(inTutorial: gameState.inTutorial)) {
      reviewService.requestReview();
    }
    if (!kStreakCalendarEnabled) return; // calendrier en refonte : pas de récompense
    switch (palier) {
      case 3:
        gameState.grantJokers(hint: 1);
      case 7:
        gameState.grantJokers(redJoker: 1);
      case 14:
        gameState.grantJokers(reveal: 1, eliminate: 1, actor: 1, character: 1);
      case 28:
        // Cycle de 4 semaines complet : le bonus majeur habituel, triplé.
        gameState.grantJokers(redJoker: 3, reveal: 3, eliminate: 3, actor: 3, character: 3);
    }
  };
  if (kStreakCalendarEnabled) {
    // Bonus mineur : tout jour du cycle de 28 qui n'est pas un palier
    // ci-dessus (voir kStreakPaliers) — un joker Indice, le plus modeste des
    // jokers existants.
    streakState.onDailyReward = (_) => gameState.grantJokers(hint: 1);
    // Bonus supplémentaire, cumulé avec celui du jour, quand le jour réel
    // tombe sur un grand événement du cinéma (César, Oscars...) — voir
    // kCinemaEvents. En jokers pour l'instant, faute de monnaie dédiée.
    streakState.onCinemaEventReached = (_) => gameState.grantJokers(reveal: 1, eliminate: 1, actor: 1, character: 1);
  }
  defiState.streakState = streakState;
  defiState.grantJoker = ({required bool minor}) => gameState.grantRandomJoker(minor: minor);
  multiplayerState.streakState = streakState;

  final notificationService = NotificationService();
  // Énigme du jour (2.2.0) : la série du joueur et son rappel. Rappel accepté : il remplace celui du Défi de 18 h.
  final dailyRiddle = DailyRiddleState(saveService: saveService);
  await dailyRiddle.load();
  notificationService.dailyRiddleReminder = () => dailyRiddle.reminderOn
      ? (hour: dailyRiddle.reminderHour, solvedToday: dailyRiddle.solvedToday, streak: dailyRiddle.currentStreak)
      : null;
  notificationService.dailyRiddleReminderCut = () => dailyRiddle.reminderCut;
  // Case du calendrier de l'Avent trouvée le jour même : son rappel de 18 h
  // n'a plus lieu d'être.
  gameState.advent.onSolvedOnTime = notificationService.cancelAdventReminder;
  final cloudSyncService = CloudSyncService();

  // Plot Twisted 2 — Continent : progression sur la carte (sauvegarde à part)
  // et données de la carte (quelques dizaines de Ko de JSON, lus une fois).
  final mapProgress = MapProgress();
  await mapProgress.restore();
  ContinentData? continentData;
  try {
    continentData = await ContinentData.load(rootBundle);
  } catch (_) {
    // Rechargées par l'écran de la carte (qui affichera l'erreur s'il y en a une).
  }
  // Reprise de la progression v1 sur la carte (étude § 4.1), une seule fois,
  // avant toute énigme jouée sur la carte. La sauvegarde v1 n'est ni effacée
  // ni réécrite : la carte est calculée à partir d'elle. Sans données de carte
  // ce lancement-ci, elle sera faite au suivant. Jamais bloquante : une erreur
  // part à Crashlytics (voir _initBackgroundServices) et l'appli démarre.
  if (continentData != null && !mapProgress.v1Migrated) {
    final data = continentData;
    await guardV1Reprise(
        () => runV1Reprise(game: gameState, progress: mapProgress, data: data, analytics: analytics));
  }

  // Offre de bienvenue (2.2.0) : son état sur cet appareil. Éteinte tant que
  // Remote Config ne l'allume pas (voir _initBackgroundServices).
  final welcomeOffer = WelcomeOffer();
  await welcomeOffer.restore();

  final purchaseService = PurchaseService();
  purchaseService.onPurchaseComplete = (item) => deliverPurchase(item,
      gameState: gameState, adService: adService, analytics: analytics, welcomeOffer: welcomeOffer);
  // Achat restauré : le retrait des pubs revient, les jokers non (déjà
  // accordés lors de l'achat d'origine).
  purchaseService.onPurchaseRestored = (item) =>
      restorePurchase(item, gameState: gameState, adService: adService, welcomeOffer: welcomeOffer);
  // Comme Firebase/pubs/notifications plus bas : touche le réseau (Play
  // Billing/App Store) et peut être lent, en particulier tant que Play
  // Console n'a pas encore les produits configurés (voir PurchaseService) —
  // jamais question de faire attendre le joueur devant le splash natif pour
  // ça. `purchaseService` est déjà construit et fourni au widget tree ci-
  // dessous ; seul l'appel réseau proprement dit passe en arrière-plan.
  unawaited(purchaseService.init());

  runApp(CineDevinetteApp(
    adService: adService,
    gameState: gameState,
    purchaseService: purchaseService,
    appSettings: appSettings,
    enigmeState: enigmeState,
    defiState: defiState,
    leaderboardService: leaderboardService,
    multiplayerState: multiplayerState,
    notificationService: notificationService,
    streakState: streakState,
    saveService: saveService,
    cloudSyncService: cloudSyncService,
    progressLeaderboard: progressLeaderboard,
    mapProgress: mapProgress,
    continentData: continentData,
    welcomeOffer: welcomeOffer,
    dailyRiddle: dailyRiddle,
  ));

  // Tout ce qui suit touche le réseau (RGPD/pubs, Firebase, permission de
  // notifications) et peut être lent ou échouer selon la connexion — jamais
  // question de faire attendre le joueur devant un écran noir pour ça.
  // Volontairement non attendu ("fire and forget"), et volontairement
  // déclenché depuis _RootNavigator (onComplete de l'intro), pas ici : le
  // popup de consentement RGPD (UMP) est une fenêtre NATIVE Android, pas un
  // widget Flutter, elle s'affiche par-dessus l'écran actuel quel qu'il
  // soit — y compris par-dessus la vidéo d'intro encore en train de jouer
  // en dessous, la rendant invisible sans que rien ne semble "cassé" côté
  // Flutter. Un délai fixe ici serait fragile (calé sur un temps de
  // démarrage du moteur Flutter qui varie selon l'appareil) ; déclencher
  // au vrai onComplete de la vidéo est exact quel que soit ce temps.
}

Future<void> _initBackgroundServices({
  required bool adsSupported,
  required AdService adService,
  required NotificationService notificationService,
  required AppSettings appSettings,
  required AdventCalendar advent,
  required DefiState defiState,
  required bool alreadySucceeded,
  ProgressLeaderboard? progressLeaderboard,
  WelcomeOffer? welcomeOffer,
}) async {
  if (adsSupported) {
    // Classement de L'énigme de la semaine — jamais bloquant : une erreur
    // d'initialisation (pas de config sur cette plateforme, hors-ligne...)
    // ne doit jamais empêcher l'app de fonctionner.
    try {
      await Firebase.initializeApp();
      // RGPD : la collecte Analytics est coupée dès l'initialisation, et ne
      // sera réactivée plus bas qu'une fois le consentement obtenu (ou
      // confirmé non requis pour ce joueur) — jamais avant. Sans ça, les
      // évènements automatiques de Firebase (session_start, first_open...)
      // partiraient avant même que le joueur ait pu répondre au popup RGPD.
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(false);
      // Remontée automatique des crashs et erreurs non fatales — seulement
      // si Firebase a pu s'initialiser, jamais de dépendance dure dessus.
      // Toujours active (jamais soumise au consentement RGPD/pubs) : la
      // stabilité de l'app relève de l'intérêt légitime, pas du marketing.
      // Décision de studio (23/11) : une erreur Dart non rattrapée ne ferme
      // jamais l'app, elle est donc enregistrée NON fatale ; seuls les
      // plantages natifs comptent dans le taux « sans plantage ». Avant, une
      // PlatformException asynchrone chez un seul joueur (1.0.15) comptait
      // 23 « plantages ».
      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: false);
        return true;
      };
      // Reprise v1 du lancement tombée en erreur (B1) : remontée ici, une fois.
      final reprise = takeV1RepriseError();
      if (reprise != null) {
        unawaited(FirebaseCrashlytics.instance
            .recordError(reprise.error, reprise.stack, reason: 'v1_reprise', fatal: false));
      }
    } catch (_) {}
    // App Check : chaque appel Firestore porte une preuve qu'il vient du vrai
    // jeu installé depuis le store (Play Integrity sur Android, DeviceCheck
    // sur iPhone). Tant que l'application n'est pas imposée dans la console
    // Firebase, un jeton absent ne bloque rien : on active d'abord en mode
    // surveillance, puis on impose quand presque tous les joueurs ont cette
    // version. En debug, le fournisseur « debug » affiche dans les logs un
    // jeton à déclarer dans la console.
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
        appleProvider: kDebugMode ? AppleProvider.debug : AppleProvider.deviceCheck,
      );
    } catch (_) {}
    // Classement sur l'avancée : interrupteur (1 lecture), retrait en attente,
    // rattrapage d'un envoi manqué. Non attendu, jamais bloquant.
    if (progressLeaderboard != null) unawaited(progressLeaderboard.startup());
    // Interrupteurs à distance (offre de bienvenue) : non attendus, éteints
    // tant que Firebase n'a pas répondu.
    if (welcomeOffer != null) unawaited(loadRemoteFlags(welcomeOffer));

    // RGPD (UMP) — obligatoire pour les utilisateurs UE/UK/Suisse avant
    // toute requête publicitaire (détecté automatiquement par Google via
    // l'IP). Le même geste de consentement gouverne aussi Firebase
    // Analytics, plutôt que d'imposer un second popup distinct.
    //
    // Règle C7 du studio (1.0.16) : statut UMP lu sans fenêtre au lancement ;
    // déjà réglé, mesure et pubs démarrent tout de suite ; sinon la fenêtre
    // s'ouvre après la 1re énigme réussie, à la 1re vidéo demandée, ou au
    // secours (180 s de jeu). Non attendu : le jeu ne s'arrête pas dessus.
    unawaited(consentFlow(
      settled: adService.consentAlreadySettled,
      finish: () async {
        final canRequestAds = await adService.requestConsentAndPrepareAds();
        // Analytics : seulement si le joueur soumis au RGPD a accepté la
        // finalité « mesure » (TCF 1 + 8), voir TcfConsent. Ce qui attendait
        // en mémoire part (accord) ou est effacé (refus).
        await TcfConsent.applyToAnalytics(canRequestAds: canRequestAds);
        // Plafond de classification « T » appliqué avant le SDK et avant la
        // toute première requête (voir AdService.prepareSdk).
        if (canRequestAds && await adService.prepareSdk()) {
          adService.enableAds();
        }
      },
      log: (trigger, seconds) => adService.analytics.logConsentPrompt(trigger: trigger, seconds: seconds),
      playSeconds: () => ForegroundClock.instance.seconds,
      alreadySucceeded: alreadySucceeded,
    ));
    // Pas de rappels pendant le premier lancement : la permission est
    // demandée à la fin du tutoriel (voir NotificationService.askAndSchedule).
    // Pour les autres, elle suit le consentement comme avant.
    if (!appSettings.onboardingActive) await ConsentGate.instance.decided;
  }

  if (appSettings.onboardingActive) return;
  // Rappels locaux (Défi du jour, L'énigme de la semaine, cases du
  // calendrier de l'Avent) — replanifiés à chaque lancement plutôt que de
  // compter sur la persistance des alarmes après un redémarrage du
  // téléphone. Pas de réglage in-app pour les couper : un joueur qui n'en
  // veut pas passe par les paramètres système de l'app (comme
  // requestPermission() le lui propose déjà au 1er lancement).
  // Défi officiel déjà fait aujourd'hui : le rappel de 18 h est posé à partir
  // de demain ; et dès qu'il est terminé dans la session, il est reporté.
  defiState.onOfficielTermine = () => unawaited(notificationService.reporterRappelDefi(locale: appSettings.locale));
  await notificationService.askAndSchedule(
      locale: appSettings.locale, advent: advent, defiFaitAujourdhui: defiState.officielFaitAujourdhui);
}

class CineDevinetteApp extends StatelessWidget {
  final AdService adService;
  final GameState gameState;
  final PurchaseService purchaseService;
  final AppSettings appSettings;
  final EnigmeState enigmeState;
  final DefiState defiState;
  final LeaderboardService leaderboardService;
  final MultiplayerState multiplayerState;
  final NotificationService notificationService;
  final StreakState streakState;
  final SaveService saveService;
  final CloudSyncService cloudSyncService;

  /// Classement sur l'avancée (facultatif : absent, son entrée n'existe pas).
  final ProgressLeaderboard? progressLeaderboard;

  /// Progression et données du Continent. Facultatives : à défaut (tests), une
  /// progression vide est créée et la carte charge ses données.
  final MapProgress? mapProgress;
  final ContinentData? continentData;

  /// Offre de bienvenue. Facultative : à défaut (tests), une offre éteinte.
  final WelcomeOffer? welcomeOffer;

  /// Énigme du jour (2.2.0). Facultative : à défaut (tests), pas de bandeau sur la carte.
  final DailyRiddleState? dailyRiddle;
  const CineDevinetteApp({
    super.key,
    required this.adService,
    required this.gameState,
    required this.purchaseService,
    required this.appSettings,
    required this.enigmeState,
    required this.defiState,
    required this.leaderboardService,
    required this.multiplayerState,
    required this.notificationService,
    required this.streakState,
    required this.saveService,
    required this.cloudSyncService,
    this.progressLeaderboard,
    this.mapProgress,
    this.continentData,
    this.welcomeOffer,
    this.dailyRiddle,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: appSettings),
        ChangeNotifierProvider.value(value: gameState),
        ChangeNotifierProvider.value(value: enigmeState),
        ChangeNotifierProvider.value(value: defiState),
        ChangeNotifierProvider.value(value: multiplayerState),
        ChangeNotifierProvider.value(value: streakState),
        Provider(create: (_) => SoundService()),
        Provider.value(value: purchaseService),
        Provider.value(value: leaderboardService),
        Provider.value(value: notificationService),
        Provider.value(value: saveService),
        Provider.value(value: cloudSyncService),
        if (progressLeaderboard != null) ChangeNotifierProvider<ProgressLeaderboard>.value(value: progressLeaderboard!),
        ChangeNotifierProvider<MapProgress>(create: (_) => mapProgress ?? MapProgress()),
        ChangeNotifierProvider<WelcomeOffer>(create: (_) => welcomeOffer ?? WelcomeOffer()),
        if (dailyRiddle != null) ChangeNotifierProvider<DailyRiddleState>.value(value: dailyRiddle!),
        // La langue du jeu suit le réglage : la carte anglaise masque les
        // mini-zones fun sans question en anglais (sortie 2.0.0, B4).
        ProxyProvider2<MapProgress, AppSettings, ContinentGame>(
          update: (_, progress, settings, previous) =>
              (previous ?? ContinentGame(progress, data: continentData))..locale = settings.locale,
        ),
      ],
      child: Consumer<AppSettings>(
        builder: (context, settings, _) {
          AppTextStyles.useDyslexicFont = settings.dyslexicMode;
          return MaterialApp(
            // Version web de test : les pubs simulées s'ouvrent par ce navigateur.
            navigatorKey: kRootNavigatorKey,
            // Décision de Damien (30/11) : « Plot Twisted 2 » n'apparaît nulle part.
            title: 'Plot Twist(ed)',
            debugShowCheckedModeBanner: false,
            locale: Locale(settings.locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildAppTheme(isLight: settings.isLightTheme, dyslexicMode: settings.dyslexicMode),
            // Sur tablette, toute l'interface est d'abord agrandie (TabletScale),
            // puis mise en page comme sur un grand téléphone.
            // Icônes de la barre d'état selon le thème ; l'accueil jaune pose
            // sa propre région par-dessus.
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: settings.isLightTheme ? kStatusBarDarkIcons : kStatusBarLightIcons,
              child: Container(
                color: AppColors(settings.isLightTheme).bgDeep,
                child: TabletScale(
                  scale: tabletScaleFor(MediaQuery.of(context).size),
                  child: Builder(
                    builder: (context) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(settings.largeText ? 1.3 : 1.0),
                      ),
                      // Le jeu est pensé pour un écran de téléphone en portrait : au-delà
                      // d'une certaine largeur (tablette, écran dépliable), on centre le
                      // contenu dans une colonne de largeur raisonnable plutôt que de
                      // l'étirer bord à bord, avec le fond de la couleur du thème de
                      // part et d'autre.
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          // Continent : tous les écrans de la v1 encore
                          // accessibles prennent le gros plan flouté d'une région
                          // (le Cœur par défaut ; les îles choisissent le leur).
                          child: BackdropScope(image: regionBackdrop(0), child: child!),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            home: const WelcomeThanksHost(child: _RootNavigator()),
          );
        },
      ),
    );
  }
}

// Continent : après la vidéo d'intro, l'accueil est la carte (le parcours de
// mondes de la v1 n'est plus proposé ; ses énigmes sont jouées zone par zone
// depuis la carte, voir RiddleRunner). Seul le premier lancement d'un nouveau
// joueur (1.0.16, B1) passe d'abord par le tutoriel de 4 énigmes, puis arrive
// sur la carte (choix par défaut D9 de la version de test).
enum _Screen { intro, tutorial, continent }

class _RootNavigator extends StatefulWidget {
  const _RootNavigator();
  @override
  State<_RootNavigator> createState() => _RootNavigatorState();
}

class _RootNavigatorState extends State<_RootNavigator> with WidgetsBindingObserver {
  _Screen _screen = _Screen.intro;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Premier lancement (1.0.16, B1) : ni animation, ni carte, ni choix du
    // tutoriel — directement l'énigme 0-1. Un joueur existant garde l'intro
    // et arrive sur la carte.
    final settings = context.read<AppSettings>();
    if (settings.onboardingActive) {
      _screen = _Screen.tutorial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startBackgroundServices();
      });
    } else if (kWebTest) {
      // Version web de test : sans la vidéo d'intro (plus légère en 4G).
      _screen = _Screen.continent;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Android 11 peut retarder une alarme inexacte jusqu'à 75 % du délai
      // restant : on repose les rappels à chaque retour au premier plan.
      final game = context.read<GameState>();
      unawaited(context.read<NotificationService>().refreshOnResume(
          locale: context.read<AppSettings>().locale,
          advent: game.advent,
          defiFaitAujourdhui: context.read<DefiState>().officielFaitAujourdhui));
      // Boutique : le store qui n'avait pas répondu est réinterrogé (prix,
      // « Sans pub ») ; sur Android, un consommable livré dont la
      // consommation a échoué est reconsommé (jamais relivré).
      unawaited(context.read<PurchaseService>().reloadIfNeeded());
      // Interrupteurs à distance : relus (au plus une fois par heure), pour
      // qu'un interrupteur coupé ou allumé agisse sans attendre un lancement
      // à froid. Rien dans la version interne (voir _startBackgroundServices).
      final offer = context.read<WelcomeOffer?>();
      if (offer != null && !kInternalBuild) unawaited(refreshRemoteFlags(offer));
    }
    // Filet de sécurité : force l'écriture immédiate de la sauvegarde quand
    // l'app passe en arrière-plan ou se ferme, sans attendre le débounce.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      // Les 4 services utilisent le même débounce de 600ms avant écriture —
      // sans forcer les 4 ici, seul GameState était vidé sur le disque à
      // temps, exposant les 3 autres à une perte silencieuse si l'app est
      // tuée juste après une action (partie multijoueur, défi, énigme).
      context.read<GameState>().flushSave();
      context.read<EnigmeState>().flushSave();
      context.read<DefiState>().flushSave();
      context.read<MultiplayerState>().flushSave();
      context.read<MapProgress>().flushSave();
      // Sauvegarde cloud automatique, seulement si un compte est lié — un
      // joueur qui n'a jamais lié de compte ne doit jamais déclencher de
      // trafic réseau supplémentaire pour ça.
      final cloudSync = context.read<CloudSyncService>();
      if (cloudSync.isLinked) {
        context.read<SaveService>().readAllForBackup().then(cloudSync.backup);
      }
    }
  }

  bool _backgroundServicesStarted = false;

  /// Déclenché une seule fois, à la toute fin de l'intro (voir le
  /// commentaire dans main() sur pourquoi ce n'est pas lancé plus tôt).
  void _onIntroComplete() {
    if (!mounted) return;
    setState(() => _screen = _Screen.continent);
    _startBackgroundServices();
  }

  /// Fin du tutoriel du premier lancement (terminé, « J'ai déjà joué » ou
  /// menu) : la carte remplace le monde 1 de la v1.
  void _tutorialToContinent() {
    if (!mounted) return;
    final game = context.read<GameState>();
    // Quitter par le menu vaut « J'ai déjà joué » : sans ça, le premier
    // lancement resterait ouvert et les pubs bloquées pour toujours.
    if (context.read<AppSettings>().onboardingActive) game.skipOnboarding();
    setState(() => _screen = _Screen.continent);
  }

  void _startBackgroundServices() {
    if (_backgroundServicesStarted) return;
    _backgroundServicesStarted = true;
    // Version interne : ni Firebase, ni consentement, ni pubs, ni
    // notifications (le backend est celui de la vraie Plot Twist(ed)).
    if (kInternalBuild) return;
    final adsSupported =
        !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
    final game = context.read<GameState>();
    unawaited(_initBackgroundServices(
      adsSupported: adsSupported,
      adService: game.adService,
      notificationService: context.read<NotificationService>(),
      appSettings: context.read<AppSettings>(),
      advent: game.advent,
      defiState: context.read<DefiState>(),
      alreadySucceeded: game.hasWonAPuzzle,
      progressLeaderboard: context.read<ProgressLeaderboard?>(),
      welcomeOffer: context.read<WelcomeOffer?>(),
    ));
  }

  @override
  Widget build(BuildContext context) =>
      DailyReminderLink(ready: _screen == _Screen.continent, child: _buildScreen());

  Widget _buildScreen() {
    switch (_screen) {
      case _Screen.intro:
        return IntroTeaserScreen(onComplete: _onIntroComplete);
      case _Screen.tutorial:
        // Le tutoriel n'est pas une route poussée : sans ça, le bouton retour
        // d'Android fermerait l'app.
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _tutorialToContinent();
          },
          child: GameScreen(onBackToMenu: _tutorialToContinent, onTutorialDone: _tutorialToContinent),
        );
      case _Screen.continent:
        return const ContinentHome();
    }
  }
}

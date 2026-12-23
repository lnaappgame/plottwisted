import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../data/puzzles_data.dart';
import '../l10n/app_localizations.dart';
import '../models/joker.dart';
import '../models/puzzle.dart';
import '../services/app_settings.dart';
import '../services/consent_flow.dart';
import '../services/game_state.dart';
import '../services/notification_service.dart';
import '../services/review_service.dart';
import '../services/sound_service.dart';
import '../services/streak_state.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/answer_row.dart';
import '../widgets/blurred_backdrop.dart';
import '../widgets/ask_friend_link.dart';
import '../widgets/clapper_transition.dart';
import '../widgets/input_mode_tip_dialog.dart';
import '../widgets/joker_style.dart' show welcomeGiftLine;
import '../widgets/joker_bar.dart';
import '../widgets/joker_fx.dart';
import '../widgets/letter_pool.dart';
import '../widgets/mini_popup.dart';
import '../widgets/pitch_card.dart';
import '../widgets/result_overlay.dart';
import '../widgets/world_intro_overlay.dart';
import '../widgets/scifi_background.dart';
import 'shop_screen.dart';
import 'single_riddle.dart';

export 'single_riddle.dart';

class _MiniPopupSpec {
  final String text;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;
  _MiniPopupSpec({
    required this.text,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
  });
}

class GameScreen extends StatefulWidget {
  final VoidCallback onBackToMenu;

  /// Mode « énigme seule » (Plot Twisted 2 — Continent) : une seule énigme,
  /// déjà chargée par GameState.startSingle, lancée depuis la carte. Null :
  /// le parcours de mondes de la v1, inchangé.
  final SingleRiddleSetup? single;

  /// Continent : appelé à la fin du tutoriel (terminé ou « J'ai déjà joué »),
  /// à la place de l'écran du monde 1 de la v1. Null : comportement de la v1.
  final VoidCallback? onTutorialDone;
  const GameScreen({super.key, required this.onBackToMenu, this.single, this.onTutorialDone});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  // null = pas d'écran de monde affiché ; sinon 1 numéro (monde imposé,
  // COMMENCER) ou 2 numéros (choix du prochain monde).
  late List<int>? _pendingWorldChoice;
  bool _showResult = false;
  _MiniPopupSpec? _miniPopup;

  // Bonne réponse : le titre reste 1 s en surbrillance verte avant la
  // révélation (saisie bloquée pendant ce temps).
  bool _revealingAnswer = false;
  Timer? _revealTimer;

  // keepScrollOffset à false : un nouveau niveau repart toujours en haut,
  // même quand le plateau est reconstruit après l'écran de choix de monde.
  final ScrollController _scroll = ScrollController(keepScrollOffset: false);
  final JokerFx _fx = JokerFx();
  final ReviewService _review = ReviewService();

  // Jokers gagnés en fin de niveau ou de monde, montrés une fois le niveau
  // suivant affiché (leur étoile doit pouvoir rejoindre la barre de jokers).
  ({String? eyebrow, List<RewardGrant> grants})? _queuedReward;

  // Mode énigme seule : écran intercalé entre la bonne réponse et la
  // révélation (bonus « nom rouge »), null s'il n'y en a pas.
  Widget? _interlude;

  @override
  void initState() {
    super.initState();
    final game = context.read<GameState>();
    if (widget.single != null) {
      // Ni écran de monde, ni choix de monde : l'énigme est déjà chargée.
      _pendingWorldChoice = null;
      _showResult = game.hasPendingSolve && game.puzzleLoaded;
      if (!_showResult) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _checkIntroDialogsAfterLoad();
        });
      }
      return;
    }
    if (game.hasPendingSolve && game.puzzleLoaded) {
      // Niveau déjà trouvé, quitté avant « SUIVANT » (accueil ou app
      // fermée) : on rouvre sa révélation plutôt que de le faire refaire.
      _pendingWorldChoice = null;
      _showResult = true;
      return;
    }
    if (!game.puzzleLoaded && game.remainingLevels.isEmpty) {
      // Quitté sur l'écran de fin de monde, avant d'avoir choisi la suite :
      // on y revient, au lieu de recharger le dernier niveau déjà résolu.
      if (game.inTutorial) {
        game.enterWorld(1);
      } else if (game.worldChoiceOptions.isNotEmpty) {
        _pendingWorldChoice = game.worldChoiceOptions;
        return;
      } else {
        // Plus rien à proposer : c'est la fin du contenu. Surtout pas
        // [currentWorld] ci-dessous, qui ferait rejouer un monde déjà fini.
        game.markAllContentCompleted();
        _pendingWorldChoice = null;
        return;
      }
    }
    // Premier lancement : main() a déjà chargé l'énigme 0-1 (puzzleLoaded),
    // donc ni écran « Monde 0, indice de départ » ni fenêtre de règle.
    _pendingWorldChoice = game.puzzleLoaded ? null : [game.currentWorld.number];
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _scroll.dispose();
    _fx.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  // Dernière lettre posée : la page défile jusqu'à VALIDER s'il est sous le
  // bord de l'écran (titres sur deux lignes, petits téléphones).
  final GlobalKey _validateKey = GlobalKey();
  bool _gridWasFull = false;

  void _watchGridFull(GameState game) {
    final full = game.gridFull && !_revealingAnswer;
    if (full && !_gridWasFull) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _validateKey.currentContext;
        if (!mounted || target == null) return;
        Scrollable.ensureVisible(target,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      });
    }
    _gridWasFull = full;
  }

  void _flushQueuedReward() {
    final reward = _queuedReward;
    if (reward == null || !mounted) return;
    _queuedReward = null;
    _fx.reward(eyebrow: reward.eyebrow, grants: reward.grants);
  }

  /// Confirme l'écran de monde imposé (COMMENCER) ou le choix fait par le
  /// joueur, puis charge le premier puzzle du monde retenu.
  void _resolveWorldChoice(int chosenWorld) {
    // Un double-tap rapide sur une carte de choix (avant que le setState
    // ci-dessous ne fasse disparaître l'écran) appellerait chooseNextWorld()
    // deux fois de suite pour un seul choix réel, désynchronisant la
    // réserve/frontière de mondes — on l'ignore explicitement.
    if (!mounted || _pendingWorldChoice == null) return;
    final game = context.read<GameState>();
    // En mode "choix", il faut appliquer le choix — y compris quand il ne
    // reste qu'un seul monde à proposer (monde terminé, file vide). En mode
    // "imposé" (COMMENCER), le monde a déjà été entré par l'appelant.
    if (_pendingWorldChoice!.length > 1 || game.remainingLevels.isEmpty) {
      game.chooseNextWorld(chosenWorld);
    }
    setState(() => _pendingWorldChoice = null);
    _loadWithTutorialCheck();
  }

  void _loadWithTutorialCheck() {
    context.read<GameState>().loadPuzzle();
    setState(() {});
    _scrollToTop();
    _checkIntroDialogsAfterLoad(then: _flushQueuedReward);
  }

  /// Popups d'explication (orange/violet/tutoriel numéroté) à afficher une
  /// fois le nouveau puzzle déjà chargé — séparé de [_loadWithTutorialCheck]
  /// pour que la transition tutoriel 0-3→0-4 puisse charger le puzzle AVANT
  /// d'afficher son dialogue (sans quoi l'en-tête montrait déjà "Monde 0-4"
  /// pendant que le pitch/la grille affichés dessous restaient ceux de
  /// l'ancien niveau, le temps que la popup soit fermée) sans le recharger
  /// une seconde fois à la fermeture de cette popup. [then] est appelé
  /// une fois l'éventuelle popup fermée (ou tout de suite s'il n'y en a pas).
  void _checkIntroDialogsAfterLoad({VoidCallback? then}) {
    final game = context.read<GameState>();
    final t = AppLocalizations.of(context);
    // Explication à la première rencontre d'un nom orange/violet en partie
    // (indépendant du tutoriel guidé, peut survenir à tout moment du jeu).
    if (game.consumeOrangeIntroPending()) {
      _showTutorialDialog('',
          richSpans: [
            TextSpan(text: t.gameOrangeIntro1),
            TextSpan(
                text: t.colorOrange,
                style: const TextStyle(color: AppColors.orangeBright, fontWeight: FontWeight.w600)),
            TextSpan(text: t.gameOrangeIntro2),
            TextSpan(
                text: t.colorRed, style: const TextStyle(color: AppColors.crimsonBright, fontWeight: FontWeight.w600)),
            TextSpan(text: t.gameOrangeIntro3),
          ],
          onClose: then);
      return;
    }
    if (game.consumeVioletIntroPending()) {
      _showTutorialDialog('',
          richSpans: [
            TextSpan(text: t.gameVioletIntro1),
            TextSpan(
                text: t.colorPurple,
                style: const TextStyle(color: AppColors.violetBright, fontWeight: FontWeight.w600)),
            TextSpan(text: t.gameVioletIntro2),
          ],
          onClose: then);
      return;
    }

    // Premier lancement : la règle est écrite dans l'écran (voir
    // _OnboardingRuleLine), jamais en fenêtre.
    if (game.inTutorial && game.onboardingRuleLevel == null) {
      switch (game.currentLevelNumber) {
        case 1:
          _showTutorialDialog(t.gameTutorial1, onClose: then);
          return;
        case 2:
          _showTutorialDialog(t.gameTutorial2, onClose: then);
          return;
        case 3:
          _showTutorialDialog(t.gameTutorial3, onClose: then);
          return;
      }
    }
    if (then != null) WidgetsBinding.instance.addPostFrameCallback((_) => then());
  }

  void _showTutorialDialog(String message,
      {VoidCallback? onClose, List<InlineSpan>? richSpans, String? buttonLabel}) {
    final colors = AppColors(context.read<AppSettings>().isLightTheme);
    final t = AppLocalizations.of(context);
    final textStyle = AppTextStyles.body(size: 14, color: colors.cream).copyWith(height: 1.5);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: colors.bgPanel2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.gameDirectorLabel,
                  style: AppTextStyles.body(size: 11, weight: FontWeight.w700, color: AppColors.gold)),
              const SizedBox(height: 10),
              richSpans != null
                  ? RichText(text: TextSpan(style: textStyle, children: richSpans))
                  : Text(message, style: textStyle),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onClose?.call();
                  },
                  child: Text(buttonLabel ?? t.gameUnderstood,
                      style: AppTextStyles.display(size: 15, color: colors.cream)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  // ─── Pub : AdMob affiche sa propre interface plein écran, on ne bloque
  // jamais rien nous-mêmes — on attend juste que le SDK ait terminé. ───

  /// Bouton « Gagner un joker » : un joker tiré au hasard (voir
  /// [GameState.grantWeightedRandomJoker]).
  Future<void> _onWatchAdForJoker() async {
    final game = context.read<GameState>();
    if (game.inTutorial) return;
    // Double toucher : la vidéo du 1er est déjà en route (indicateur sur le
    // bouton) ; rien à lancer, ni « pub indisponible » à afficher.
    if (game.adService.rewardedInProgress.value) return;
    final earned = await game.adService.showRewardedAdForJoker();
    if (!mounted) return;
    if (earned) {
      _fx.reward(grants: [RewardGrant(game.grantWeightedRandomJoker(), 1)]);
    } else {
      _toast(AppLocalizations.of(context).commonAdUnavailable);
    }
  }

  /// Joker rouge épuisé : pub garantie pour 1 joker rouge, limitée à une
  /// fois par niveau concerné (voir [GameState.peutRegarderPubJokerRouge]) ;
  /// sinon, rappel des autres façons d'en obtenir.
  /// Conseil « tuiles ou clavier », une seule fois (voir [GameState.inputModeTipDue]),
  /// avec le choix du mode directement dans le pop-up.
  void _maybeShowInputModeTip() {
    final game = context.read<GameState>();
    final settings = context.read<AppSettings>();
    if (!game.inputModeTipDue) return;
    settings.markInputModeTipShown();
    // Pas de fermeture en touchant à côté : le joueur choisit un mode, et les
    // boutons ne répondent qu'après 3 s (voir InputModeTipDialog).
    showDialog(context: context, barrierDismissible: false, builder: (_) => const InputModeTipDialog());
  }

  /// « Révéler un mot » sur un titre d'un seul mot, la première fois : le
  /// joueur est prévenu qu'il ne dévoilera qu'un tiers des lettres et peut
  /// garder son joker. Retourne true pour l'utiliser quand même.
  Future<bool> _confirmRevealWordNerf() async {
    final game = context.read<GameState>();
    final settings = context.read<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    final use = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: colors.bgPanel2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.gold.withOpacity(0.6)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.nerfRevealWordTitle,
                  textAlign: TextAlign.center, style: AppTextStyles.display(size: 20, color: AppColors.goldBright)),
              const SizedBox(height: 12),
              Text(t.nerfRevealWordBody(game.revealWordNerfCount),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 14, color: colors.cream).copyWith(height: 1.5)),
              const SizedBox(height: 18),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(t.nerfRevealWordUse,
                    style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: colors.cream)),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(t.commonCancel, style: AppTextStyles.body(size: 13, color: colors.muted)),
              ),
            ],
          ),
        ),
      ),
    );
    // Prévenu une fois, qu'il ait utilisé le joker ou non.
    game.markRevealWordNerfExplained();
    return use ?? false;
  }

  Future<void> _onRedJokerEmpty() async {
    final game = context.read<GameState>();
    final t = AppLocalizations.of(context);
    if (game.inTutorial || !game.peutRegarderPubJokerRouge) {
      _toast(t.jokerRedLockedToast);
      return;
    }
    if (game.adService.rewardedInProgress.value) return; // double toucher
    final earned = await game.adService.showRewardedAdForJoker();
    if (!mounted) return;
    if (earned && game.peutRegarderPubJokerRouge) {
      game.grantRedJokerFromAd();
      _fx.reward(grants: const [RewardGrant(JokerKind.red, 1)]);
    } else if (!earned) {
      _toast(t.commonAdUnavailable);
    }
  }

  // ─── Mini-popup (3 échecs) ───
  void _offerAdForMinorBonus() {
    final t = AppLocalizations.of(context);
    setState(() {
      _miniPopup = _MiniPopupSpec(
        text: t.gameMinorBonusOffer,
        primaryLabel: t.gameWatchAd,
        onPrimary: () {
          setState(() => _miniPopup = null);
          _watchAdForMinorBonus();
        },
        secondaryLabel: t.gameNoThanks,
        onSecondary: () => setState(() => _miniPopup = null),
      );
    });
  }

  Future<void> _watchAdForMinorBonus() async {
    final game = context.read<GameState>();
    if (game.adService.rewardedInProgress.value) return; // double toucher
    final earned = await game.adService.showRewardedAdForJoker();
    if (!mounted) return;
    if (earned) {
      _fx.reward(grants: [RewardGrant(game.grantWeightedRandomJoker(), 1)]);
    }
  }

  // ─── Passer le niveau ───
  void _onPostponeLevel() {
    final game = context.read<GameState>();
    if (widget.single != null) {
      game.stashSingle();
      widget.single!.onSkip();
      return;
    }
    if (!game.canPostponeLevel) {
      _toast(AppLocalizations.of(context).gameSkipLastLevel);
      return;
    }
    game.skipCurrentLevel();
    setState(() {});
    _scrollToTop();
    _checkIntroDialogsAfterLoad();
  }

  /// Joker "Passer définitivement" : renvoie vers la boutique s'il n'y en a
  /// plus en stock, sinon demande confirmation (achat payant) avant de
  /// résoudre le niveau comme une bonne réponse.
  Future<void> _onSkipForGood() async {
    final game = context.read<GameState>();
    if (game.skipJokerCount <= 0) {
      showDialog(context: context, builder: (_) => const ShopScreen());
      return;
    }
    final colors = AppColors(context.read<AppSettings>().isLightTheme);
    final t = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.bgPanel2,
        content: Text(t.gameSkipForGoodConfirm,
            style: AppTextStyles.body(size: 14, color: colors.cream).copyWith(height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.commonCancel, style: AppTextStyles.body(size: 13, color: colors.muted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.gameSkipForGoodUse, style: AppTextStyles.display(size: 15, color: colors.cream)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (game.solveWithSkipJoker()) _showSolvedThenReveal();
  }

  /// Bonne réponse (trouvée ou via joker) : son, série du jour, puis 1 s de
  /// surbrillance verte du titre avant l'écran de révélation.
  void _showSolvedThenReveal() {
    final settings = context.read<AppSettings>();
    if (settings.sfxOn) context.read<SoundService>().playCorrect();
    context.read<StreakState>().recordAction();
    final single = widget.single;
    if (single != null) {
      final game = context.read<GameState>();
      single.onSolved(SingleRiddleResult(
        solved: true,
        withSkipJoker: game.solvedWithSkip,
        attempts: game.attemptRows.length,
        jokers: List.of(game.jokersUsed),
      ));
    }
    setState(() => _revealingAnswer = true);
    _revealTimer?.cancel();
    _revealTimer = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      final interlude = single?.interlude?.call(() {
        if (!mounted) return;
        setState(() {
          _interlude = null;
          _showResult = true;
        });
      });
      setState(() {
        _revealingAnswer = false;
        _interlude = interlude;
        _showResult = interlude == null;
      });
      // Trouvé du premier coup, sans joker : le joueur est content, c'est le
      // bon moment pour la demande d'avis du store (2 au plus, voir AppSettings).
      if (context.read<GameState>().isHappySolve && settings.consumeReviewRequestPending()) {
        _review.requestReview();
      }
    });
  }

  void _onValidate() {
    final game = context.read<GameState>();
    final settings = context.read<AppSettings>();
    final sound = context.read<SoundService>();
    final t = AppLocalizations.of(context);
    if (settings.vibrationsOn) HapticFeedback.lightImpact();
    final result = game.validate();
    switch (result) {
      case 'incomplete':
        _toast(t.gameIncomplete);
        break;
      case 'wrong':
        if (settings.sfxOn) sound.playWrong();
        _toast(t.gameWrong);
        if (!game.inTutorial && game.failStreak >= 3 && _miniPopup == null) {
          game.failStreak = 0;
          _offerAdForMinorBonus();
        }
        break;
      case 'solved':
        _showSolvedThenReveal();
        break;
    }
  }

  Future<void> _onNextLevel() async {
    // Double-tap guard, même principe que _resolveWorldChoice ci-dessus :
    // sans lui, un double-tap sur "FILM SUIVANT" appelle deux fois
    // advanceAfterSolve(), qui retire deux niveaux de la file au lieu d'un
    // (RangeError si c'était le dernier niveau du monde).
    if (!_showResult) return;
    final game = context.read<GameState>();
    final t = AppLocalizations.of(context);
    setState(() => _showResult = false);

    final single = widget.single;
    if (single != null) {
      // Énigme seule : pas de niveau suivant ni de choix de monde, la carte
      // décide de la suite. Pas de pub forcée entre deux énigmes : la carte en
      // montre une au retour après une zone conquise (ContinentAdPolicy).
      // Règle C7 (1.0.16) : comme dans la v1, la première énigme réussie ouvre
      // la fenêtre de consentement à la sortie de sa révélation.
      ConsentGate.instance.firstSuccess();
      game.finishSingle();
      single.onNext();
      return;
    }

    final wasTutorial = game.inTutorial;
    final mustAd = game.mustShowForcedAd;
    final settings = context.read<AppSettings>();
    final wasOnboarding = settings.onboardingActive;

    // Règle C7 : la première énigme réussie, à la sortie de son écran de
    // réussite, ouvre la fenêtre de consentement si elle n'a pas encore eu
    // lieu (sans effet une fois la réponse donnée).
    ConsentGate.instance.firstSuccess();
    // Fin du niveau 1-5 : moment de demande de note (2 au plus par installation).
    if (game.isLevel15End && settings.consumeReviewRequestPending(inTutorial: game.inTutorial)) {
      _review.requestReview();
    }

    final status = game.advanceAfterSolve();

    final minorKind = game.pendingMinorJokerLabel == null ? null : JokerKind.fromLabel(game.pendingMinorJokerLabel!);
    game.pendingMinorJokerLabel = null;
    if (minorKind != null) _queuedReward = (eyebrow: null, grants: [RewardGrant(minorKind, 1)]);

    if (wasOnboarding && status == 'tutorial-final-transition') {
      // Premier lancement : pas de fenêtre « tu as l'air prêt », on enchaîne
      // sur le dernier niveau du tutoriel.
      _loadWithTutorialCheck();
      return;
    }
    if (wasTutorial && status == 'tutorial-final-transition') {
      // Charge déjà le niveau 0-4 avant d'afficher le dialogue, pour que le
      // pitch/la grille dessous correspondent à l'en-tête ("Monde 0-4") dès
      // l'apparition de la popup plutôt que de montrer encore le niveau 0-3
      // jusqu'à sa fermeture.
      game.loadPuzzle();
      setState(() {});
      _scrollToTop();
      _showTutorialDialog(
        t.gameTutorialFinalTransition,
        onClose: _checkIntroDialogsAfterLoad,
      );
      return;
    }
    if (wasOnboarding && status == 'tutorial-complete') {
      // Premier lancement : fin du tutoriel et rendez-vous du lendemain. C'est
      // ici, après un vrai succès, que la permission de notifications est
      // demandée (jamais pendant la prise en main).
      // Une ligne de plus pour le cadeau de bienvenue crédité à l'instant (rien si le réglage à distance vaut 0).
      final gift = game.welcomeGift;
      final giftLine = gift == null ? '' : welcomeGiftLine(t, gift);
      _showTutorialDialog(
        giftLine.isEmpty ? t.onboardDone : '${t.onboardDone}\n\n$giftLine',
        buttonLabel: t.onboardContinue,
        onClose: () {
          game.enterWorld(1);
          unawaited(context
              .read<NotificationService>()
              .askAndSchedule(locale: settings.locale, advent: game.advent));
          _afterTutorial();
        },
      );
      return;
    }
    if (wasTutorial && status == 'tutorial-complete') {
      _showTutorialDialog(
        t.gameTutorialComplete,
        onClose: () {
          game.enterWorld(1);
          _afterTutorial();
        },
      );
      return;
    }

    if (mustAd) {
      await game.adService.showForcedAd();
      if (!mounted) return;
    }

    if (status.startsWith('world-choice') || status.startsWith('all-content-complete')) {
      final parts = status.split(':');
      final worldNumber = parts.length > 1 ? parts[1] : '';
      final majorLabel = parts.length > 2 ? parts[2] : '';
      final minorLabel = parts.length > 3 ? parts[3] : '';
      if (status.startsWith('all-content-complete')) {
        // Plus de plateau de jeu ensuite (page "prochainement") : pas
        // d'étoile possible, on garde le message simple.
        if (majorLabel.isNotEmpty && minorLabel.isNotEmpty) {
          _toast(t.gameWorldCompleteBoth(
              worldNumber, jokerLabelFor(majorLabel, game.locale), jokerLabelFor(minorLabel, game.locale)));
        } else if (majorLabel.isNotEmpty) {
          _toast(t.gameWorldCompleteMajor(worldNumber, jokerLabelFor(majorLabel, game.locale)));
        }
      } else {
        final grants = [
          for (final label in [majorLabel, minorLabel])
            if (JokerKind.fromLabel(label) case final kind?) RewardGrant(kind, 1),
        ];
        if (grants.isNotEmpty) _queuedReward = (eyebrow: t.gameWorldDone(worldNumber), grants: grants);
      }
    }
    if (status.startsWith('all-content-complete')) {
      // Pas de pop-up : la reconstruction déclenchée par setState() plus haut
      // affiche la page dédiée (voir build(), gate sur shouldShowComingSoonPage).
      return;
    }
    if (status.startsWith('world-choice')) {
      setState(() => _pendingWorldChoice = game.worldChoiceOptions);
      return;
    }
    _loadWithTutorialCheck();
  }

  /// « J'ai déjà joué » (premier lancement) : le joueur quitte le tutoriel pour
  /// le monde 1. Il retrouve le comportement de l'ancien « Passer au monde 1 ».
  void _onAlreadyPlayed() {
    final game = context.read<GameState>();
    if (!context.read<AppSettings>().onboardingActive || _showResult) return;
    game.skipOnboarding();
    // Un joueur qui revient n'a pas encore répondu au consentement : c'est le
    // bon moment (sans effet si la réponse est déjà donnée).
    ConsentGate.instance.firstSuccess();
    _afterTutorial();
  }

  /// Après le tutoriel : la carte du Continent si l'appelant la fournit,
  /// sinon l'écran du monde 1 de la v1.
  void _afterTutorial() {
    final done = widget.onTutorialDone;
    if (done != null) {
      done();
      return;
    }
    setState(() => _pendingWorldChoice = [1]);
  }

  /// Partage le pitch tel qu'affiché (noms et pastilles de couleur, jokers
  /// déjà joués compris) et la grille masquée du titre, sans la réponse.
  void _askFriend(BuildContext buttonContext, GameState game) {
    final t = AppLocalizations.of(context);
    final puzzle = game.currentPuzzle;
    final pitch = ShareService.pitchWithColors(
      puzzle.pitchTemplateFor(game.locale),
      game.displayFor('p1', game.p1State),
      game.p1State,
      p2: puzzle.hasP2 ? game.displayFor('p2', game.p2State) : null,
      c2: puzzle.hasP2 ? game.p2State : null,
    );
    ShareService.share(
      buttonContext,
      t.shareAskFriendText(pitch, ShareService.titleMask(puzzle.titleFor(game.locale)),
          ShareService.link(ShareService.sourceAskFriend)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameState>();
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    _watchGridFull(game);

    if (game.shouldShowComingSoonPage) {
      final t = AppLocalizations.of(context);
      return SciFiScaffold(
        baseColor: colors.bgDeep,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: widget.onBackToMenu,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: colors.bgPanel, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.menu, color: AppColors.goldBright, size: 18),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🎬', style: TextStyle(fontSize: 56)),
                        const SizedBox(height: 24),
                        Text(t.gameAllContentComplete,
                            textAlign: TextAlign.center, style: AppTextStyles.display(size: 22, color: colors.cream)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_pendingWorldChoice != null) {
      final worlds = _pendingWorldChoice!.map((n) {
        return n == 0
            ? GameWorld(
                number: 0, categoryLabel: AppLocalizations.of(context).gameTutorialCategory, puzzles: kTutorialPuzzles)
            : kWorlds.firstWhere((w) => w.number == n);
      }).toList();
      return SciFiScaffold(
        baseColor: colors.bgDeep,
        body: WorldIntroOverlay(
          worlds: worlds,
          colors: colors,
          onChoose: (n) => ClapperTransition.play(context, () => _resolveWorldChoice(n)),
        ),
      );
    }

    final single = widget.single;
    final body = SafeArea(
        child: Stack(
          children: [
            AbsorbPointer(
              absorbing: _revealingAnswer,
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          key: const ValueKey('gameBackButton'),
                          onTap: widget.onBackToMenu,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(color: colors.bgPanel, borderRadius: BorderRadius.circular(10)),
                            // Énigme seule : on revient à la carte, pas au menu.
                            child: Icon(single != null ? Icons.arrow_back : Icons.menu,
                                color: AppColors.goldBright, size: 18),
                          ),
                        ),
                        Expanded(
                          // Monde, niveau et difficulté : en tête du pitch
                          // (voir PitchCard), là où le joueur les voit.
                          child: Text('PLOT TWIST(ED)',
                              textAlign: TextAlign.center, style: AppTextStyles.display(size: 28)),
                        ),
                        const SizedBox(width: 36),
                      ],
                    ),
                    if (settings.onboardingActive && game.inTutorial)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _onAlreadyPlayed,
                          style: TextButton.styleFrom(
                              minimumSize: const Size(0, 28), padding: const EdgeInsets.symmetric(horizontal: 6)),
                          child: Text(AppLocalizations.of(context).onboardAlreadyPlayed,
                              style: AppTextStyles.body(size: 12, color: colors.muted)
                                  .copyWith(decoration: TextDecoration.underline)),
                        ),
                      ),
                    if (game.onboardingRuleLevel != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          switch (game.onboardingRuleLevel) {
                            1 => AppLocalizations.of(context).onboardRule1,
                            2 => AppLocalizations.of(context).onboardRule2,
                            _ => AppLocalizations.of(context).onboardRule3,
                          },
                          key: const ValueKey('onboarding-rule'),
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body(size: 14, weight: FontWeight.w600, color: colors.cream)
                              .copyWith(height: 1.4),
                        ),
                      ),
                    const SizedBox(height: 10),
                    PitchCard(fx: _fx),
                    // « Demander à un ami » : partage le pitch du niveau en cours.
                    if (game.inTutorial)
                      const SizedBox(height: 12)
                    else ...[
                      const SizedBox(height: 2),
                      AskFriendLink(onTap: (linkContext) => _askFriend(linkContext, game)),
                      const SizedBox(height: 4),
                    ],
                    AnswerRow(highlightSolved: _revealingAnswer, fx: _fx),
                    const SizedBox(height: 12),
                    LetterPool(fx: _fx, onTileTapped: _maybeShowInputModeTip),
                    const SizedBox(height: 12),
                    JokerBar(
                      fx: _fx,
                      onWatchAdForJoker: _onWatchAdForJoker,
                      onRedJokerEmpty: _onRedJokerEmpty,
                      confirmRevealWordNerf: _confirmRevealWordNerf,
                      singleJoker: game.inOnboardingIntro,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      key: _validateKey,
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => game.clearLastLetter(),
                            child: Text(AppLocalizations.of(context).commonClear,
                                style: AppTextStyles.display(size: 15, color: AppColors.gold)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                            onPressed: _onValidate,
                            child: Text(AppLocalizations.of(context).commonValidate,
                                style: AppTextStyles.display(size: 15, color: colors.cream)),
                          ),
                        ),
                      ],
                    ),
                    if (!game.inTutorial) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _onPostponeLevel,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(AppLocalizations.of(context).gameSkipLater,
                                    style:
                                        AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _onSkipForGood,
                              style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.goldBright)),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '⏭️ ${AppLocalizations.of(context).gameSkipForGood}'
                                  '${game.skipJokerCount > 0 ? ' (${game.skipJokerCount})' : ' 🛒'}',
                                  style: AppTextStyles.body(
                                      size: 12, weight: FontWeight.w700, color: AppColors.goldBright),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned.fill(child: JokerFxLayer(fx: _fx)),
            if (_interlude != null) Positioned.fill(child: _interlude!),
            if (_showResult)
              Positioned.fill(
                  child: ResultOverlay(onNext: _onNextLevel, nextLabel: single?.nextLabel(), gain: single?.gain?.call())),
            if (_miniPopup != null)
              MiniPopup(
                text: _miniPopup!.text,
                primaryLabel: _miniPopup!.primaryLabel,
                onPrimary: _miniPopup!.onPrimary,
                secondaryLabel: _miniPopup!.secondaryLabel,
                onSecondary: _miniPopup!.onSecondary,
                colors: colors,
              ),
          ],
        ),
      );
    // Énigme seule : la page reste celle de la v1, seul le fond change (gros
    // plan de la région, flouté et assombri).
    if (single?.background != null) {
      return BlurredBackdropScaffold(image: single!.background!, body: body);
    }
    return SciFiScaffold(baseColor: colors.bgDeep, body: body);
  }
}

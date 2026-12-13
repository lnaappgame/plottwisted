import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/soirees_data.dart';
import '../data/soiree_end_quotes.dart';
import '../data/soiree_pause_messages.dart';
import '../l10n/app_localizations.dart';
import '../services/analytics_service.dart';
import '../services/app_settings.dart';
import '../services/game_state.dart';
import '../services/share_service.dart';
import '../services/sound_service.dart';
import '../soiree/party_config.dart';
import '../soiree/party_connected_transport.dart';
import '../soiree/party_content.dart';
import '../soiree/party_engine.dart';
import '../soiree/party_referee.dart';
import '../soiree/party_room.dart';
import '../soiree/party_room_session.dart';
import '../soiree/party_rounds.dart';
import '../soiree/party_rules.dart';
import '../theme/app_theme.dart';
import '../widgets/scifi_background.dart';
import '../widgets/party_dice.dart';
import '../widgets/party_fake_ad.dart';
import '../widgets/party_joke_ad.dart';
import '../widgets/soiree_anim.dart';
import '../widgets/soiree_widgets.dart';

const _kLetters = ['A', 'B', 'C', 'D'];

/// Une soirée connectée, sur le téléphone d'un joueur : le salon d'attente
/// (code, joueurs, équipes), puis la partie telle que SON rôle doit la
/// voir (buzzer de son équipe, question du lecteur, touches A B C D,
/// validation ✓ ✗, dés et lettres de la finale), et la fin.
///
/// Aucune pub dans ce mode : l'écran n'appelle jamais AdService.
/// Joue la pub d'une question de la manche 2 et renvoie son issue : `shown`,
/// `closed`, `failed` ou `skipped`. Remplaçable dans les tests.
typedef PartyAdRunner = Future<String> Function(BuildContext context);

class SoireeRoomScreen extends StatefulWidget {
  final PartyRoomSession session;

  /// Soirée jouée ; par défaut celle du salon (champ `content`), la même
  /// sur tous les téléphones.
  final SoireeContent? content;

  /// Lance la pub de la manche 2 (par défaut : la vraie interstitielle, ou une
  /// fausse pub de test sur le web).
  final PartyAdRunner? adRunner;

  const SoireeRoomScreen({super.key, required this.session, this.content, this.adRunner});

  @override
  State<SoireeRoomScreen> createState() => _SoireeRoomScreenState();
}

class _SoireeRoomScreenState extends State<SoireeRoomScreen> {
  PartyRoomSession get session => widget.session;
  late AnalyticsService _analytics;

  PartyEngine? _engine;
  ConnectedPartyTransport? _transport;
  PartyReferee? _referee;
  int _engineGame = 0;
  Timer? _ticker;

  // État d'affichage seulement (jamais dans le moteur).
  bool _bonus = false;
  int? _timeoutSentFor;

  bool _starting = false;
  int _errorUntil = 0;

  /// Mesure (hôte seulement) : durée de la partie, connue à la fin.
  int? _partySeconds;
  bool _endLogged = false;

  @override
  void initState() {
    super.initState();
    _analytics = context.read<GameState>().analytics;
    session.addListener(_onSession);
    _syncGame();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    session.removeListener(_onSession);
    if (_engine?.stage == PartyStage.end) _logEnd(rematch: false);
    _closeGame();
    // L'hôte qui s'en va ferme la soirée pour tout le monde.
    unawaited(session.dispose());
    super.dispose();
  }

  void _onSession() {
    if (!mounted) return;
    _syncGame();
    setState(() {});
  }

  /// Ouvre la partie en cours du salon (première partie ou revanche).
  void _syncGame() {
    final room = session.room;
    if (session.ended || room.status != RoomStatus.playing || room.game == _engineGame) return;
    _closeGame();
    final transport = session.openGame();
    final engine = PartyEngine.fromContent(widget.content ?? soireeForRoom(room.content), room.config, transport,
        teamSizes: [for (var t = 0; t < room.config.teamCount; t++) session.membersOfTeam(t).length]);
    transport.attach(engine);
    transport.onError = (_) => _errorUntil = DateTime.now().millisecondsSinceEpoch + 5000;
    _engine = engine;
    _transport = transport;
    _referee = transport.referee;
    _engineGame = room.game;
    _partySeconds = null;
    _endLogged = false;
    _bonus = false;
    _timeoutSentFor = null;

    _revealSoundFor = null;
    _adFor = null;
    _adsShown = 0;
    if (session.isHost) {
      // Mesure : une seule fois par partie, par l'hôte.
      engine.onRoundEnd = (round, seconds) => _analytics.logPartyRound(round: round, seconds: seconds);
      engine.onPartyEnd = (seconds) => _partySeconds = seconds;
      _analytics.logPartyStart(
        mode: PartyLink.connected.name,
        teams: room.config.teamCount,
        players: room.config.players,
        family: room.config.family,
      );
      engine.startParty();
    }
    engine.addListener(_onEngine);
  }

  void _closeGame() {
    final engine = _engine;
    final transport = _transport;
    _engine = null;
    _transport = null;
    _referee = null;
    if (engine != null) {
      engine.removeListener(_onEngine);
      unawaited(engine.dispose());
    }
    if (transport != null) unawaited(transport.close());
  }

  int? _jokeAdLogged;

  /// Mesure `party_fake_ad {id}` : une fois par page de pub pour rire, par le
  /// téléphone du pilote seulement (pas un par joueur).
  void _logJokeAd() {
    final e = _engine;
    final ad = e?.fakeAd;
    if (e == null || ad == null || _jokeAdLogged == e.finishedRoundNumber) return;
    _jokeAdLogged = e.finishedRoundNumber;
    if (PartyReferee.canPilot(session.me, isHost: session.isHost)) unawaited(_analytics.logPartyFakeAd(id: ad.id));
  }

  void _onEngine() {
    _soundOnReveal();
    _logJokeAd();
    _maybeShowAd();
    if (mounted) setState(() {});
  }

  int? _revealSoundFor;

  /// Manche 2 : un son court quand la réponse est montrée (bonne : le son de
  /// victoire de PT, mauvaise : son d'erreur de PT ; aucun nouveau fichier).
  void _soundOnReveal() {
    final e = _engine;
    if (!mounted || e == null || e.stage != PartyStage.round2 || e.intro) return;
    final r = e.choiceRound;
    if (r.step != ChoiceStep.revealed || r.chosen == null || _revealSoundFor == r.index) return;
    _revealSoundFor = r.index;
    if (!context.read<AppSettings>().sfxOn) return;
    final sound = context.read<SoundService>();
    r.answeredRight ? sound.playCorrect() : sound.playWrong();
  }

  /// Ce qui dépend du temps : mots du pitch, 10 s du ping-pong, compte à
  /// rebours et lettres de la finale. L'hôte déclare aussi la fin des 10 s.
  void _tick() {
    final e = _engine;
    if (!mounted || e == null) return;
    if (e.corrections.isNotEmpty && e.now - e.corrections.last.atMs < 6500) setState(() {});
    if (e.between) return;
    switch (e.stage) {
      case PartyStage.round1:
        if (!e.pitchRound.resolved) setState(() {});
      case PartyStage.round3:
        final r = e.pingPongRound;
        if (r.themeOver || r.awaitingStart || e.held) return;
        setState(() {});
        // Une petite seconde de grâce pour les validateurs, puis le temps
        // écoulé compte comme un raté. Seul l'hôte l'envoie.
        if (session.isHost && e.now >= r.turnStartMs + r.turnMs + 800 && _timeoutSentFor != r.turnStartMs) {
          _timeoutSentFor = r.turnStartMs;
          e.timeout(r.currentTeam);
        }
      case PartyStage.round2:
        final c = e.choiceRound;
        if (c.adsEnabled && c.step == ChoiceStep.reading && e.now < c.adStartMs + PartyRules.partyAdTimeoutMs + 1200) setState(() {});
      case PartyStage.finale:
        final f = e.finaleRound;
        if (f is DiceFinal && f.step == DiceStep.racing) setState(() {});
      default:
        break;
    }
  }

  // ─── Actions ───

  // ─── Pubs de la manche 2 ───

  int? _adFor;
  int _adsShown = 0;

  Future<String> _defaultAd(BuildContext context) async {
    if (kIsWeb) {
      // Sur le web, AdMob n'existe pas : une fausse pub pour tester le déroulé.
      final t = AppLocalizations.of(context);
      await Navigator.of(context).push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PartyFakeAd(title: t.partyAdTestTitle, body: t.partyAdTestBody, closeLabel: t.partyAdClose),
      ));
      return 'closed';
    }
    return context.read<GameState>().adService.showPartyAd();
  }

  /// À chaque question de la manche 2, les joueurs des équipes non interrogées
  /// voient une pub (3 au plus par téléphone) ; chaque téléphone signale
  /// « pub terminée » dans tous les cas (échec, refus, délai de 45 s compris).
  void _maybeShowAd() {
    final e = _engine;
    final team = session.me?.gm ?? true ? null : session.me?.team;
    if (!mounted || e == null || team == null || e.stage != PartyStage.round2 || e.between || e.held) return;
    final r = e.choiceRound;
    if (!r.adsEnabled || r.step != ChoiceStep.reading || r.targetTeam == team || _adFor == r.index) return;
    _adFor = r.index;
    unawaited(_runAd(e, r.index, team));
  }

  Future<void> _runAd(PartyEngine e, int question, int team) async {
    var result = 'skipped';
    if (_adsShown < PartyRules.partyAdsPerPhone) {
      _adsShown++;
      try {
        result = await (widget.adRunner ?? _defaultAd)(context)
            .timeout(Duration(milliseconds: PartyRules.partyAdTimeoutMs), onTimeout: () => 'timeout');
      } catch (_) {
        result = 'failed';
      }
    }
    _analytics.logPartyAd(round: 2, result: result);
    if (!mounted) return;
    // Une pub refusée, absente ou en échec compte comme terminée tout de suite.
    if (_engine == e && e.stage == PartyStage.round2) e.adDone(team);
  }

  // ─── Manche 2 : confirmation du choix ───

  int? _pendingChoice;
  int? _pendingFor;

  /// Un appui sur A, B, C ou D : on demande confirmation avant d'envoyer.
  void _pickChoice(int question, int choice) => setState(() {
        _pendingFor = question;
        _pendingChoice = choice;
      });

  void _clearChoice() => setState(() => _pendingChoice = null);

  /// « Oui » : seule la confirmation envoie le choix.
  void _confirmChoice(int team, int choice) {
    setState(() => _pendingChoice = null);
    _engine?.choose(team, choice);
  }

  // ─── Panneau du MJ ───

  void _openScoreSheet() {
    final e = _engine;
    if (e == null) return;
    final colors = AppColors(context.read<AppSettings>().isLightTheme);
    final t = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.bgPanel2,
      isScrollControlled: true,
      builder: (_) => _ScoreAdjustSheet(engine: e, teams: session.room.config.teams, title: t.partyScoreFixTitle, closeLabel: t.partyClose),
    );
  }

  Future<void> _confirmEndRound() async {
    final e = _engine;
    if (e == null) return;
    final t = AppLocalizations.of(context);
    final colors = AppColors(context.read<AppSettings>().isLightTheme);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgPanel2,
        title: Text(t.partyEndRoundNow, style: AppTextStyles.display(size: 22)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.settingsCancel)),
          TextButton(
            key: const ValueKey('partyEndRoundConfirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.partyYes),
          ),
        ],
      ),
    );
    if (ok == true) e.endRound();
  }

  /// Les règles de la manche en cours, par-dessus le jeu, sans pause.
  void _openRules() {
    final e = _engine;
    if (e == null) return;
    final settings = context.read<AppSettings>();
    final colors = AppColors(settings.isLightTheme);
    final t = AppLocalizations.of(context);
    final view = _RoomView(this, t, colors, settings);
    final number = (e.between && e.outro == 0 ? e.round?.number : e.round?.number) ?? 1;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.bgPanel2,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('partyRulesSheet'),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.partyRulesTitle, style: AppTextStyles.display(size: 26, color: AppColors.goldBright)),
              const SizedBox(height: 10),
              view.bulletList(number),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startGame() async {
    setState(() => _starting = true);
    try {
      await session.startGame();
    } catch (_) {
      _errorUntil = DateTime.now().millisecondsSinceEpoch + 5000;
    }
    if (mounted) setState(() => _starting = false);
  }

  void _logEnd({required bool rematch}) {
    if (!session.isHost || _endLogged || _partySeconds == null) return;
    _endLogged = true;
    _analytics.logPartyEnd(seconds: _partySeconds!, rematch: rematch);
  }

  Future<void> _rematch() async {
    _logEnd(rematch: true);
    await _startGame();
  }

  Future<void> _leave() async {
    _logEnd(rematch: false);
    await session.leave();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmQuit() async {
    if (session.ended) {
      Navigator.of(context).pop();
      return;
    }
    final t = AppLocalizations.of(context);
    final colors = AppColors(context.read<AppSettings>().isLightTheme);
    final quit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgPanel2,
        title: Text(t.partyQuitTitle, style: AppTextStyles.display(size: 20)),
        content: Text(session.isHost ? t.partyRoomQuitHostBody : t.partyRoomQuitGuestBody,
            style: AppTextStyles.body(size: 14, color: colors.cream)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.settingsCancel)),
          TextButton(
            key: const ValueKey('partyQuitConfirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.partyQuitConfirm, style: const TextStyle(color: AppColors.redBright)),
          ),
        ],
      ),
    );
    if (quit == true && mounted) await _leave();
  }

  void _judge({required bool correct}) {
    final settings = context.read<AppSettings>();
    if (settings.sfxOn) {
      final sound = context.read<SoundService>();
      correct ? sound.playCorrect() : sound.playWrong();
    }
    _engine?.judge(correct: correct, bonus: _bonus);
    _bonus = false;
  }

  void _setBonus(bool value) => setState(() => _bonus = value);

  void _buzz(int team) {
    if (context.read<AppSettings>().vibrationsOn) HapticFeedback.heavyImpact();
    _engine?.buzz(team);
  }

  void _share(BuildContext buttonContext) {
    final e = _engine;
    if (e == null) return;
    final t = AppLocalizations.of(context);
    final ranks = e.ranks;
    final teams = e.config.teams;
    final ranking = ShareService.partyRanking([
      for (final team in e.standings) (name: teams[team].name, score: e.scores[team], rank: ranks[team]),
    ]);
    ShareService.share(buttonContext, t.partyShareText(teams.length, ranking, ShareService.link(ShareService.sourceParty)));
    _analytics.logShare(content: 'party_score');
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    final view = _RoomView(this, t, colors, settings);
    final Widget body;
    if (session.ended) {
      body = view.ended();
    } else if (_engine == null || session.room.status != RoomStatus.playing) {
      body = view.lobby();
    } else {
      body = view.game();
    }
    return PopScope(
      canPop: session.ended,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmQuit();
      },
      child: SciFiScaffold(baseColor: colors.bgDeep, body: SafeArea(child: body)),
    );
  }
}

/// Construction des vues (regroupées pour partager le contexte : salon,
/// moteur, rôle du joueur, textes, couleurs).
class _RoomView {
  _RoomView(this.s, this.t, this.colors, this.settings);

  final _SoireeRoomScreenState s;
  final AppLocalizations t;
  final AppColors colors;
  final AppSettings settings;

  PartyRoomSession get session => s.session;
  PartyEngine get e => s._engine!;
  PartyReferee get referee => s._referee!;
  PartyMember? get me => session.me;
  /// Mon équipe, ou null pour le MJ dédié.
  int? get myTeam => (me?.gm ?? true) ? null : me?.team;
  bool get isGm => me?.gm ?? false;
  bool get canPilot => PartyReferee.canPilot(me, isHost: session.isHost);
  List<PartyTeam> get teams => session.room.config.teams;
  String teamName(int team) => teams[team].name;

  /// Celui qui mène la partie, pour « En attente de … ».
  String get pilotName => session.gm?.name ?? session.room.hostName;

  // ─── Éléments communs ───

  Text body(String text, {double size = 14, Color? color, FontWeight weight = FontWeight.w400, TextAlign? align, Key? key}) =>
      Text(text,
          key: key,
          textAlign: align ?? TextAlign.center,
          style: AppTextStyles.body(size: size * 1.25, weight: weight, color: color ?? colors.cream).copyWith(height: 1.35));

  Widget panel(Widget child, {Color? border}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.bgPanel.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border ?? AppColors.gold.withValues(alpha: 0.35)),
        ),
        child: child,
      );

  Widget scrollable(List<Widget> children) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget closeButton() => InkWell(
        key: const ValueKey('partyQuit'),
        onTap: s._confirmQuit,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: colors.bgPanel, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.close, color: AppColors.goldBright, size: 16),
        ),
      );

  String roundLabel(int number) => number == 4 ? t.partyFinalLabel : t.partyRoundLabel(number);

  String roundName(int number) => switch (number) {
        1 => t.partyRound1Name,
        2 => t.partyRound2Name,
        3 => t.partyRound3Name,
        _ => e.finaleRound is DiceFinal ? t.partyDiceName : t.partyFinalName,
      };

  Widget header(int roundNumber, String progress) => Row(
        children: [
          closeButton(),
          Expanded(
            child: Text('${roundLabel(roundNumber)} · ${roundName(roundNumber).toUpperCase()}',
                textAlign: TextAlign.center, style: AppTextStyles.display(size: 16)),
          ),
          SizedBox(
            width: 44,
            child: Text(progress,
                textAlign: TextAlign.right,
                style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: colors.muted)),
          ),
        ],
      );

  /// Qui je suis : prénom, équipe (pastille de couleur) ou MJ.
  Widget meChip() {
    final m = me;
    if (m == null) return const SizedBox.shrink();
    final team = myTeam;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: team == null ? AppColors.gold : partyTeamColor(teams[team]),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            team == null ? t.partyMeGm(m.name) : t.partyMeTeam(m.name, teamName(team)),
            key: const ValueKey('partyMe'),
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: colors.muted),
          ),
        ),
      ],
    );
  }

  Widget banners() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return Column(
      children: [
        if (session.hostLate)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: body(t.partyHostLate,
                key: const ValueKey('partyHostLate'), size: 12, weight: FontWeight.w800, color: AppColors.orange),
          ),
        if (s._errorUntil > now)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: body(t.partyErrorNetwork, size: 12, weight: FontWeight.w800, color: AppColors.redBright),
          ),
      ],
    );
  }

  Widget scores({int? highlight}) => PartyScoreStrip(teams: teams, scores: e.scores, highlight: highlight);

  List<Widget> top(int roundNumber, String progress, {int? highlight}) => [
        header(roundNumber, progress),
        const SizedBox(height: 4),
        meChip(),
        const SizedBox(height: 6),
        banners(),
        scores(highlight: highlight),
        const SizedBox(height: 12),
      ];

  Widget nextButton() => canPilot
      ? PartyButton(buttonKey: const ValueKey('partyNext'), label: t.partyNext, onPressed: e.next)
      : body(t.partyWaitPilot(pilotName), size: 12, color: colors.muted);

  Widget skipButton(String label, {Key key = const ValueKey('partySkip')}) => canPilot
      ? Center(
          child: TextButton(
            key: key,
            onPressed: e.skip,
            child: Text(label, style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: colors.muted)),
          ),
        )
      : const SizedBox.shrink();

  Widget judgeButtons() => Row(
        children: [
          Expanded(
            child: PartyButton(
              buttonKey: const ValueKey('partyRight'),
              label: t.partyRight,
              color: AppColors.green,
              onPressed: () => s._judge(correct: true),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PartyButton(
              buttonKey: const ValueKey('partyWrong'),
              label: t.partyWrong,
              color: AppColors.red,
              onPressed: () => s._judge(correct: false),
            ),
          ),
        ],
      );

  String get judgeHint => t.partyJudgeGm;

  /// « En cas de doute, le maître du jeu (ou l'équipe adverse) tranche. »
  Widget judgeCall() => body(t.partyJudgeCall, key: const ValueKey('partyJudgeCall'), size: 11, color: colors.muted);

  Widget pitchCard(PitchQuestion q, int shown) => panel(
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80),
          child: PartyPitchText(
            key: const ValueKey('partyPitch'),
            question: q,
            shown: shown,
            colors: colors,
            colorblind: settings.colorblindMode,
          ),
        ),
      );

  Widget answerBlock(PitchQuestion q, {bool actor = false}) => Column(
        children: [
          Text(q.answerLine, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22)),
          if (q.alsoAccepted.isNotEmpty) body(t.partyAcceptedAlso(q.alsoAccepted.join(", ")), size: 13, color: colors.muted),
          if (q.redName != null && actor && !q.bonusIsActor) body(t.partyRedNameActor(q.redName!, q.redActor ?? ''), size: 13),
          if (q.redName != null && q.bonusIsActor)
            body(t.partyRedNameActorBonus(q.redName!, q.redActor!), size: 13)
          else if (q.redName != null && q.redFilm != null)
            body(t.partyRedNameFrom(q.redName!, q.redFilm!), size: 13),
        ],
      );

  /// Le gros buzzer de mon équipe, plein écran en largeur.
  Widget myBuzzer(int team, {required bool enabled, required bool locked}) {
    final teamData = teams[team];
    final color = partyTeamColor(teamData);
    final ink = partyTeamInk(teamData);
    return Listener(
      key: const ValueKey('partyMyBuzzer'),
      // Le buzz part dès que le doigt touche l'écran.
      onPointerDown: enabled ? (_) => s._buzz(team) : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.35,
        child: Container(
          height: 150,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.black26, width: 3),
            boxShadow: [if (enabled) BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 18, spreadRadius: 2)],
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(locked ? t.partyLocked : t.partyBuzz, style: AppTextStyles.display(size: 48, color: ink)),
                  Text(teamData.name, style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Fin de soirée imposée (hôte parti) ───

  Widget ended() => scrollable([
        const SizedBox(height: 60),
        const Text('🎬', textAlign: TextAlign.center, style: TextStyle(fontSize: 48)),
        const SizedBox(height: 16),
        body(
          session.endReason == PartyEndReason.hostGone ? t.partyEndedHostGone : t.partyEndedHostLeft,
          key: const ValueKey('partyEndedMessage'),
          size: 18,
          weight: FontWeight.w800,
        ),
        const SizedBox(height: 28),
        PartyButton(
          buttonKey: const ValueKey('partyHome'),
          label: t.partyHome,
          onPressed: () => Navigator.of(s.context).pop(),
        ),
      ]);

  // ─── Salon d'attente ───

  Widget lobby() {
    final room = session.room;
    final problem = session.startProblem;
    final members = session.members;
    return scrollable([
      Row(
        children: [
          closeButton(),
          Expanded(child: Text(t.partyTitle, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22))),
          const SizedBox(width: 32),
        ],
      ),
      const SizedBox(height: 14),
      banners(),
      Text(t.partyCodeLabel,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: AppColors.gold).copyWith(letterSpacing: 2)),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          room.code,
          key: const ValueKey('partyRoomCode'),
          style: AppTextStyles.display(size: 72, color: AppColors.goldBright).copyWith(letterSpacing: 18),
        ),
      ),
      body(t.partyRoomCodeHelp, size: 12, color: colors.muted),
      Center(child: _RoomQrCode(code: room.code, caption: t.partyRoomQrHelp, captionColor: colors.muted)),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Text(t.partyTeams,
                style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: AppColors.gold)
                    .copyWith(letterSpacing: 1.5)),
          ),
          Text(t.partyRoomPlayers(members.length),
              key: const ValueKey('partyRoomCount'),
              style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: colors.muted)),
        ],
      ),
      const SizedBox(height: 4),
      body(t.partyRoomTapTeam, size: 12, color: colors.muted, align: TextAlign.left),
      const SizedBox(height: 8),
      for (var i = 0; i < teams.length; i++) ...[
        teamCard(i),
        const SizedBox(height: 8),
      ],
      gmCard(),
      const SizedBox(height: 8),
      body(t.partyRoomWhoGmHelp, size: 12, color: colors.muted),
      const SizedBox(height: 6),
      body(t.partyRulesJudging, key: const ValueKey('partyRulesJudging'), size: 12, color: colors.muted),
      const SizedBox(height: 18),
      if (session.isHost) ...[
        if (problem != null) ...[
          body(
            switch (problem.problem) {
              PartyStartProblem.emptyTeam => t.partyRoomProblemTeam(teamName(problem.team!)),
              PartyStartProblem.tooFewPlayers => t.partyRoomProblemNeedMore(problem.team ?? 1),
              PartyStartProblem.noGm => t.partyRoomProblemNoGm,
              PartyStartProblem.tooManyPlayers => t.partyRoomProblemTooMany,
              PartyStartProblem.noTeam => t.partyRoomProblemNoTeam,
            },
            key: const ValueKey('partyRoomProblem'),
            size: 12,
            weight: FontWeight.w700,
            color: AppColors.redBright,
          ),
          const SizedBox(height: 8),
        ],
        PartyButton(
          buttonKey: const ValueKey('partyRoomStart'),
          label: t.partyStart,
          onPressed: problem == null && !s._starting ? s._startGame : null,
        ),
      ] else
        body(t.partyRoomWaitHost(room.hostName), key: const ValueKey('partyRoomWait'), size: 14, weight: FontWeight.w700),
    ]);
  }

  String memberLabel(PartyMember m) => m.uid == session.uid ? t.partyRoomYou(m.name) : m.name;

  Widget teamCard(int i) {
    final team = teams[i];
    final color = partyTeamColor(team);
    final mine = !isGm && me?.team == i;
    final players = session.membersOfTeam(i);
    return InkWell(
      key: ValueKey('partyRoomTeam$i'),
      onTap: mine ? null : () => session.chooseTeam(i),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.bgPanel.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: mine ? AppColors.goldBright : color.withValues(alpha: 0.7), width: mine ? 2.5 : 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(team.name,
                      style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: colors.cream)),
                ),
                if (mine) const Icon(Icons.check_circle, color: AppColors.goldBright, size: 18),
              ],
            ),
            const SizedBox(height: 6),
            if (players.isEmpty)
              Text(t.partyRoomEmptyTeam, style: AppTextStyles.body(size: 12, color: colors.muted))
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in players)
                    GestureDetector(
                      key: ValueKey('partyMakeGm_${m.uid}'),
                      onTap: session.isHost ? () => session.makeGm(m.uid) : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
                        child: Text(memberLabel(m),
                            style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: partyTeamInk(team))),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget gmCard() {
    final gm = session.gm;
    final mine = isGm;
    return InkWell(
      key: const ValueKey('partyRoomGm'),
      onTap: session.gmAvailable && !mine ? session.chooseGm : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.bgPanel.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: mine ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.4), width: mine ? 2.5 : 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.partyRoomWhoGm,
                      style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: colors.cream)),
                  const SizedBox(height: 4),
                  Text(gm == null ? t.partyRoomGmFree : memberLabel(gm),
                      style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: gm == null ? colors.muted : AppColors.goldBright)),
                ],
              ),
            ),
            if (mine) const Icon(Icons.check_circle, color: AppColors.goldBright, size: 18),
          ],
        ),
      ),
    );
  }

  // ─── Partie ───

  /// Les règles de la manche [number], en puces courtes.
  List<String> bullets(int number) => switch (number) {
        1 => t.partyRound1Bullets,
        2 => t.partyRound2Bullets,
        3 => t.partyRound3Bullets,
        _ => t.partyDiceBullets,
      }
          .split('\n');

  Widget bulletList(int number) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final b in bullets(number))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2, right: 10),
                    child: Icon(Icons.star_rounded, color: AppColors.goldBright, size: 20),
                  ),
                  Expanded(child: body(b, size: 15, align: TextAlign.left)),
                ],
              ),
            ),
        ],
      );

  Widget game() {
    final stage = e.stage;
    if (stage == PartyStage.setup) {
      return Center(child: body(t.partyConnecting, color: colors.muted));
    }
    final Widget content;
    if (stage == PartyStage.end) {
      content = end();
    } else if (e.outro == 1) {
      content = roundEnd();
    } else if (e.outro == 2) {
      content = recap();
    } else if (e.outro == 3) {
      content = jokeAd();
    } else if (e.intro) {
      content = intro();
    } else {
      content = switch (stage) {
        PartyStage.round1 => pitch(),
        PartyStage.round2 => choice(),
        PartyStage.round3 => pingPong(),
        PartyStage.finale => e.finaleRound is DiceFinal ? dice() : Center(child: body(t.partyConnecting)),
        _ => end(),
      };
    }
    final correction = e.corrections.isEmpty ? null : e.corrections.last;
    final showCorrection = correction != null && e.now - correction.atMs < 6000;
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: content),
              if (showCorrection)
                Positioned(
                  top: 4,
                  left: 14,
                  right: 14,
                  child: PartyEntry(
                    child: Container(
                      key: const ValueKey('partyCorrection'),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.goldBright,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        t.partyCorrection(teamName(correction.team), correction.delta > 0 ? '+1' : '-1'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: Colors.black),
                      ),
                    ),
                  ),
                ),
              // Pause du MJ : un grand bandeau pour tout le monde.
              if (e.held && stage != PartyStage.end)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    key: const ValueKey('partyHeldBanner'),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    color: AppColors.orange,
                    child: Text(t.partyHeldBanner,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.display(size: 22, color: Colors.white)),
                  ),
                ),
            ],
          ),
        ),
        if (isGm && stage != PartyStage.end) commandBar(),
      ],
    );
  }

  // ─── Barre de commandes du MJ (toujours affichée) ───

  Widget barButton(String key, IconData icon, String label, VoidCallback? onTap, {Color? color}) {
    final enabled = onTap != null;
    final c = enabled ? (color ?? AppColors.goldBright) : colors.muted;
    return Expanded(
      child: InkWell(
        key: ValueKey(key),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: c, size: 26),
              const SizedBox(height: 2),
              // Réduit plutôt que coupé : « Fin de manche » ne tenait pas sur les téléphones Android étroits.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: c)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget commandBar() {
    final inPlay = !e.between && e.stage != PartyStage.end;
    return Container(
      key: const ValueKey('partyCommandBar'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.bgPanel,
        border: Border(top: BorderSide(color: AppColors.gold.withValues(alpha: 0.5), width: 1.5)),
      ),
      child: Row(
        children: [
          barButton('partyBarHold', e.held ? Icons.play_arrow_rounded : Icons.pause_rounded,
              e.held ? t.partyHoldResume : t.partyHoldPause, () => e.hold(!e.held),
              color: e.held ? AppColors.orange : null),
          barButton('partyBarSkip', Icons.skip_next_rounded, t.partySkipQuestion, inPlay && !e.held ? e.skip : null),
          barButton('partyBarScore', Icons.exposure_rounded, t.partyScoreAdjust, s._openScoreSheet),
          barButton('partyBarEnd', Icons.flag_rounded, t.partyEndRoundNow, inPlay && !e.held ? s._confirmEndRound : null),
          barButton('partyBarRules', Icons.menu_book_rounded, t.partyRulesButton, s._openRules),
        ],
      ),
    );
  }

  // ─── Transitions entre les manches ───

  /// « Fin de la manche N » : premier écran de la transition.
  Widget roundEnd() {
    final n = e.finishedRoundNumber;
    return scrollable([
      Align(alignment: Alignment.centerLeft, child: closeButton()),
      meChip(),
      const SizedBox(height: 40),
      PartyEntry(
        child: Text(t.partyRoundEnd(n),
            key: const ValueKey('partyRoundEnd'),
            textAlign: TextAlign.center,
            style: AppTextStyles.display(size: 44, color: AppColors.goldBright)),
      ),
      const SizedBox(height: 10),
      PartyEntry(
        delay: const Duration(milliseconds: 250),
        child: Text(roundName(n).toUpperCase(), textAlign: TextAlign.center, style: AppTextStyles.display(size: 26)),
      ),
      const SizedBox(height: 40),
      nextButton(),
    ]);
  }

  /// Récapitulatif des scores, en grand et animé.
  Widget recap() {
    final n = e.finishedRoundNumber;
    final gained = e.roundPoints[(n - 1).clamp(0, 3)];
    final before = [for (var i = 0; i < teams.length; i++) (e.scores[i] - gained[i]).clamp(0, 1 << 30)];
    return scrollable([
      Align(alignment: Alignment.centerLeft, child: closeButton()),
      banners(),
      Text(t.partyScores.toUpperCase(),
          key: const ValueKey('partyRecapTitle'),
          textAlign: TextAlign.center,
          style: AppTextStyles.display(size: 34, color: AppColors.goldBright)),
      const SizedBox(height: 14),
      PartyRecap(
        teams: teams,
        before: before,
        after: List.of(e.scores),
        colors: colors,
        onAdjust: isGm ? e.adjustScore : null,
      ),
      const SizedBox(height: 20),
      nextButton(),
    ]);
  }

  /// « Page de pub (pour rire) » : entre le récapitulatif et l'annonce de la
  /// manche suivante. Le MJ lit le spot à voix haute puis passe.
  Widget jokeAd() {
    final ad = e.fakeAd;
    if (ad == null) return Center(child: nextButton());
    return scrollable([
      Align(alignment: Alignment.centerLeft, child: closeButton()),
      banners(),
      Text(t.partyJokeAdTitle.toUpperCase(),
          key: const ValueKey('partyJokeAdTitle'),
          textAlign: TextAlign.center,
          style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: AppColors.gold).copyWith(letterSpacing: 2)),
      const SizedBox(height: 10),
      PartyJokeAd(banner: t.partyJokeAdBanner, product: ad.product, slogan: ad.slogan, lines: ad.lines),
      const SizedBox(height: 10),
      body(isGm ? t.partyJokeAdHint : t.partyJokeAdListen, size: 13, color: AppColors.goldBright, weight: FontWeight.w700),
      body(t.partyJokeAdNote, key: const ValueKey('partyJokeAdNote'), size: 11, color: colors.muted),
      const SizedBox(height: 14),
      if (canPilot)
        PartyButton(buttonKey: const ValueKey('partyJokeAdEnd'), label: t.partyJokeAdEnd, onPressed: e.next)
      else
        body(t.partyWaitPilot(pilotName), size: 12, color: colors.muted),
    ]);
  }

  /// Annonce de la manche suivante : son nom en grand, ses règles en puces.
  Widget intro() {
    final number = e.round!.number;
    return scrollable([
      Align(alignment: Alignment.centerLeft, child: closeButton()),
      meChip(),
      const SizedBox(height: 6),
      banners(),
      const SizedBox(height: 8),
      Text(roundLabel(number),
          textAlign: TextAlign.center,
          style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: AppColors.gold).copyWith(letterSpacing: 3)),
      PartyEntry(
        child: Text(roundName(number).toUpperCase(),
            key: const ValueKey('partyRoundName'),
            textAlign: TextAlign.center,
            style: AppTextStyles.display(size: 48)),
      ),
      const SizedBox(height: 14),
      PartyEntry(
        delay: const Duration(milliseconds: 200),
        child: panel(Column(
          key: const ValueKey('partyRoundBullets'),
          children: [
            bulletList(number),
            if (number == 1 && !e.config.family) ...[
              const SizedBox(height: 6),
              body(t.partyRound1Bonus, size: 13, color: AppColors.goldBright),
            ],
          ],
        )),
      ),
      if (number == 1) ...[
        const SizedBox(height: 12),
        body(t.partyAdSorry, key: const ValueKey('partyAdSorry'), size: 12, color: colors.muted),
      ],
      const SizedBox(height: 18),
      if (canPilot)
        PartyButton(buttonKey: const ValueKey('partyGo'), label: t.partyGo, onPressed: e.startRound)
      else
        body(t.partyWaitPilot(pilotName), key: const ValueKey('partyWaitPilot'), size: 13, color: colors.muted),
    ]);
  }

  // ─── Manche 1 : Le Pitch ───

  Widget pitch() {
    final r = e.pitchRound;
    final q = r.current;
    final now = e.now;
    final answering = r.buzzTeam;
    final result = r.result;
    final team = myTeam;
    final children = <Widget>[
      ...top(1, t.partyQuestionOf(r.index + 1, r.length), highlight: answering ?? result?.team),
      // Le MJ voit tout de suite le pitch en entier, le titre et la réponse
      // du bonus ; le mot à mot est pour les équipes.
      PartyEntry(child: pitchCard(q, isGm ? r.totalWords : r.wordsShownAt(now))),
      const SizedBox(height: 12),
      if (isGm && result == null) ...[
        panel(
          Column(
            key: const ValueKey('partyGmAnswer'),
            children: [
              body(t.partyGmAnswerLabel, size: 12, color: AppColors.gold, weight: FontWeight.w800),
              answerBlock(q),
            ],
          ),
          border: AppColors.greenBright.withValues(alpha: 0.6),
        ),
        const SizedBox(height: 12),
      ],
    ];
    if (result != null) {
      children.addAll([
        PartyEntry(
          child: panel(Column(
            children: [
              body(t.partyItWas, size: 12, color: AppColors.gold, weight: FontWeight.w800),
              answerBlock(q, actor: true),
              const SizedBox(height: 8),
              body(
                result.team == null ? t.partyNobody : t.partyTeamScored(teamName(result.team!), result.points),
                size: 16,
                weight: FontWeight.w800,
                color: result.team == null ? colors.muted : AppColors.goldBright,
              ),
            ],
          )),
        ),
        const SizedBox(height: 12),
        nextButton(),
      ]);
    } else if (answering != null) {
      children.add(body(t.partyAnswering(teamName(answering)), size: 17, weight: FontWeight.w800, color: AppColors.goldBright));
      if (team == answering) {
        children.add(body(t.partyYourTurnAnswer,
            key: const ValueKey('partyYourTurn'), size: 22, weight: FontWeight.w800, color: partyTeamColor(teams[team!])));
      }
      if (referee.canJudge(me)) {
        children.addAll([
          const SizedBox(height: 8),
          if (q.hasBonus)
            CheckboxListTile(
              key: const ValueKey('partyBonus'),
              value: s._bonus,
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.gold,
              onChanged: (v) => s._setBonus(v ?? false),
              title: Text(q.bonusIsActor ? t.partyBonusCheckActor : t.partyBonusCheck, style: AppTextStyles.body(size: 16, color: colors.cream)),
            ),
          const SizedBox(height: 6),
          judgeButtons(),
          const SizedBox(height: 4),
          judgeCall(),
        ]);
      } else {
        children.addAll([body(judgeHint, size: 12, color: colors.muted), judgeCall()]);
      }
    } else {
      children.add(body(t.partyPointsInPlay(r.pointsAt(now)), size: 15, color: AppColors.goldBright, weight: FontWeight.w700));
      if (r.locked.isNotEmpty) children.add(body(t.partyHandPasses, size: 12, color: colors.muted));
      if (r.awaitingResume) {
        // Après un Faux, le pitch reste arrêté jusqu'à « Reprendre ».
        children.add(const SizedBox(height: 8));
        if (isGm) {
          children.add(PartyButton(
              buttonKey: const ValueKey('partyResume'), label: t.partyResumeButton, onPressed: e.gmReady));
        } else {
          children.add(body(t.partyWaitPilot(pilotName), key: const ValueKey('partyWaitPilot'), size: 14, color: colors.muted));
        }
      }
      if (team != null) {
        children.addAll([
          const SizedBox(height: 12),
          myBuzzer(team, enabled: referee.canBuzz(team), locked: r.locked.contains(team)),
        ]);
      }
      children.add(skipButton(t.partySkip));
    }
    return scrollable(children);
  }

  // ─── Manche 2 : Choix absurde ───

  /// Le pavé A B C D de l'équipe interrogée, en grand ; un appui demande une
  /// confirmation (« Valider B ? », Oui / Changer) avant d'envoyer le choix.
  List<Widget> choicePad(ChoiceRound r, int target, Color targetColor) {
    final pending = s._pendingFor == r.index ? s._pendingChoice : null;
    if (pending != null) {
      return [
        PartyEntry(
          child: panel(
            Column(
              children: [
                Text(t.partyConfirmChoice(_kLetters[pending]),
                    key: const ValueKey('partyConfirmText'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.display(size: 44, color: targetColor)),
                const SizedBox(height: 14),
                PartyButton(
                  buttonKey: const ValueKey('partyConfirmYes'),
                  label: t.partyYes,
                  color: AppColors.green,
                  onPressed: () => s._confirmChoice(target, pending),
                ),
                const SizedBox(height: 10),
                PartyButton(
                  buttonKey: const ValueKey('partyConfirmChange'),
                  label: t.partyChange,
                  color: colors.bgPanel2,
                  onPressed: s._clearChoice,
                ),
              ],
            ),
            border: targetColor,
          ),
        ),
      ];
    }
    return [
      Text(t.partyChooseFor(teamName(target)),
          textAlign: TextAlign.center, style: AppTextStyles.display(size: 28, color: targetColor)),
      const SizedBox(height: 14),
      for (var row = 0; row < 2; row++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              for (var col = 0; col < 2; col++) ...[
                if (col == 1) const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 130,
                    child: ElevatedButton(
                      key: ValueKey('partyChoice${row * 2 + col}'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: targetColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: () => s._pickChoice(r.index, row * 2 + col),
                      child: Text(_kLetters[row * 2 + col],
                          style: AppTextStyles.display(size: 72, color: partyTeamInk(teams[target]))),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  /// La question et les 4 propositions, toujours affichées pour le lecteur
  /// (MJ) afin de pouvoir les relire. La bonne réponse n'est JAMAIS mise en
  /// évidence ici : elle ne l'est qu'une fois que l'équipe interrogée a
  /// répondu (étape « revealed »).
  Widget readerPanel(ChoiceItem q) => panel(Column(
        key: const ValueKey('partyReaderPanel'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body(q.question, size: 17, weight: FontWeight.w700, align: TextAlign.left),
          const SizedBox(height: 10),
          for (var i = 0; i < q.answers.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: body('${_kLetters[i]}. ${q.answers[i]}', size: 16, align: TextAlign.left),
            ),
        ],
      ));

  Widget choice() {
    final r = e.choiceRound;
    final q = r.current;
    final target = r.targetTeam;
    final targetColor = partyTeamColor(teams[target]);
    final team = myTeam;
    final children = <Widget>[...top(2, t.partyQuestionOf(r.index + 1, r.length), highlight: target)];
    if (r.step != ChoiceStep.revealed) {
      if (team == target) {
        // L'équipe interrogée voit tout de suite le pavé A B C D.
        children.addAll(choicePad(r, target, targetColor));
      } else if (referee.isReader(me) && r.adBlocking(e.now)) {
        // Le MJ ne lit la question qu'une fois les pubs des autres équipes finies.
        children.addAll([
          Text(t.partyQuestionFor(teamName(target)),
              textAlign: TextAlign.center, style: AppTextStyles.display(size: 26, color: targetColor)),
          const SizedBox(height: 14),
          PartyEntry(
            child: panel(Column(
              key: const ValueKey('partyAdWaiting'),
              children: [
                const SizedBox(height: 28, width: 28, child: CircularProgressIndicator(strokeWidth: 3)),
                const SizedBox(height: 10),
                body(t.partyAdWaiting(r.adPending), size: 16, weight: FontWeight.w800, color: AppColors.goldBright),
              ],
            )),
          ),
        ]);
      } else if (referee.isReader(me)) {
        children.addAll([
          if (q.aRemplacer)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(8)),
                child: Text(t.partyTrialQuestion,
                    style: AppTextStyles.body(size: 11, weight: FontWeight.w800, color: Colors.white)),
              ),
            ),
          Text(t.partyQuestionFor(teamName(target)),
              textAlign: TextAlign.center, style: AppTextStyles.display(size: 26, color: targetColor)),
          body(t.partyReadAloud, size: 12, color: colors.muted),
          const SizedBox(height: 8),
          PartyEntry(child: readerPanel(q)),
          const SizedBox(height: 6),
          // Une simple suggestion, jamais une obligation.
          body(
            t.partyReadingTip(readingTip(seed: e.config.seed, id: q.id, question: q.question, locale: settings.locale)),
            key: const ValueKey('partyReadingTip'),
            size: 12,
            color: colors.muted,
          ),
          const SizedBox(height: 8),
          body(t.partyReaderWaiting(teamName(target)),
              key: const ValueKey('partyReaderWaiting'), size: 13, color: colors.muted),
        ]);
      } else {
        children.add(body(t.partyChoosing(teamName(target)),
            key: const ValueKey('partyChoosing'), size: 20, weight: FontWeight.w800, color: targetColor));
      }
    } else {
      children.addAll([
        PartyEntry(
          child: Text(
            r.chosen == null
                ? t.partyNobody
                : r.answeredRight
                    ? t.partyChoiceRight(PartyRules.choicePoints)
                    : t.partyChoiceWrong(_kLetters[q.correct]),
            textAlign: TextAlign.center,
            style: AppTextStyles.display(size: 28, color: r.answeredRight ? AppColors.greenBright : AppColors.redBright),
          ),
        ),
        const SizedBox(height: 10),
        panel(Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            body(q.question, size: 16, weight: FontWeight.w700, align: TextAlign.left),
            const SizedBox(height: 6),
            for (var i = 0; i < q.answers.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: body(
                  '${i == q.correct ? '✓' : i == r.chosen ? '✗' : '  '} ${_kLetters[i]}. ${q.answers[i]}',
                  size: 15,
                  align: TextAlign.left,
                  weight: i == q.correct ? FontWeight.w800 : FontWeight.w400,
                  color: i == q.correct
                      ? AppColors.greenBright
                      : i == r.chosen
                          ? AppColors.redBright
                          : colors.muted,
                ),
              ),
          ],
        )),
        if (q.anecdote.isNotEmpty) ...[
          const SizedBox(height: 10),
          PartyEntry(
            delay: const Duration(milliseconds: 200),
            child: panel(
              Column(
                key: const ValueKey('partyDidYouKnow'),
                children: [
                  body(t.partyDidYouKnow, size: 12, weight: FontWeight.w800, color: AppColors.gold),
                  const SizedBox(height: 4),
                  body(q.anecdote, size: 14),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        nextButton(),
      ]);
    }
    return scrollable(children);
  }

  // ─── Manche 3 : Ping-pong ───

  Widget pingPong() {
    final r = e.pingPongRound;
    final theme = r.current;
    final now = e.now;
    final children = <Widget>[
      ...top(3, t.partyQuestionOf(r.index + 1, r.length), highlight: r.themeOver ? r.winner : r.currentTeam),
      body(t.partyThemeLabel(r.index + 1, r.length), size: 12, color: AppColors.gold, weight: FontWeight.w800),
      // Le thème, en grand, sur tous les écrans, pendant toute la manche.
      PartyEntry(
        child: Text(theme.title,
            key: const ValueKey('partyThemeTitle'),
            textAlign: TextAlign.center,
            style: AppTextStyles.display(size: 40, color: AppColors.goldBright)),
      ),
      const SizedBox(height: 12),
    ];
    Widget reference() => panel(Column(
          key: const ValueKey('partyReferencePanel'),
          children: [
            body(t.partyReferenceList, size: 12, weight: FontWeight.w800, color: AppColors.gold),
            body(t.partyReferenceIndicative,
                key: const ValueKey('partyReferenceIndicative'), size: 11, color: colors.muted),
            const SizedBox(height: 8),
            if (theme.reference.isEmpty)
              body(t.partyReferenceToComplete, size: 13, color: colors.muted)
            else
              body(theme.reference.join(' · '), size: 13),
          ],
        ));
    if (r.awaitingStart) {
      // Annonce du thème : rien ne tourne avant le « Commencer » du MJ.
      final starter = teams[r.starter];
      children.addAll([
        PartyEntry(
          child: panel(Column(
            key: const ValueKey('partyPingIntro'),
            children: [
              bulletList(3),
              const SizedBox(height: 8),
              body(t.partyTurnOf(starter.name), size: 17, weight: FontWeight.w800, color: partyTeamColor(starter)),
            ],
          )),
        ),
        if (isGm) ...[const SizedBox(height: 10), reference()],
        const SizedBox(height: 14),
        if (canPilot)
          PartyButton(buttonKey: const ValueKey('partyPingStart'), label: t.partyPingStart, onPressed: e.gmReady)
        else
          body(t.partyWaitPilot(pilotName), key: const ValueKey('partyWaitPilot'), size: 13, color: colors.muted),
      ]);
    } else if (!r.themeOver) {
      final team = teams[r.currentTeam];
      final remaining = r.remainingMs(now);
      children.addAll([
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: partyTeamColor(team), borderRadius: BorderRadius.circular(16)),
          child: Column(
            children: [
              Text(myTeam == r.currentTeam ? (theme.byActor ? t.partyCiteActor : t.partyCiteFilm) : t.partyTurnOf(team.name),
                  key: myTeam == r.currentTeam ? const ValueKey('partyYourTurn') : null,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 20, weight: FontWeight.w800, color: partyTeamInk(team))),
              Text(remaining == 0 ? t.partyTimeUp : '${(remaining / 1000).ceil()}',
                  key: const ValueKey('partyCountdown'),
                  style: AppTextStyles.display(size: remaining == 0 ? 34 : 64, color: partyTeamInk(team))),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: remaining / r.turnMs,
                  minHeight: 8,
                  backgroundColor: Colors.black26,
                  color: partyTeamInk(team),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        body('${t.partyNoRepeat} · ${t.partyCited(r.answers)}', size: 12, color: colors.muted),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (var i = 0; i < teams.length; i++)
              Text(teams[i].name,
                  style: AppTextStyles.body(
                          size: 14, weight: FontWeight.w700, color: r.isIn(i) ? partyTeamColor(teams[i]) : colors.muted)
                      .copyWith(decoration: r.isIn(i) ? null : TextDecoration.lineThrough)),
          ],
        ),
        const SizedBox(height: 10),
        if (referee.canJudge(me)) judgeButtons() else body(judgeHint, size: 12, color: colors.muted),
        const SizedBox(height: 4),
        judgeCall(),
        // Le MJ voit la liste de référence pendant le jeu (indicative).
        if (isGm) ...[const SizedBox(height: 10), reference()],
        skipButton(t.partyStopTheme, key: const ValueKey('partyStopTheme')),
      ]);
    } else {
      children.addAll([
        PartyEntry(
          child: body(
            r.winner == null ? t.partyThemeNobody : t.partyThemeWinner(teamName(r.winner!), PartyRules.themePoints),
            size: 20,
            weight: FontWeight.w800,
            color: r.winner == null ? colors.muted : AppColors.goldBright,
          ),
        ),
        const SizedBox(height: 10),
        reference(),
        // Classement du thème en grand, avec les points de chacun, animé.
        PartyRecap(
          teams: teams,
          before: List.filled(teams.length, 0),
          after: r.themeScores.isEmpty ? List.filled(teams.length, 0) : r.themeScores,
          colors: colors,
        ),
        const SizedBox(height: 14),
        nextButton(),
      ]);
    }
    return scrollable(children);
  }

  // ─── Finale aux dés ───

  Widget dice() {
    final f = e.finaleRound as DiceFinal;
    final now = e.now;
    final team = myTeam;
    final clue = e.plan.finals.first;
    // Pause d'une autre équipe : seulement la page drôle, en plein écran.
    if (team != null && f.hiddenFor(team, now)) return pausePage(f, team, now);
    final children = <Widget>[...top(4, '', highlight: f.winner ?? f.buzzTeam)];
    final roll = f.roll;

    switch (f.step) {
      case DiceStep.picking:
        // Le MJ choisit le film (titre visible pour lui seul) ; les autres
        // attendent, avec une petite animation.
        if (isGm) {
          children.addAll([
            body(t.partyDicePick, size: 18, weight: FontWeight.w800, color: AppColors.goldBright),
            body(t.partyDicePickHelp, size: 12, color: colors.muted),
            const SizedBox(height: 10),
            for (var i = 0; i < f.candidates.length; i++)
              PartyEntry(
                delay: Duration(milliseconds: 120 * i),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    key: ValueKey('partyPickFilm$i'),
                    onTap: () => e.choose(0, i),
                    borderRadius: BorderRadius.circular(14),
                    child: panel(Column(
                      children: [
                        Text(f.candidates[i].answer,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.display(size: 22, color: AppColors.greenBright)),
                        const SizedBox(height: 4),
                        body(f.candidates[i].text, size: 11, color: colors.muted),
                      ],
                    )),
                  ),
                ),
              ),
          ]);
        } else {
          children.addAll([
            const SizedBox(height: 30),
            const Center(child: SizedBox(height: 44, width: 44, child: CircularProgressIndicator(strokeWidth: 4))),
            const SizedBox(height: 18),
            PartyPulse(
              value: now ~/ 1000,
              child: Text(t.partyDiceWaitPick,
                  key: const ValueKey('partyDiceWaitPick'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.display(size: 26, color: AppColors.goldBright)),
            ),
          ]);
        }
      case DiceStep.rolling:
        // Un seul lancer pour toute la table, par le MJ.
        children.addAll([
          body(t.partyDiceRollOnce, size: 16, weight: FontWeight.w800, color: AppColors.goldBright),
          const SizedBox(height: 10),
          const Center(child: PartyDice(d1: null, d2: null, color: AppColors.goldBright, size: 56)),
          const SizedBox(height: 14),
          if (canPilot)
            PartyButton(buttonKey: const ValueKey('partyRoll'), label: t.partyDiceRoll, onPressed: e.rollDice)
          else
            body(t.partyDiceWaiting, key: const ValueKey('partyDiceWaiting'), size: 14, color: colors.muted),
        ]);
      case DiceStep.racing:
        final countdown = referee.countdownMs(now);
        children.addAll([
          if (roll != null) ...[
            Center(child: PartyDice(d1: roll.$1, d2: roll.$2, color: AppColors.goldBright, size: 40)),
            body(t.partyDiceTotal(roll.$1, roll.$2, f.diceTotal),
                key: const ValueKey('partyDiceTotal'), size: 14, weight: FontWeight.w800, color: AppColors.goldBright),
          ],
          const SizedBox(height: 6),
          if (isGm)
            body(t.partyAnswerLabel(f.answer),
                key: const ValueKey('partyGmAnswer'), size: 20, weight: FontWeight.w800, color: AppColors.greenBright),
          for (var i = 0; i < teams.length; i++)
            body('${teamName(i)} : ${t.partyDiceHeadStart(referee.headStart(i))}',
                size: 12, color: i == team ? partyTeamColor(teams[i]) : colors.muted, weight: FontWeight.w700),
          const SizedBox(height: 8),
          if (countdown > 0) ...[
            body(t.partyDiceGetReady, size: 18, weight: FontWeight.w800, color: AppColors.goldBright),
            Text('${(countdown / 1000).ceil()}',
                key: const ValueKey('partyDiceCountdown'),
                textAlign: TextAlign.center,
                style: AppTextStyles.display(size: 80, color: AppColors.goldBright)),
          ] else ...[
            ...race(f, team, now),
          ],
        ]);
      case DiceStep.won:
        children.addAll([
          PartyEntry(
            child: panel(Column(
              children: [
                body(
                  f.winner == null ? t.partyDiceNobody(f.answer) : t.partyDiceWinner(teamName(f.winner!), f.answer),
                  key: const ValueKey('partyDiceWinner'),
                  size: 20,
                  weight: FontWeight.w800,
                  color: AppColors.goldBright,
                ),
                const SizedBox(height: 8),
                answerBlock(clue, actor: true),
              ],
            )),
          ),
          const SizedBox(height: 14),
          nextButton(),
        ]);
    }
    return scrollable(children);
  }

  Widget mask(String text, {Key? key, double size = 30, Color? color}) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          key: key,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(size: size, weight: FontWeight.w800, color: color ?? AppColors.goldBright)
              .copyWith(letterSpacing: 5),
        ),
      );

  /// La page drôle de la pause, EN PLEIN ÉCRAN, pour les équipes qui n'ont
  /// pas mis pause (voir lib/data/soiree_pause_messages.dart). L'équipe qui a
  /// mis pause garde son écran figé tel quel : aucun changement d'affichage.
  Widget pausePage(DiceFinal f, int team, int now) {
    final p = f.pauseAt(now)!;
    final seconds = (f.pauseRemainingMs(now) / 1000).ceil();
    final pauser = teams[p.team];
    final message = pickPauseMessage(
      audience: PauseAudience.others,
      family: e.config.family,
      seed: p.startMs ~/ 1000 + team,
    );
    final credit = message.credit(settings.locale);
    final text = message.text(settings.locale, team: pauser.name);
    final shown = !message.isQuote
        ? text
        : settings.locale == 'en'
            ? '“$text”'
            : '« $text »';
    return Container(
      key: const ValueKey('partyPausePage'),
      width: double.infinity,
      color: partyTeamColor(pauser),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(t.partyPauseOther(pauser.name, seconds),
              key: const ValueKey('partyPauseBanner'),
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 18, weight: FontWeight.w800, color: partyTeamInk(pauser))),
          Text('$seconds',
              key: const ValueKey('partyPauseCountdown'),
              style: AppTextStyles.display(size: 96, color: partyTeamInk(pauser))),
          Text(
            shown,
            key: const ValueKey('partyPauseMessage'),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(size: 24, weight: FontWeight.w700, color: partyTeamInk(pauser))
                .copyWith(fontStyle: message.isQuote ? FontStyle.italic : null),
          ),
          if (credit != null)
            Text(credit,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 14, color: partyTeamInk(pauser).withValues(alpha: 0.8))),
        ],
      ),
    );
  }

  /// La course : le pitch qui se dévoile, le titre (dernier indice), le gros
  /// bouton « On a trouvé ! » des équipes, le Juste / Faux du MJ.
  List<Widget> race(DiceFinal f, int? team, int now) {
    final answering = f.buzzTeam;
    // Pitch montré : celui de mon équipe, ou (MJ) le plus avancé.
    var shownTeam = team ?? 0;
    if (team == null) {
      for (var i = 0; i < teams.length; i++) {
        if (f.revealedFor(i, now) > f.revealedFor(shownTeam, now)) shownTeam = i;
      }
    }
    return [
      body(t.partyDiceClue, size: 12, weight: FontWeight.w800, color: AppColors.gold),
      const SizedBox(height: 4),
      panel(Column(
        children: [
          Text(
            f.pitchFor(shownTeam, now),
            key: const ValueKey('partyDicePitch'),
            style: AppTextStyles.body(size: 22, color: colors.cream).copyWith(height: 1.4),
          ),
          const SizedBox(height: 6),
          body(t.partyDiceChars(f.revealedFor(shownTeam, now), f.clueLength), size: 11, color: colors.muted),
        ],
      )),
      const SizedBox(height: 10),
      mask(f.titleMask(now), key: const ValueKey('partyDiceMask')),
      body(f.titleLettersAt(now) > 0 ? t.partyDiceTitleHint : t.partyDiceHint, size: 12, color: colors.muted),
      const SizedBox(height: 10),
      if (answering != null) ...[
        body(t.partyDiceAnswering(teamName(answering)),
            key: const ValueKey('partyDiceAnswering'),
            size: 22,
            weight: FontWeight.w800,
            color: partyTeamColor(teams[answering])),
        const SizedBox(height: 8),
        if (referee.canJudge(me)) judgeButtons() else body(judgeHint, size: 12, color: colors.muted),
        judgeCall(),
      ] else if (team != null) ...[
        if (f.lastWrongTeam == team)
          body(t.partyDiceTurnWait,
              key: const ValueKey('partyDiceTurnWait'), size: 14, weight: FontWeight.w800, color: AppColors.orange),
        const SizedBox(height: 6),
        foundItButton(team, enabled: referee.canBuzz(team)),
        const SizedBox(height: 8),
        // Une pause par équipe ; grisée pendant celle d'une autre équipe.
        OutlinedButton(
          key: const ValueKey('partyPause'),
          onPressed: f.canPause(team, now) ? () => e.pause(team) : null,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            side: BorderSide(color: f.canPause(team, now) ? AppColors.goldBright : colors.muted),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(f.hasPaused(team) ? t.partyPauseUsed : t.partyPauseButton,
              style: AppTextStyles.display(size: 20, color: f.canPause(team, now) ? AppColors.goldBright : colors.muted)),
        ),
      ] else ...[
        const SizedBox(height: 4),
        for (var i = 0; i < teams.length; i++)
          body('${teamName(i)} : ${t.partyDiceChars(f.revealedFor(i, now), f.clueLength)}',
              size: 12, weight: FontWeight.w800, color: partyTeamColor(teams[i])),
      ],
    ];
  }

  /// Le gros bouton « On a trouvé ! » (un buzz) de mon équipe.
  Widget foundItButton(int team, {required bool enabled}) {
    final teamData = teams[team];
    return Listener(
      key: const ValueKey('partyFoundIt'),
      onPointerDown: enabled ? (_) => s._buzz(team) : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.35,
        child: Container(
          height: 130,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: partyTeamColor(teamData),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.goldBright, width: 3),
          ),
          child: Text(t.partyFoundIt, style: AppTextStyles.display(size: 38, color: partyTeamInk(teamData))),
        ),
      ),
    );
  }

  // ─── Fin ───

  /// Titre + réplique de l'équipe [team] : « Vous avez gagné ! » en grand
  /// pour la gagnante, « Perdu… de peu ! » pour les autres, chacune avec sa
  /// réplique (tirage déterministe, graine + équipe). Sans réplique en base,
  /// seulement le titre.
  Widget teamVerdict(int team, {required bool won}) {
    final quote = pickEndQuote(won ? kSoireeWinQuotes : kSoireeLoseQuotes,
        seed: e.config.seed, team: team, family: e.config.family, locale: settings.locale);
    final color = won ? AppColors.goldBright : colors.cream;
    return PartyEntry(
      child: Column(
        children: [
          Text(won ? t.partyWinTitle : t.partyLoseTitle,
              key: ValueKey(won ? 'partyWinTitle' : 'partyLoseTitle'),
              textAlign: TextAlign.center,
              style: AppTextStyles.display(size: 46, color: color)),
          if (quote != null) ...[
            const SizedBox(height: 12),
            PartyEntry(
              delay: const Duration(milliseconds: 500),
              child: Column(
                key: const ValueKey('partyEndQuote'),
                children: [
                  Text(settings.locale == 'en' ? '“${quote.text}”' : '« ${quote.text} »',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(size: 20, weight: FontWeight.w700, color: colors.cream)
                          .copyWith(fontStyle: FontStyle.italic)),
                  const SizedBox(height: 4),
                  body('${quote.film} (${quote.year})', size: 13, color: colors.muted),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget end() {
    final winners = e.winners;
    final ranks = e.ranks;
    final team = myTeam;
    final won = team != null && winners.contains(team);
    final list = scrollable([
      Align(alignment: Alignment.centerLeft, child: closeButton()),
      banners(),
      const SizedBox(height: 8),
      if (team != null)
        teamVerdict(team, won: won)
      else ...[
        // Le MJ voit le classement final.
        Text(t.partyEndTitle, textAlign: TextAlign.center, style: AppTextStyles.display(size: 38)),
        const SizedBox(height: 8),
        Text(
          winners.length == 1 ? t.partyWinner(teamName(winners.first)) : t.partyTie,
          key: const ValueKey('partyWinner'),
          textAlign: TextAlign.center,
          style: AppTextStyles.display(size: 28, color: AppColors.goldBright),
        ),
      ],
      const SizedBox(height: 16),
      body(t.partyFinalRanking.toUpperCase(), size: 12, weight: FontWeight.w800, color: AppColors.gold),
      const SizedBox(height: 6),
      panel(Column(
        children: [
          for (final team in e.standings)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 38,
                    child: Text(
                      switch (ranks[team]) { 1 => '🥇', 2 => '🥈', 3 => '🥉', final n => '$n.' },
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(color: partyTeamColor(teams[team]), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(teams[team].name,
                        style: AppTextStyles.body(size: 18, weight: FontWeight.w800, color: colors.cream)),
                  ),
                  Text('${e.scores[team]}', style: AppTextStyles.display(size: 28)),
                ],
              ),
            ),
        ],
      )),
      const SizedBox(height: 20),
      if (session.isHost)
        PartyButton(
          buttonKey: const ValueKey('partyRematch'),
          label: t.partyRematch,
          onPressed: s._starting ? null : s._rematch,
        )
      else
        body(t.partyRematchWait, key: const ValueKey('partyRematchWait'), size: 14, color: colors.muted),
      const SizedBox(height: 10),
      Builder(
        builder: (buttonContext) => OutlinedButton.icon(
          key: const ValueKey('partyShare'),
          onPressed: () => s._share(buttonContext),
          icon: const Icon(Icons.share, size: 18, color: AppColors.gold),
          label: Text(t.shareButton, style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: AppColors.gold)),
        ),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        key: const ValueKey('partyHome'),
        onPressed: s._leave,
        child: Text(t.partyHome, style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: AppColors.gold)),
      ),
    ]);
    // Confettis pour l'équipe gagnante (et le MJ, pour la fête).
    return Stack(
      children: [
        Positioned.fill(child: list),
        if (won || (team == null && winners.isNotEmpty))
          Positioned.fill(child: PartyConfetti(seed: e.config.seed)),
      ],
    );
  }
}

/// Le QR code du salon, sous le code (qr_flutter, accord de Damien du
/// 21/11). Il contient le lien de la page de téléchargement avec le code
/// (voir PartyRoomCode.qrPayload) : « Rejoindre une soirée », puis
/// « Scanner le QR code » le lit dans le jeu (`party_join` {via: 'qr'}) ;
/// l'appareil photo de quelqu'un qui n'a pas le jeu mène au store.
class _RoomQrCode extends StatelessWidget {
  final String code;
  final String caption;
  final Color captionColor;
  const _RoomQrCode({required this.code, required this.caption, required this.captionColor});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('partyRoomQr'),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: QrImageView(
              data: PartyRoomCode.qrPayload(code, storeLink: ShareService.link(ShareService.sourceParty)),
              size: 170,
              backgroundColor: Colors.white,
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 6),
          Text(caption,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 12, color: captionColor).copyWith(height: 1.35)),
        ],
      );
}

/// Panneau « Score ± » du MJ : chaque équipe, son score en grand, −1 / +1,
/// sans refermer entre deux appuis.
class _ScoreAdjustSheet extends StatefulWidget {
  final PartyEngine engine;
  final List<PartyTeam> teams;
  final String title;
  final String closeLabel;
  const _ScoreAdjustSheet({required this.engine, required this.teams, required this.title, required this.closeLabel});

  @override
  State<_ScoreAdjustSheet> createState() => _ScoreAdjustSheetState();
}

class _ScoreAdjustSheetState extends State<_ScoreAdjustSheet> {
  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.engine.addListener(_changed);
  }

  @override
  void dispose() {
    widget.engine.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('partyScoreSheet'),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: AppTextStyles.display(size: 24, color: AppColors.goldBright)),
            const SizedBox(height: 10),
            for (var i = 0; i < widget.teams.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: partyTeamColor(widget.teams[i]), borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    IconButton(
                      key: ValueKey('partyAdjust${i}Minus'),
                      onPressed: () => widget.engine.adjustScore(i, -1),
                      icon: Icon(Icons.remove_circle, size: 36, color: partyTeamInk(widget.teams[i])),
                    ),
                    Expanded(
                      child: Text(widget.teams[i].name,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.display(size: 20, color: partyTeamInk(widget.teams[i]))),
                    ),
                    Text('${widget.engine.scores[i]}',
                        key: ValueKey('partyAdjustScore$i'),
                        style: AppTextStyles.display(size: 40, color: partyTeamInk(widget.teams[i]))),
                    IconButton(
                      key: ValueKey('partyAdjust${i}Plus'),
                      onPressed: () => widget.engine.adjustScore(i, 1),
                      icon: Icon(Icons.add_circle, size: 36, color: partyTeamInk(widget.teams[i])),
                    ),
                  ],
                ),
              ),
            TextButton(
              key: const ValueKey('partyScoreSheetClose'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(widget.closeLabel),
            ),
          ],
        ),
      ),
    );
  }
}

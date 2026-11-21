import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/soirees_data.dart';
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
import '../widgets/soiree_widgets.dart';

const _kLetters = ['A', 'B', 'C', 'D'];

/// Une soirée connectée, sur le téléphone d'un joueur : le salon d'attente
/// (code, joueurs, équipes), puis la partie telle que SON rôle doit la
/// voir (buzzer de son équipe, question du lecteur, touches A B C D,
/// validation ✓ ✗, dés et lettres de la finale), et la fin.
///
/// Aucune pub dans ce mode : l'écran n'appelle jamais AdService.
class SoireeRoomScreen extends StatefulWidget {
  final PartyRoomSession session;

  /// Soirée jouée ; par défaut celle du salon (champ `content`), la même
  /// sur tous les téléphones.
  final SoireeContent? content;

  const SoireeRoomScreen({super.key, required this.session, this.content});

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
  int? _pitchTimeoutFor;
  bool _starting = false;
  int _errorUntil = 0;
  final TextEditingController _proposal = TextEditingController();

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
    _proposal.dispose();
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
    final engine = PartyEngine.fromContent(widget.content ?? soireeForRoom(room.content), room.config, transport);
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
    _pitchTimeoutFor = null;
    _revealSoundFor = null;
    _proposal.clear();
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

  void _onEngine() {
    _soundOnReveal();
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
    if (!mounted || e == null || e.intro) return;
    switch (e.stage) {
      case PartyStage.round1:
        final p = e.pitchRound;
        if (p.resolved) return;
        setState(() {});
        // 10 s après un buzz, la main passe (comme une mauvaise réponse).
        // Une petite seconde de grâce pour les validateurs ; seul l'hôte
        // l'envoie.
        final buzzAt = p.buzzAtMs;
        if (session.isHost &&
            p.buzzTeam != null &&
            buzzAt != null &&
            e.now >= buzzAt + p.answerMs + 800 &&
            _pitchTimeoutFor != buzzAt) {
          _pitchTimeoutFor = buzzAt;
          e.timeout(p.buzzTeam!);
        }
      case PartyStage.round3:
        final r = e.pingPongRound;
        if (r.themeOver || r.awaitingStart) return;
        setState(() {});
        // Une petite seconde de grâce pour les validateurs, puis le temps
        // écoulé compte comme un raté. Seul l'hôte l'envoie.
        if (session.isHost && e.now >= r.turnStartMs + r.turnMs + 800 && _timeoutSentFor != r.turnStartMs) {
          _timeoutSentFor = r.turnStartMs;
          e.timeout(r.currentTeam);
        }
      case PartyStage.finale:
        final f = e.finaleRound;
        if (f is DiceFinal && f.step == DiceStep.racing) setState(() {});
      default:
        break;
    }
  }

  // ─── Actions ───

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

  void _propose(int team) {
    final text = _proposal.text.trim();
    if (text.isEmpty) return;
    _engine?.proposeTitle(team, text);
    _proposal.clear();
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
          style: AppTextStyles.body(size: size, weight: weight, color: color ?? colors.cream).copyWith(height: 1.35));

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

  String get judgeHint => e.config.hasDedicatedGm ? t.partyJudgeGm : t.partyJudgeOthers;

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
          if (q.redName != null && actor) body(t.partyRedNameActor(q.redName!, q.redActor ?? ''), size: 13),
          if (q.redName != null && q.redFilm != null) body(t.partyRedNameFrom(q.redName!, q.redFilm!), size: 13),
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
      if (session.gmOffered) ...[gmCard(), const SizedBox(height: 8)],
      body(session.gmOffered ? t.partyRoomGmHelp : t.partyGmRotatingHelp, size: 12, color: colors.muted),
      const SizedBox(height: 6),
      body(t.partyRulesJudging, key: const ValueKey('partyRulesJudging'), size: 12, color: colors.muted),
      const SizedBox(height: 18),
      if (session.isHost) ...[
        if (problem != null) ...[
          body(
            switch (problem.problem) {
              PartyStartProblem.emptyTeam => t.partyRoomProblemTeam(teamName(problem.team!)),
              PartyStartProblem.tooFewPlayers => t.partyRoomProblemPlayers,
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
      const SizedBox(height: 8),
      body(t.partyNoAds, size: 11, color: colors.muted),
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
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
                      child: Text(memberLabel(m),
                          style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: partyTeamInk(team))),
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
                  Text(t.partyRoomGmCard,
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

  Widget game() {
    final stage = e.stage;
    if (stage == PartyStage.setup) {
      return Center(child: body(t.partyConnecting, color: colors.muted));
    }
    if (e.intro && stage != PartyStage.end) return intro();
    return switch (stage) {
      PartyStage.round1 => pitch(),
      PartyStage.round2 => choice(),
      PartyStage.round3 => pingPong(),
      PartyStage.finale => e.finaleRound is DiceFinal ? dice() : Center(child: body(t.partyConnecting)),
      _ => end(),
    };
  }

  Widget intro() {
    final number = e.round!.number;
    final dice = number == 4 && e.finaleRound is DiceFinal;
    final rules = switch (number) {
      1 => t.partyRound1Rules,
      2 => t.partyRound2Rules,
      3 => t.partyRound3Rules,
      _ => dice ? t.partyDiceRules : t.partyFinalRules,
    };
    return scrollable([
      Align(alignment: Alignment.centerLeft, child: closeButton()),
      meChip(),
      const SizedBox(height: 6),
      banners(),
      const SizedBox(height: 8),
      Text(roundLabel(number),
          textAlign: TextAlign.center,
          style: AppTextStyles.body(size: 13, weight: FontWeight.w800, color: AppColors.gold).copyWith(letterSpacing: 3)),
      Text(roundName(number).toUpperCase(),
          key: const ValueKey('partyRoundName'), textAlign: TextAlign.center, style: AppTextStyles.display(size: 40)),
      const SizedBox(height: 14),
      panel(Column(
        children: [
          body(rules),
          if (number == 1 && !e.config.family) ...[const SizedBox(height: 8), body(t.partyRound1Bonus, color: AppColors.goldBright)],
          if (number == 2) ...[
            const SizedBox(height: 8),
            body(e.config.hasDedicatedGm ? t.partyJudgeGm : t.partyGmRotatingHelp, size: 12, color: colors.muted),
          ],
        ],
      )),
      const SizedBox(height: 18),
      if (number > 1) ...[
        Text(t.partyScores,
            textAlign: TextAlign.center,
            style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: AppColors.gold).copyWith(letterSpacing: 2)),
        const SizedBox(height: 8),
        scores(),
        const SizedBox(height: 18),
      ],
      if (canPilot)
        PartyButton(buttonKey: const ValueKey('partyGo'), label: t.partyGo, onPressed: e.startRound)
      else
        body(t.partyWaitPilot(pilotName), key: const ValueKey('partyWaitPilot'), size: 13, color: colors.muted),
    ]);
  }

  // ─── Manche 1 : Le Pitch ───

  Widget pitch() {
    final r = e.pitchRound;
    final gmView = isGm && e.config.hasDedicatedGm;
    final q = r.current;
    final now = e.now;
    final answering = r.buzzTeam;
    final result = r.result;
    final team = myTeam;
    final children = <Widget>[
      ...top(1, t.partyQuestionOf(r.index + 1, r.length), highlight: answering ?? result?.team),
      // Le MJ dédié voit tout de suite le pitch en entier, le titre et la
      // réponse du bonus ; le mot à mot est pour les équipes.
      pitchCard(q, gmView ? r.totalWords : r.wordsShownAt(now)),
      const SizedBox(height: 12),
      if (gmView && result == null) ...[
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
        panel(Column(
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
        const SizedBox(height: 12),
        nextButton(),
      ]);
    } else if (answering != null) {
      children.add(body(t.partyAnswering(teamName(answering)), size: 17, weight: FontWeight.w800, color: AppColors.goldBright));
      // 10 s pour répondre, pour tous ; à 0, la main passe.
      final remaining = r.answerRemainingMs(now);
      children.add(body(
        remaining == 0 ? t.partyTimeUp : t.partyAnswerTimer((remaining / 1000).ceil()),
        key: const ValueKey('partyAnswerTimer'),
        size: 20,
        weight: FontWeight.w800,
        color: remaining <= 3000 ? AppColors.redBright : colors.cream,
      ));
      if (team == answering) {
        children.add(body(t.partyYourTurnAnswer,
            key: const ValueKey('partyYourTurn'), size: 22, weight: FontWeight.w800, color: partyTeamColor(teams[team!])));
      }
      if (referee.canJudge(me)) {
        children.addAll([
          const SizedBox(height: 8),
          if (!gmView)
            HoldToReveal(key: const ValueKey('partyHold'), hint: t.partyHoldToSee, colors: colors, revealed: answerBlock(q)),
          if (q.hasBonus)
            CheckboxListTile(
              key: const ValueKey('partyBonus'),
              value: s._bonus,
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.gold,
              onChanged: (v) => s._setBonus(v ?? false),
              title: Text(t.partyBonusCheck, style: AppTextStyles.body(size: 13, color: colors.cream)),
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
      children.add(body(t.partyPointsInPlay(r.pointsAt(now)), size: 13, color: AppColors.goldBright, weight: FontWeight.w700));
      if (r.locked.isNotEmpty) children.add(body(t.partyHandPasses, size: 12, color: colors.muted));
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

  /// La question et les 4 propositions, toujours affichées pour le lecteur
  /// (MJ dédié ou lecteur tournant) afin de pouvoir les relire. La bonne
  /// réponse n'est JAMAIS mise en évidence ici : elle ne l'est qu'une fois
  /// que l'équipe interrogée a répondu (étape « revealed »).
  Widget readerPanel(ChoiceItem q) => panel(Column(
        key: const ValueKey('partyReaderPanel'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body(q.question, size: 17, weight: FontWeight.w700, align: TextAlign.left),
          const SizedBox(height: 10),
          for (var i = 0; i < q.answers.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: body('${_kLetters[i]}. ${q.answers[i]}', size: 15, align: TextAlign.left),
            ),
        ],
      ));

  Widget choice() {
    final r = e.choiceRound;
    final q = r.current;
    final target = r.targetTeam;
    final targetColor = partyTeamColor(teams[target]);
    final reader = r.readerTeam == null ? (session.gm?.name ?? t.partyTheGm) : teamName(r.readerTeam!);
    final team = myTeam;
    final children = <Widget>[...top(2, t.partyQuestionOf(r.index + 1, r.length), highlight: target)];
    switch (r.step) {
      case ChoiceStep.reading:
        if (referee.isReader(me)) {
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
                textAlign: TextAlign.center, style: AppTextStyles.display(size: 22, color: targetColor)),
            body(t.partyReadAloud, size: 12, color: colors.muted),
            const SizedBox(height: 8),
            readerPanel(q),
            const SizedBox(height: 6),
            // Une simple suggestion, jamais une obligation.
            body(
              t.partyReadingTip(readingTip(seed: e.config.seed, id: q.id, question: q.question, locale: settings.locale)),
              key: const ValueKey('partyReadingTip'),
              size: 12,
              color: colors.muted,
            ),
            const SizedBox(height: 14),
            PartyButton(buttonKey: const ValueKey('partyShowKeys'), label: t.partyShowKeys, onPressed: e.gmReady),
          ]);
        } else if (team == target) {
          children.add(Text(t.partyListen(teamName(target)),
              key: const ValueKey('partyListen'),
              textAlign: TextAlign.center,
              style: AppTextStyles.display(size: 30, color: targetColor)));
        } else {
          children.add(body(t.partyReadBy(teamName(target), reader), size: 16, weight: FontWeight.w700));
        }
      case ChoiceStep.answering:
        if (team == target) {
          children.addAll([
            Text(t.partyChooseFor(teamName(target)),
                textAlign: TextAlign.center, style: AppTextStyles.display(size: 26, color: targetColor)),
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
                          height: 110,
                          child: ElevatedButton(
                            key: ValueKey('partyChoice${row * 2 + col}'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: targetColor,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            ),
                            onPressed: () => e.choose(target, row * 2 + col),
                            child: Text(_kLetters[row * 2 + col],
                                style: AppTextStyles.display(size: 54, color: partyTeamInk(teams[target]))),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ]);
        } else {
          children.add(body(t.partyChoosing(teamName(target)),
              key: const ValueKey('partyChoosing'), size: 18, weight: FontWeight.w800, color: targetColor));
          if (referee.isReader(me)) {
            children.addAll([
            const SizedBox(height: 10),
            readerPanel(q),
            const SizedBox(height: 8),
            body(t.partyReaderWaiting(teamName(target)),
                key: const ValueKey('partyReaderWaiting'), size: 13, color: colors.muted),
            ]);
          }
        }
      case ChoiceStep.revealed:
        children.addAll([
          Text(
            r.chosen == null
                ? t.partyNobody
                : r.answeredRight
                    ? t.partyChoiceRight(PartyRules.choicePoints)
                    : t.partyChoiceWrong(_kLetters[q.correct]),
            textAlign: TextAlign.center,
            style: AppTextStyles.display(size: 24, color: r.answeredRight ? AppColors.greenBright : AppColors.redBright),
          ),
          const SizedBox(height: 10),
          panel(Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              body(q.question, size: 15, weight: FontWeight.w700, align: TextAlign.left),
              const SizedBox(height: 6),
              for (var i = 0; i < q.answers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: body(
                    '${i == q.correct ? '✓' : i == r.chosen ? '✗' : '  '} ${_kLetters[i]}. ${q.answers[i]}',
                    size: 14,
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
            panel(
              Column(
                key: const ValueKey('partyDidYouKnow'),
                children: [
                  body(t.partyDidYouKnow, size: 12, weight: FontWeight.w800, color: AppColors.gold),
                  const SizedBox(height: 4),
                  body(q.anecdote, size: 13),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          nextButton(),
        ]);
    }
    if (r.step != ChoiceStep.revealed) children.add(skipButton(t.partySkip));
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
      Text(theme.title, key: const ValueKey('partyThemeTitle'), textAlign: TextAlign.center, style: AppTextStyles.display(size: 26)),
      const SizedBox(height: 12),
    ];
    if (r.awaitingStart) {
      // Annonce du thème : rien ne tourne avant le « Commencer » du MJ (ou
      // de l'hôte).
      final starter = teams[r.starter];
      children.addAll([
        panel(Column(
          key: const ValueKey('partyPingIntro'),
          children: [
            body(t.partyPingIntroRules, size: 14),
            const SizedBox(height: 8),
            body(t.partyTurnOf(starter.name),
                size: 16, weight: FontWeight.w800, color: partyTeamColor(starter)),
          ],
        )),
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
                  style: AppTextStyles.body(size: 17, weight: FontWeight.w800, color: partyTeamInk(team))),
              Text(remaining == 0 ? t.partyTimeUp : '${(remaining / 1000).ceil()}',
                  key: const ValueKey('partyCountdown'),
                  style: AppTextStyles.display(size: remaining == 0 ? 30 : 56, color: partyTeamInk(team))),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: remaining / r.turnMs,
                  minHeight: 6,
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
          spacing: 6,
          children: [
            for (var i = 0; i < teams.length; i++)
              Text(teams[i].name,
                  style: AppTextStyles.body(
                          size: 12, weight: FontWeight.w700, color: r.isIn(i) ? partyTeamColor(teams[i]) : colors.muted)
                      .copyWith(decoration: r.isIn(i) ? null : TextDecoration.lineThrough)),
          ],
        ),
        const SizedBox(height: 10),
        if (referee.canJudge(me)) judgeButtons() else body(judgeHint, size: 12, color: colors.muted),
        const SizedBox(height: 4),
        judgeCall(),
        skipButton(t.partyStopTheme, key: const ValueKey('partyStopTheme')),
      ]);
    } else {
      children.addAll([
        body(
          r.winner == null ? t.partyThemeNobody : t.partyThemeWinner(teamName(r.winner!), PartyRules.themePoints),
          size: 18,
          weight: FontWeight.w800,
          color: r.winner == null ? colors.muted : AppColors.goldBright,
        ),
        const SizedBox(height: 10),
        panel(Column(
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
        )),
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
    final children = <Widget>[...top(4, '', highlight: f.winner)];
    final roll = f.roll;

    switch (f.step) {
      case DiceStep.rolling:
        // Un seul lancer pour toute la table, par le MJ (ou l'hôte).
        children.addAll([
          body(t.partyDiceRollOnce, size: 15, weight: FontWeight.w800, color: AppColors.goldBright),
          const SizedBox(height: 10),
          const Center(child: PartyDice(d1: null, d2: null, color: AppColors.goldBright, size: 44)),
          const SizedBox(height: 14),
          if (canPilot)
            PartyButton(buttonKey: const ValueKey('partyRoll'), label: t.partyDiceRoll, onPressed: e.rollDice)
          else
            body(t.partyDiceWaiting, key: const ValueKey('partyDiceWaiting'), size: 13, color: colors.muted),
        ]);
      case DiceStep.racing:
        final countdown = referee.countdownMs(now);
        children.addAll([
          if (roll != null) ...[
            Center(child: PartyDice(d1: roll.$1, d2: roll.$2, color: AppColors.goldBright, size: 36)),
            body(t.partyDiceTotal(roll.$1, roll.$2, f.diceTotal),
                key: const ValueKey('partyDiceTotal'), size: 14, weight: FontWeight.w800, color: AppColors.goldBright),
          ],
          const SizedBox(height: 6),
          for (var i = 0; i < teams.length; i++)
            body('${teamName(i)} : ${t.partyDiceHeadStart(referee.headStart(i))}',
                size: 12, color: i == team ? partyTeamColor(teams[i]) : colors.muted, weight: FontWeight.w700),
          const SizedBox(height: 8),
          if (countdown > 0) ...[
            body(t.partyDiceGetReady, size: 16, weight: FontWeight.w800, color: AppColors.goldBright),
            Text('${(countdown / 1000).ceil()}',
                key: const ValueKey('partyDiceCountdown'),
                textAlign: TextAlign.center,
                style: AppTextStyles.display(size: 72, color: AppColors.goldBright)),
          ] else ...[
            if (pauseBanner(f, team, now) case final banner?) ...[banner, const SizedBox(height: 10)],
            if (team != null) ...myRace(f, team, now) else ...gmRace(f, now),
          ],
        ]);
      case DiceStep.won:
        children.addAll([
          panel(Column(
            children: [
              body(
                f.winner == null ? t.partyDiceNobody(f.answer) : t.partyDiceWinner(teamName(f.winner!), f.answer),
                key: const ValueKey('partyDiceWinner'),
                size: 18,
                weight: FontWeight.w800,
                color: AppColors.goldBright,
              ),
              const SizedBox(height: 8),
              answerBlock(clue, actor: true),
            ],
          )),
          const SizedBox(height: 14),
          nextButton(),
        ]);
    }
    if (f.step != DiceStep.won) children.add(skipButton(t.partySkip));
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

  /// « PAUSE 10 s » en cours : qui l'a mise, compte à rebours, et un message
  /// pour rire (voir lib/data/soiree_pause_messages.dart), différent pour
  /// l'équipe qui a mis pause et pour les autres.
  Widget? pauseBanner(DiceFinal f, int? team, int now) {
    final p = f.pauseAt(now);
    if (p == null) return null;
    final seconds = (f.pauseRemainingMs(now) / 1000).ceil();
    final mine = team == p.team;
    final pauser = teams[p.team];
    final message = pickPauseMessage(
      audience: mine ? PauseAudience.mine : PauseAudience.others,
      family: e.config.family,
      seed: p.startMs ~/ 1000 + (team ?? teams.length),
    );
    final credit = message.credit(settings.locale);
    final text = message.text(settings.locale, team: pauser.name);
    final shown = !message.isQuote
        ? text
        : settings.locale == 'en'
            ? '“$text”'
            : '« $text »';
    return Container(
      key: const ValueKey('partyPauseBanner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: partyTeamColor(pauser).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.goldBright, width: 2),
      ),
      child: Column(
        children: [
          Text(mine ? t.partyPauseMine(seconds) : t.partyPauseOther(pauser.name, seconds),
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 14, weight: FontWeight.w800, color: partyTeamInk(pauser))),
          Text('$seconds',
              key: const ValueKey('partyPauseCountdown'),
              style: AppTextStyles.display(size: 56, color: partyTeamInk(pauser))),
          Text(
            shown,
            key: const ValueKey('partyPauseMessage'),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: partyTeamInk(pauser))
                .copyWith(fontStyle: message.isQuote ? FontStyle.italic : null),
          ),
          if (credit != null)
            Text(credit,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 11, color: partyTeamInk(pauser).withValues(alpha: 0.8))),
        ],
      ),
    );
  }

  /// La course de mon équipe : mon bout de pitch, le titre (lettres du
  /// dernier indice), la saisie.
  List<Widget> myRace(DiceFinal f, int team, int now) {
    final blockedMs = f.isBlocked(team, now) ? PartyRules.wrongGuessBlockMs : 0;
    final blocked = blockedMs > 0;
    final hidden = f.hiddenFor(team, now);
    return [
      if (!hidden) ...[
        body(t.partyDiceClue, size: 12, weight: FontWeight.w800, color: AppColors.gold),
        const SizedBox(height: 4),
        panel(Column(
          children: [
            Text(
              f.pitchFor(team, now),
              key: const ValueKey('partyDicePitch'),
              style: AppTextStyles.body(size: 15, color: colors.cream).copyWith(height: 1.4),
            ),
            const SizedBox(height: 6),
            body(t.partyDiceChars(f.revealedFor(team, now), f.clueLength), size: 11, color: colors.muted),
          ],
        )),
        const SizedBox(height: 10),
      ],
      mask(f.maskFor(team, now), key: const ValueKey('partyDiceMask')),
      body(f.titleLettersAt(now) > 0 ? t.partyDiceTitleHint : t.partyDiceHint, size: 12, color: colors.muted),
      const SizedBox(height: 10),
      if (blocked)
        body(t.partyBlocked(PartyRules.wrongGuessBlockMs ~/ 1000),
            key: const ValueKey('partyBlocked'), size: 14, weight: FontWeight.w800, color: AppColors.redBright),
      TextField(
        key: const ValueKey('partyProposal'),
        controller: s._proposal,
        enabled: !blocked,
        maxLength: PartyRoomLimits.maxProposalLength,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => s._propose(team),
        style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: colors.cream),
        decoration: InputDecoration(
          counterText: '',
          isDense: true,
          filled: true,
          fillColor: colors.bgPanel,
          hintText: t.partyProposalHint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 8),
      PartyButton(
        buttonKey: const ValueKey('partyPropose'),
        label: t.partyPropose,
        color: partyTeamColor(teams[team]),
        textColor: partyTeamInk(teams[team]),
        onPressed: blocked ? null : () => s._propose(team),
      ),
      const SizedBox(height: 8),
      // Une pause par équipe ; grisée pendant celle d'une autre équipe.
      OutlinedButton(
        key: const ValueKey('partyPause'),
        onPressed: f.canPause(team, now) ? () => e.pause(team) : null,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
          side: BorderSide(color: f.canPause(team, now) ? AppColors.goldBright : colors.muted),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(f.hasPaused(team) ? t.partyPauseUsed : t.partyPauseButton,
            style: AppTextStyles.display(size: 18, color: f.canPause(team, now) ? AppColors.goldBright : colors.muted)),
      ),
    ];
  }

  /// Le MJ dédié voit la réponse, la course de chaque équipe (caractères du
  /// pitch montrés) et le titre tel que les équipes le voient.
  List<Widget> gmRace(DiceFinal f, int now) => [
        body(t.partyAnswerLabel(f.answer), size: 15, weight: FontWeight.w800, color: AppColors.greenBright),
        const SizedBox(height: 8),
        for (var i = 0; i < teams.length; i++)
          body('${teamName(i)} : ${t.partyDiceChars(f.revealedFor(i, now), f.clueLength)}',
              size: 12, weight: FontWeight.w800, color: partyTeamColor(teams[i])),
        const SizedBox(height: 8),
        mask(f.maskFor(0, now), key: const ValueKey('partyDiceMask'), size: 22),
      ];

  // ─── Fin ───

  Widget end() {
    final winners = e.winners;
    final ranks = e.ranks;
    return scrollable([
      Align(alignment: Alignment.centerLeft, child: closeButton()),
      banners(),
      const SizedBox(height: 8),
      Text(t.partyEndTitle, textAlign: TextAlign.center, style: AppTextStyles.display(size: 34)),
      const SizedBox(height: 8),
      Text(
        winners.length == 1 ? t.partyWinner(teamName(winners.first)) : t.partyTie,
        key: const ValueKey('partyWinner'),
        textAlign: TextAlign.center,
        style: AppTextStyles.display(size: 26, color: AppColors.goldBright),
      ),
      const SizedBox(height: 16),
      panel(Column(
        children: [
          for (final team in e.standings)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      switch (ranks[team]) { 1 => '🥇', 2 => '🥈', 3 => '🥉', final n => '$n.' },
                      style: const TextStyle(fontSize: 20),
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
                        style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: colors.cream)),
                  ),
                  Text('${e.scores[team]}', style: AppTextStyles.display(size: 24)),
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
        body(t.partyRematchWait, key: const ValueKey('partyRematchWait'), size: 13, color: colors.muted),
      const SizedBox(height: 10),
      Builder(
        builder: (buttonContext) => OutlinedButton.icon(
          key: const ValueKey('partyShare'),
          onPressed: () => s._share(buttonContext),
          icon: const Icon(Icons.share, size: 16, color: AppColors.gold),
          label: Text(t.shareButton, style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
        ),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        key: const ValueKey('partyHome'),
        onPressed: s._leave,
        child: Text(t.partyHome, style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
      ),
    ]);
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

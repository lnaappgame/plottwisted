import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/soiree_data.dart';
import '../l10n/app_localizations.dart';
import '../models/puzzle.dart';
import '../services/analytics_service.dart';
import '../services/app_settings.dart';
import '../services/game_state.dart';
import '../services/share_service.dart';
import '../services/sound_service.dart';
import '../soiree/party_clock.dart';
import '../soiree/party_config.dart';
import '../soiree/party_content.dart';
import '../soiree/party_engine.dart';
import '../soiree/party_rounds.dart';
import '../soiree/party_rules.dart';
import '../soiree/party_transport.dart';
import '../theme/app_theme.dart';
import '../widgets/scifi_background.dart';
import '../widgets/soiree_widgets.dart';

const _kLetters = ['A', 'B', 'C', 'D'];

/// Une partie du mode Soirée sur un seul téléphone, posé entre les équipes.
/// Aucune pub pendant la partie.
class SoireePartyScreen extends StatefulWidget {
  final PartyConfig config;
  /// Soirée jouée (la soirée d'essai par défaut ; l'écran de choix passe la soirée choisie).
  final SoireeContent? content;

  /// Horloge de la partie (tests) ; l'heure du téléphone par défaut.
  @visibleForTesting
  final PartyClock? clock;

  const SoireePartyScreen({super.key, required this.config, this.content, this.clock});

  @override
  State<SoireePartyScreen> createState() => _SoireePartyScreenState();
}

class _SoireePartyScreenState extends State<SoireePartyScreen> {
  late PartyConfig _config;
  late PartyEngine _engine;
  late AnalyticsService _analytics;
  Timer? _ticker;

  /// Durée de la partie (s), connue une fois la finale terminée ;
  /// `party_end` part en quittant l'écran de fin.
  int? _partySeconds;
  bool _endLogged = false;

  // État d'affichage seulement (jamais dans le moteur).
  bool _bonus = false;
  int _readerReadyFor = -1;
  int? _timeoutSentFor;

  @override
  void initState() {
    super.initState();
    _analytics = context.read<GameState>().analytics;
    _config = widget.config;
    _startEngine();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _startEngine() {
    _engine = PartyEngine.fromContent(widget.content ?? kSoireeEssai, _config, LocalPartyTransport(clock: widget.clock));
    _engine.onRoundEnd = (round, seconds) => _analytics.logPartyRound(round: round, seconds: seconds);
    _engine.onPartyEnd = (seconds) => _partySeconds = seconds;
    _partySeconds = null;
    _endLogged = false;
    _readerReadyFor = -1;
    _timeoutSentFor = null;
    _bonus = false;
    _analytics.logPartyStart(
      mode: _config.link.name,
      teams: _config.teamCount,
      players: _config.players,
      family: _config.family,
    );
    _engine.startParty();
    // Écouté après le lancement : rien à reconstruire pendant initState.
    _engine.addListener(_onEngineChanged);
  }

  void _onEngineChanged() {
    if (mounted) setState(() {});
  }

  void _setBonus(bool value) => setState(() => _bonus = value);

  void _markReaderReady(int question) => setState(() => _readerReadyFor = question);

  /// Rafraîchit l'écran pour ce qui dépend du temps (mots du pitch, 10 s du
  /// ping-pong), et déclare la fin des 10 s du ping-pong.
  void _tick() {
    if (!mounted || _engine.intro) return;
    switch (_engine.stage) {
      case PartyStage.round1:
        if (!_engine.pitchRound.resolved && _engine.pitchRound.buzzTeam == null) setState(() {});
      case PartyStage.round3:
        final r = _engine.pingPongRound;
        if (r.themeOver) return;
        setState(() {});
        // Une petite seconde de grâce pour le validateur, puis le temps
        // écoulé compte comme un raté.
        if (_engine.now >= r.turnStartMs + r.turnMs + 800 && _timeoutSentFor != r.turnStartMs) {
          _timeoutSentFor = r.turnStartMs;
          _engine.timeout(r.currentTeam);
        }
      default:
        break;
    }
  }

  void _logEnd({required bool rematch}) {
    if (_endLogged || _partySeconds == null) return;
    _endLogged = true;
    _analytics.logPartyEnd(seconds: _partySeconds!, rematch: rematch);
  }

  void _rematch() {
    _logEnd(rematch: true);
    _engine.removeListener(_onEngineChanged);
    final old = _engine;
    unawaited(old.dispose().then((_) => old.transport.close()));
    _config = _config.rematch(math.Random().nextInt(1 << 31));
    _startEngine();
    setState(() {});
  }

  void _home() {
    _logEnd(rematch: false);
    Navigator.of(context).pop();
  }

  Future<void> _confirmQuit() async {
    final t = AppLocalizations.of(context);
    final settings = context.read<AppSettings>();
    final colors = AppColors(settings.isLightTheme);
    final quit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgPanel2,
        title: Text(t.partyQuitTitle, style: AppTextStyles.display(size: 20)),
        content: Text(t.partyQuitBody, style: AppTextStyles.body(size: 14, color: colors.cream)),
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
    if (quit == true && mounted) Navigator.of(context).pop();
  }

  void _share(BuildContext buttonContext) {
    final t = AppLocalizations.of(context);
    final ranks = _engine.ranks;
    final ranking = ShareService.partyRanking([
      for (final team in _engine.standings)
        (name: _config.teams[team].name, score: _engine.scores[team], rank: ranks[team]),
    ]);
    ShareService.share(
        buttonContext, t.partyShareText(_config.teamCount, ranking, ShareService.link(ShareService.sourceParty)));
    _analytics.logShare(content: 'party_score');
  }

  void _judge({required bool correct}) {
    final settings = context.read<AppSettings>();
    if (settings.sfxOn) {
      final sound = context.read<SoundService>();
      correct ? sound.playCorrect() : sound.playWrong();
    }
    _engine.judge(correct: correct, bonus: _bonus);
    _bonus = false;
  }

  @override
  void dispose() {
    if (_engine.stage == PartyStage.end) _logEnd(rematch: false);
    _ticker?.cancel();
    _engine.removeListener(_onEngineChanged);
    final engine = _engine;
    unawaited(engine.dispose().then((_) => engine.transport.close()));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    final stage = _engine.stage;
    final view = _PartyView(this, t, colors, settings);
    final Widget body = switch (stage) {
      PartyStage.setup => const SizedBox.shrink(),
      _ when _engine.intro => view.intro(),
      PartyStage.round1 => view.pitch(),
      PartyStage.round2 => view.choice(),
      PartyStage.round3 => view.pingPong(),
      PartyStage.finale => view.finale(),
      PartyStage.end => view.end(),
    };
    return PopScope(
      canPop: stage == PartyStage.end,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmQuit();
      },
      child: SciFiScaffold(baseColor: colors.bgDeep, body: SafeArea(child: body)),
    );
  }
}

/// Construction des vues de chaque étape (regroupées pour partager le
/// contexte : moteur, textes, couleurs).
class _PartyView {
  _PartyView(this.s, this.t, this.colors, this.settings);

  final _SoireePartyScreenState s;
  final AppLocalizations t;
  final AppColors colors;
  final AppSettings settings;

  PartyEngine get e => s._engine;
  PartyConfig get config => s._config;
  List<PartyTeam> get teams => config.teams;
  String teamName(int team) => teams[team].name;

  // ─── Éléments communs ───

  String roundLabel(int number) => number == 4 ? t.partyFinalLabel : t.partyRoundLabel(number);

  String roundName(int number) => switch (number) {
        1 => t.partyRound1Name,
        2 => t.partyRound2Name,
        3 => t.partyRound3Name,
        _ => t.partyFinalName,
      };

  Widget header(int roundNumber, String progress) => Row(
        children: [
          InkWell(
            key: const ValueKey('partyQuit'),
            onTap: s._confirmQuit,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: colors.bgPanel, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.close, color: AppColors.goldBright, size: 16),
            ),
          ),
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

  Widget scores({int? highlight}) => PartyScoreStrip(teams: teams, scores: e.scores, highlight: highlight);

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

  Text body(String text,
          {double size = 14, Color? color, FontWeight weight = FontWeight.w400, TextAlign? align, Key? key}) =>
      Text(text,
          key: key,
          textAlign: align ?? TextAlign.center,
          style: AppTextStyles.body(size: size, weight: weight, color: color ?? colors.cream).copyWith(height: 1.35));

  Widget nextButton() =>
      PartyButton(buttonKey: const ValueKey('partyNext'), label: t.partyNext, onPressed: e.next);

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

  String get judgeHint => config.hasDedicatedGm ? t.partyJudgeGm : t.partyJudgeOthers;

  /// « En cas de doute, le maître du jeu (ou l'équipe adverse) tranche. »
  Widget judgeCall() => body(t.partyJudgeCall, size: 11, color: colors.muted);

  Widget skipButton(String label, {Key key = const ValueKey('partySkip')}) => Center(
        child: TextButton(
          key: key,
          onPressed: e.skip,
          child: Text(label, style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: colors.muted)),
        ),
      );

  /// Le pitch, avec ses [shown] premiers mots ; les noms en couleur.
  Widget pitchCard(PitchQuestion q, int shown) => panel(
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 90),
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

  Widget scrollable(List<Widget> children) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  // ─── Carton d'annonce d'une manche ───

  Widget intro() {
    final number = e.round!.number;
    final rules = switch (number) {
      1 => t.partyRound1Rules,
      2 => t.partyRound2Rules,
      3 => t.partyRound3Rules,
      _ => t.partyFinalRules,
    };
    return scrollable([
      Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          key: const ValueKey('partyQuit'),
          onTap: s._confirmQuit,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: colors.bgPanel, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.close, color: AppColors.goldBright, size: 16),
          ),
        ),
      ),
      const SizedBox(height: 18),
      Text(roundLabel(number),
          textAlign: TextAlign.center,
          style: AppTextStyles.body(size: 13, weight: FontWeight.w800, color: AppColors.gold).copyWith(letterSpacing: 3)),
      Text(roundName(number).toUpperCase(),
          key: const ValueKey('partyRoundName'), textAlign: TextAlign.center, style: AppTextStyles.display(size: 40)),
      const SizedBox(height: 14),
      panel(Column(
        children: [
          body(rules),
          if (number == 1 && !config.family) ...[const SizedBox(height: 8), body(t.partyRound1Bonus, color: AppColors.goldBright)],
          if (number == 2) ...[
            const SizedBox(height: 8),
            body(config.hasDedicatedGm ? t.partyReaderGm : t.partyGmRotatingHelp, size: 12, color: colors.muted),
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
      PartyButton(buttonKey: const ValueKey('partyGo'), label: t.partyGo, onPressed: e.startRound),
    ]);
  }

  // ─── Manche 1 : Le Pitch ───

  Widget pitch() {
    final r = e.pitchRound;
    final q = r.current;
    final now = e.now;
    final answering = r.buzzTeam;
    final result = r.result;
    return PartyBuzzerFrame(
      teams: teams,
      canBuzz: r.canBuzz,
      locked: r.locked,
      answering: answering,
      onBuzz: e.buzz,
      buzzLabel: t.partyBuzz,
      vibrate: settings.vibrationsOn,
      child: scrollable([
        header(1, t.partyQuestionOf(r.index + 1, r.length)),
        const SizedBox(height: 8),
        scores(highlight: answering ?? result?.team),
        const SizedBox(height: 10),
        pitchCard(q, r.wordsShownAt(now)),
        const SizedBox(height: 10),
        if (result != null) ...[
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
        ] else if (answering != null) ...[
          body(t.partyAnswering(teamName(answering)), size: 17, weight: FontWeight.w800, color: AppColors.goldBright),
          body(judgeHint, size: 12, color: colors.muted),
          const SizedBox(height: 8),
          HoldToReveal(
            key: const ValueKey('partyHold'),
            hint: t.partyHoldToSee,
            colors: colors,
            revealed: answerBlock(q),
          ),
          if (q.hasBonus)
            CheckboxListTile(
              key: const ValueKey('partyBonus'),
              value: s._bonus,
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.gold,
              onChanged: (v) => s._setBonus(v ?? false),
              title: Text(q.bonusIsActor ? t.partyBonusCheckActor : t.partyBonusCheck, style: AppTextStyles.body(size: 13, color: colors.cream)),
            ),
          const SizedBox(height: 6),
          judgeButtons(),
          const SizedBox(height: 4),
          judgeCall(),
        ] else ...[
          body(t.partyPointsInPlay(r.pointsAt(now)), size: 13, color: AppColors.goldBright, weight: FontWeight.w700),
          if (r.locked.isNotEmpty) body(t.partyHandPasses, size: 12, color: colors.muted),
          skipButton(t.partySkip),
        ],
      ]),
    );
  }

  // ─── Manche 2 : Choix absurde ───

  Widget choice() {
    final r = e.choiceRound;
    final q = r.current;
    final target = r.targetTeam;
    final targetColor = partyTeamColor(teams[target]);
    final children = <Widget>[
      header(2, t.partyQuestionOf(r.index + 1, r.length)),
      const SizedBox(height: 8),
      scores(highlight: target),
      const SizedBox(height: 14),
    ];
    switch (r.step) {
      case ChoiceStep.reading when s._readerReadyFor != r.index:
        children.addAll([
          panel(
            Column(
              children: [
                Text(t.partyQuestionFor(teamName(target)),
                    textAlign: TextAlign.center, style: AppTextStyles.display(size: 26, color: targetColor)),
                const SizedBox(height: 10),
                body(r.readerTeam == null ? t.partyReaderGm : t.partyReaderTeam(teamName(r.readerTeam!)),
                    size: 15, weight: FontWeight.w700),
                const SizedBox(height: 10),
                body(t.partyDontLook(teamName(target)), color: AppColors.redBright, weight: FontWeight.w800),
              ],
            ),
            border: targetColor,
          ),
          const SizedBox(height: 16),
          PartyButton(
            buttonKey: const ValueKey('partyIAmReader'),
            label: t.partyIAmReader,
            onPressed: () => s._markReaderReady(r.index),
          ),
        ]);
      case ChoiceStep.reading:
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
          body(t.partyReadAloud, size: 12, color: colors.muted),
          const SizedBox(height: 8),
          panel(Column(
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
          )),
          const SizedBox(height: 10),
          HoldToReveal(
            key: const ValueKey('partyHold'),
            hint: t.partyHoldCorrect,
            colors: colors,
            revealed: body(t.partyCorrectIs('${_kLetters[q.correct]} · ${q.answers[q.correct]}'),
                size: 15, weight: FontWeight.w800, color: AppColors.greenBright),
          ),
          const SizedBox(height: 14),
          PartyButton(buttonKey: const ValueKey('partyShowKeys'), label: t.partyShowKeys, onPressed: e.gmReady),
        ]);
      case ChoiceStep.answering:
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
      case ChoiceStep.revealed:
        children.addAll([
          Text(
            r.answeredRight ? t.partyChoiceRight(PartyRules.choicePoints) : t.partyChoiceWrong(_kLetters[q.correct]),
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
      header(3, t.partyQuestionOf(r.index + 1, r.length)),
      const SizedBox(height: 8),
      scores(highlight: r.themeOver ? r.winner : r.currentTeam),
      const SizedBox(height: 12),
      body(t.partyThemeLabel(r.index + 1, r.length), size: 12, color: AppColors.gold, weight: FontWeight.w800),
      Text(theme.title,
          key: const ValueKey('partyThemeTitle'), textAlign: TextAlign.center, style: AppTextStyles.display(size: 26)),
      const SizedBox(height: 12),
    ];
    if (!r.themeOver) {
      final team = teams[r.currentTeam];
      final remaining = r.remainingMs(now);
      children.addAll([
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: partyTeamColor(team), borderRadius: BorderRadius.circular(16)),
          child: Column(
            children: [
              Text(t.partyTurnOf(team.name),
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
                          size: 12,
                          weight: FontWeight.w700,
                          color: r.isIn(i) ? partyTeamColor(teams[i]) : colors.muted)
                      .copyWith(decoration: r.isIn(i) ? null : TextDecoration.lineThrough)),
          ],
        ),
        const SizedBox(height: 10),
        body(judgeHint, size: 12, color: colors.muted),
        const SizedBox(height: 6),
        judgeButtons(),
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

  // ─── Finale « Double twist » ───

  Widget finale() {
    final f = e.finaleRound;
    if (f is! TwistFinal) {
      // La finale aux dés n'existe qu'en mode connecté (phase 2).
      return const SizedBox.shrink();
    }
    final q = f.current;
    final answering = f.buzzTeam;
    final children = <Widget>[
      header(4, t.partyQuestionOf(f.index + 1, f.length)),
      const SizedBox(height: 8),
      scores(highlight: answering),
      const SizedBox(height: 10),
      if (f.step == TwistStep.title) body(t.partyFindTitle, size: 15, weight: FontWeight.w800, color: AppColors.goldBright),
      const SizedBox(height: 6),
      pitchCard(q, q.tokens.length),
      const SizedBox(height: 10),
    ];
    if (f.step == TwistStep.done) {
      children.addAll([
        panel(Column(
          children: [
            body(t.partyItWas, size: 12, color: AppColors.gold, weight: FontWeight.w800),
            answerBlock(q, actor: true),
            const SizedBox(height: 8),
            if (f.titleTeam == null)
              body(t.partyNobody, size: 15, weight: FontWeight.w800, color: colors.muted)
            else
              body(t.partyTeamScored(teamName(f.titleTeam!), PartyRules.twistTitlePoints),
                  size: 15, weight: FontWeight.w800, color: AppColors.goldBright),
            if (f.twistTeam != null)
              body('🌀 ${t.partyTeamScored(teamName(f.twistTeam!), PartyRules.twistNamePoints)}',
                  size: 15, weight: FontWeight.w800, color: AppColors.goldBright),
          ],
        )),
        const SizedBox(height: 12),
        nextButton(),
      ]);
    } else {
      if (f.step == TwistStep.twist && q.redName != null) {
        children.add(panel(
          body(t.partyTwistQuestion(q.redName!), size: 15, weight: FontWeight.w800, color: AppColors.goldBright),
          border: colors.forNameColor(NameColor.red),
        ));
        children.add(const SizedBox(height: 8));
        if (answering != null && answering == f.titleTeam) {
          children.add(body(t.partyTwistTurn(teamName(answering)), size: 13));
        }
      }
      if (answering != null) {
        children.addAll([
          body(t.partyAnswering(teamName(answering)), size: 17, weight: FontWeight.w800, color: AppColors.goldBright),
          body(judgeHint, size: 12, color: colors.muted),
          const SizedBox(height: 8),
          HoldToReveal(
            key: const ValueKey('partyHold'),
            hint: t.partyHoldToSee,
            colors: colors,
            revealed: f.step == TwistStep.title
                ? Text(q.answerLine, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22))
                : Column(
                    children: [
                      body(t.partyRedNameActor(q.redName ?? '', q.redActor ?? ''), weight: FontWeight.w800),
                      if (q.redFilm != null) body(t.partyRedNameFrom(q.redName ?? '', q.redFilm!), weight: FontWeight.w800),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          judgeButtons(),
          const SizedBox(height: 4),
          judgeCall(),
        ]);
      } else {
        if (f.locked.isNotEmpty) children.add(body(t.partyHandPasses, size: 12, color: colors.muted));
        children.add(skipButton(t.partySkip));
      }
    }
    return PartyBuzzerFrame(
      teams: teams,
      canBuzz: f.canBuzz,
      locked: f.locked,
      answering: answering,
      onBuzz: e.buzz,
      buzzLabel: t.partyBuzz,
      vibrate: settings.vibrationsOn,
      child: scrollable(children),
    );
  }

  // ─── Fin ───

  Widget end() {
    final winners = e.winners;
    final ranks = e.ranks;
    return scrollable([
      const SizedBox(height: 16),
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
      PartyButton(buttonKey: const ValueKey('partyRematch'), label: t.partyRematch, onPressed: s._rematch),
      const SizedBox(height: 10),
      Builder(
        builder: (buttonContext) => OutlinedButton.icon(
          key: const ValueKey('partyShare'),
          onPressed: () => s._share(buttonContext),
          icon: const Icon(Icons.share, size: 16, color: AppColors.gold),
          label: Text(t.shareButton,
              style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
        ),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        key: const ValueKey('partyHome'),
        onPressed: s._home,
        child: Text(t.partyHome, style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
      ),
    ]);
  }
}

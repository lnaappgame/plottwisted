import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/joker.dart';
import '../../models/puzzle.dart';
import '../../services/app_settings.dart';
import '../../services/daily_riddle_state.dart';
import '../../services/game_state.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/joker_style.dart';
import '../data/continent_data.dart' show MapAssets;
import '../logic/daily_config.dart';
import '../logic/daily_qcm.dart';
import '../logic/daily_riddle.dart';
import 'common.dart';
import 'qcm_widgets.dart';

// L'énigme du jour (2.2.0), d'après la maquette https://claude.ai/artifact/VwGSvgNpxDWbRh89GnV9Z3 : la même énigme pour
// tous (celle de la page web), le pitch avec ses noms piégés et 4 titres au choix, la semaine du joueur, le rattrapage
// d'hier, la révélation, la récompense et, après la 2e énigme trouvée, la proposition de rappel. Les choix encore ouverts
// sont dans lib/continent/logic/daily_config.dart.

const _kMuted = Color(0xFF9C8D78);
const _kCream = Color(0xFFECE3D2);

String _weekdayLong(BuildContext context, DateTime d) => tr(
    context,
    const ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'][d.weekday - 1],
    const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][d.weekday - 1]);

String _weekdayShort(BuildContext context, DateTime d) => tr(context,
    const ['lun', 'mar', 'mer', 'jeu', 'ven', 'sam', 'dim'][d.weekday - 1], const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]);

String _month(BuildContext context, DateTime d) => tr(
    context,
    const ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'][d.month - 1],
    const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][d.month - 1]);

/// « jeudi 14 janvier » / « Thursday, January 14 » ; le premier du mois s'écrit « 1er » en français.
String dailyDateLine(BuildContext context, int day) {
  final d = DailyCalendar.dateOf(day);
  final jour = d.day == 1 ? '1er' : '${d.day}';
  return tr(context, '${_weekdayLong(context, d)} $jour ${_month(context, d)}',
      '${_weekdayLong(context, d)}, ${_month(context, d)} ${d.day}');
}

/// « 15 h 48 » / « 15h 48m » avant le prochain changement d'énigme (minuit, heure du téléphone) ; « 12 min » sous
/// l'heure. Arrondi à la minute supérieure, comme le compte à rebours de l'offre : jamais « 0 min ».
String dailyCountdown(BuildContext context, DateTime now) {
  final left = DailyCalendar.nextChange(now).difference(now);
  final minutes = left.inSeconds <= 0 ? 1 : (left.inSeconds + 59) ~/ 60;
  final h = minutes ~/ 60, m = minutes % 60;
  final mm = m.toString().padLeft(2, '0');
  if (h == 0) return '$m min';
  return tr(context, '$h h $mm', '${h}h ${mm}m');
}

/// « INDICE » -> « Indice » (les noms de jokers sont écrits en capitales pour les boutons).
String _capitalized(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();

String _days(BuildContext context, int n) => tr(context, n > 1 ? '$n jours' : '$n jour', n == 1 ? '$n day' : '$n days');

class DailyScreen extends StatefulWidget {
  /// Le jour à jouer en arrivant : celui d'aujourd'hui (ou, s'il est trouvé, sa révélation).
  final int? startDay;

  /// Bouton « Continuer l'aventure » sur l'écran « Trouvée » (demande de PT prime, 21/12) : l'écran se ferme avec
  /// `true` et la carte fait comme son bouton CONTINUER. Faux quand il n'y a rien à continuer (tout est conquis).
  final bool canContinue;
  const DailyScreen({super.key, this.startDay, this.canContinue = false});

  /// Ouvre l'énigme du jour ; `true` au retour : le joueur a touché « Continuer l'aventure ».
  static Future<bool?> open(BuildContext context, {int? day, bool canContinue = false}) => Navigator.of(context)
      .push(MaterialPageRoute<bool>(builder: (_) => DailyScreen(startDay: day, canContinue: canContinue)));

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> with WidgetsBindingObserver {
  late int _day;
  late DailyQcm _qcm;
  final Set<int> _struck = {};
  DailySolve? _result;
  bool _busy = false;
  int _hour = kDailyReminderDefaultHour;
  bool _reminderDone = false;
  final Set<int> _shownLogged = {};

  /// Le mot d'explication quand l'écran change de jour tout seul (minuit passé, horloge reculée).
  String? _notice;
  Timer? _ticker;

  DailyRiddleState get _daily => context.read<DailyRiddleState>();

  @override
  void initState() {
    super.initState();
    _setDay(widget.startDay ?? context.read<DailyRiddleState>().today);
    // L'écran se remet à l'heure : au retour au premier plan et chaque minute (le compte à rebours aussi).
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  void _tick() {
    if (!mounted) return;
    if (!_syncDay()) setState(() {});
  }

  void _setDay(int day) {
    _day = day;
    _qcm = DailyQcm.forDay(day);
    _struck.clear();
    _result = null;
    _notice = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _logShown());
  }

  /// Le jour affiché ne peut plus rien rapporter : le futur (horloge reculée), ou un jour passé qui n'est ni le
  /// rattrapage d'hier ni une récompense que le joueur est en train de lire.
  bool _dayIsStale(DailyRiddleState daily) {
    final today = daily.today;
    if (_day == today) return false;
    if (_day > today) return true;
    if (_result != null) return false;
    return !(daily.catchUpDay == _day && !daily.streak.isSolved(_day));
  }

  /// Minuit est passé (ou l'horloge a bougé) : l'écran passe à l'énigme d'aujourd'hui, avec un mot d'explication.
  /// Vrai si le jour a changé.
  bool _syncDay() {
    final daily = _daily;
    if (!_dayIsStale(daily)) return false;
    final en = isEn(context);
    final past = _day < daily.today;
    setState(() {
      _setDay(daily.today);
      // Horloge reculée (jour affiché dans le futur) : on revient sans dire « minuit » à tort.
      if (past) {
        _notice = en ? "It's past midnight: here's today's riddle." : "Minuit est passé : voici l'énigme d'aujourd'hui.";
      }
    });
    return true;
  }

  void _logShown() {
    if (!mounted) return;
    final daily = _daily;
    if (daily.streak.isSolved(_day) || !_shownLogged.add(_day)) return;
    context
        .read<GameState>()
        .analytics
        .logDailyShown(number: DailyCalendar.numberFor(_day), catchUp: _day != daily.today);
  }

  Future<void> _tap(int i) async {
    if (_busy || _struck.contains(i)) return;
    // Minuit est passé écran ouvert : l'énigme affichée ne rapporte plus rien, on passe à celle d'aujourd'hui.
    if (_syncDay()) return;
    if (i != _qcm.answer) {
      setState(() => _struck.add(i));
      return;
    }
    _busy = true;
    try {
      // Tout ce dont la récompense a besoin est pris AVANT l'attente : si l'écran se ferme pendant la sauvegarde de
      // la série, les jokers sont quand même crédités (jamais une énigme trouvée sans sa récompense).
      final daily = _daily;
      final game = context.read<GameState>();
      final notifications = context.read<NotificationService?>();
      final loc = isEn(context) ? 'en' : 'fr';
      final day = _day;
      final r = await daily.solve(day);
      if (r == null) {
        // Une bonne réponse ne reste jamais sans effet : le jour n'est plus jouable, on le dit.
        if (mounted && !_syncDay()) {
          setState(() {
            if (daily.clockBehind) {
              _notice = loc == 'en'
                  ? "Your phone's clock is behind: set it right to play the daily riddle."
                  : "L'horloge de ton téléphone est en retard : remets-la à l'heure pour jouer l'énigme du jour.";
            }
          });
        }
        return;
      }
      final kinds = dailyJokerKinds(day, r);
      game.grantJokers(
        hint: kinds[JokerKind.hint] ?? 0,
        reveal: kinds[JokerKind.reveal] ?? 0,
        eliminate: kinds[JokerKind.eliminate] ?? 0,
        actor: kinds[JokerKind.actor] ?? 0,
        character: kinds[JokerKind.character] ?? 0,
        redJoker: r.redJokers,
      );
      game.analytics.logDailySolved(number: DailyCalendar.numberFor(day), streak: r.streak, catchUp: r.catchUp);
      notifications?.refreshDailyRiddleReminder(locale: loc);
      // Sans attendre les 600 ms de la sauvegarde habituelle, comme la livraison d'un achat : appli tuée juste
      // après « trouvée », les jokers sont déjà sur le disque (et la série ne peut plus les redonner : elle est écrite).
      await game.flushSave();
      if (mounted) setState(() => _result = r);
    } finally {
      _busy = false;
    }
  }

  Future<void> _answerReminder(bool accepted) async {
    final daily = _daily;
    final game = context.read<GameState>();
    final notifications = context.read<NotificationService?>();
    final loc = isEn(context) ? 'en' : 'fr';
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _reminderDone = true);
    await daily.answerReminder(accepted: accepted, hour: _hour);
    var blocked = false;
    if (accepted) {
      // Le téléphone refuse les notifications : « oui » ne doit pas laisser croire que le rappel est posé.
      final granted = await notifications?.enableDailyRiddleReminder(locale: loc) ?? true;
      if (!granted) {
        blocked = true;
        await daily.setReminder(on: false, byPlayer: false);
        messenger.showSnackBar(SnackBar(
            key: const ValueKey('dailyReminderBlocked'),
            duration: const Duration(seconds: 6),
            content: Text(dailyReminderBlockedMessage(loc))));
      }
    }
    game.analytics.logReminderOptin(accepted: accepted, hour: _hour, place: 'daily', systemBlocked: blocked);
  }

  @override
  Widget build(BuildContext context) {
    final daily = context.watch<DailyRiddleState>();
    final today = daily.today;
    final solved = daily.streak.isSolved(_day);
    final catchUp = daily.catchUpDay;
    final streak = daily.currentStreak;

    return Stack(
      fit: StackFit.expand,
      children: [
        const _Backdrop(),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  key: const ValueKey('dailyList'),
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
                  children: [
                    Row(
                      children: [
                        HudIconButton(
                          buttonKey: const ValueKey('dailyBack'),
                          icon: Icons.arrow_back,
                          tooltip: tr(context, 'Retour à la carte', 'Back to the map'),
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(tr(context, 'ÉNIGME DU JOUR', 'DAILY RIDDLE'),
                                style: AppTextStyles.display(size: 30, color: AppColors.goldBright)),
                          ),
                        ),
                        if (streak > 0) HudChip(chipKey: const ValueKey('dailyStreak'), leading: '🔥', text: _days(context, streak)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr(context, 'N° ${DailyCalendar.numberFor(_day)} · ${dailyDateLine(context, _day)} · la même pour tous les joueurs',
                          'No. ${DailyCalendar.numberFor(_day)} · ${dailyDateLine(context, _day)} · same for everyone'),
                      key: const ValueKey('dailyLine'),
                      style: AppTextStyles.body(size: 12, color: const Color(0xFFCFC3AE)),
                    ),
                    const SizedBox(height: 10),
                    _WeekRow(today: today, playing: _day, daily: daily),
                    if (_notice != null) ...[
                      const SizedBox(height: 10),
                      QcmInfoBox(key: const ValueKey('dailyNotice'), icon: '🕛', text: _notice!),
                    ],
                    if (catchUp != null && _day == today) ...[
                      const SizedBox(height: 10),
                      _CatchUpCard(onTap: () => setState(() => _setDay(catchUp))),
                    ],
                    // Seulement tant qu'elle reste à trouver : une fois rattrapée, l'encadré n'a plus rien à demander.
                    if (_day != today && !solved && _day == catchUp) ...[
                      const SizedBox(height: 10),
                      QcmInfoBox(
                          icon: '↩',
                          text: tr(context, "Rattrapage : l'énigme d'hier. Trouve-la et ta série continue.",
                              "Catch-up: yesterday's riddle. Solve it to keep your streak going.")),
                    ],
                    const SizedBox(height: 12),
                    if (!solved) ..._riddle(context) else ..._solved(context, daily),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _riddle(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final loc = isEn(context) ? 'en' : 'fr';
    final titles = _qcm.titles(loc);
    return [
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // « Titre », pas « film » : un jour sur cinq, l'énigme du calendrier est une série.
            Text(tr(context, 'QUEL EST LE BON TITRE ?', 'PICK THE RIGHT TITLE'),
                style: AppTextStyles.body(size: 11.5, weight: FontWeight.w800, color: AppColors.goldBright)
                    .copyWith(letterSpacing: 1.2)),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(children: dailyPitchSpans(_qcm.puzzle, loc, colors, colorblind: settings.colorblindMode)),
              key: const ValueKey('dailyPitch'),
              style: AppTextStyles.body(size: 17, color: _kCream).copyWith(height: 1.4),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < titles.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: QcmChoiceTile(
            key: ValueKey('dailyChoice$i'),
            label: titles[i],
            state: _struck.contains(i) ? QcmTileState.trap : QcmTileState.idle,
            onTap: () => _tap(i),
          ),
        ),
      const SizedBox(height: 4),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: tr(context, 'Récompense : ', 'Reward: ')),
          TextSpan(
              text: tr(context, '1 joker', '1 joker'),
              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.goldBright)),
          // Le bonus revient tous les 7 jours d'affilée et s'ajoute au joker du jour.
          TextSpan(text: tr(context, ' · tous les 7 jours d\'affilée : ', ' · every 7 days in a row: ')),
          TextSpan(
              text: tr(context, '+3 jokers et 1 joker rouge', '+3 jokers and 1 red joker'),
              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.goldBright)),
        ]),
        key: const ValueKey('dailyRewardLine'),
        textAlign: TextAlign.center,
        style: AppTextStyles.body(size: 11.5, color: _kMuted),
      ),
    ];
  }

  List<Widget> _solved(BuildContext context, DailyRiddleState daily) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final loc = isEn(context) ? 'en' : 'fr';
    final p = _qcm.puzzle;
    final r = _result;
    final t = AppLocalizations.of(context);
    final now = daily.clock();
    final streak = daily.currentStreak;
    final every = kDailyRewards.weeklyEvery;
    return [
      _Panel(
        child: Column(
          children: [
            Text(p.titleFor(loc),
                key: const ValueKey('dailyAnswer'),
                textAlign: TextAlign.center,
                style: AppTextStyles.display(size: 34, color: AppColors.goldBright)),
            Text(p.year, style: AppTextStyles.body(size: 12.5, color: _kMuted)),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(children: dailyRevealSpans(context, p, loc, colors, colorblind: settings.colorblindMode)),
              key: const ValueKey('dailyReveal'),
              style: AppTextStyles.body(size: 14, color: _kCream).copyWith(height: 1.45),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (r != null)
        // Les deux cartes à la même hauteur (dans une liste, la hauteur n'est pas bornée sans IntrinsicHeight).
        IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _SmallCard(
                key: const ValueKey('dailyRewardCard'),
                title: tr(context, '+${r.jokers} joker${r.jokers > 1 ? 's' : ''}', '+${r.jokers} joker${r.jokers > 1 ? 's' : ''}') +
                    (r.redJokers > 0 ? tr(context, ' +${r.redJokers} rouge', ' +${r.redJokers} red') : ''),
                text: r.weeklyBonuses > 0
                    ? tr(context, 'dont le bonus de la semaine', 'weekly bonus included')
                    : '${dailyJokerOf(_day).icon} ${_capitalized(jokerName(dailyJokerOf(_day), t))}',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SmallCard(
                key: const ValueKey('dailyStreakCard'),
                title: '🔥 ${_days(context, streak)}',
                text: r.weeklyBonuses > 0
                    ? tr(context, 'bonus de la semaine gagné !', 'weekly bonus earned!')
                    : streak == 1 && daily.streak.best > 1
                        ? tr(context, 'Nouvelle série ! Ta meilleure : ${_days(context, daily.streak.best)}.',
                            'New streak! Your best: ${_days(context, daily.streak.best)}.')
                        : _weeklyLeft(context, streak, every),
              ),
            ),
          ],
        ),
        ),
      if (r != null) const SizedBox(height: 10),
      Text(
        // Rattrapage d'hier trouvé alors que celle d'aujourd'hui reste à jouer : pas de compte à rebours, elle est là.
        _day != daily.today && !daily.solvedToday
            ? tr(context, "✓ Rattrapée · celle d'aujourd'hui t'attend", "✓ Caught up · today's riddle is waiting")
            : tr(context, '✓ Trouvée · la suivante dans ${dailyCountdown(context, now)}',
                '✓ Solved · next one in ${dailyCountdown(context, now)}'),
        key: const ValueKey('dailyNext'),
        textAlign: TextAlign.center,
        style: AppTextStyles.body(size: 12.5, weight: FontWeight.w700, color: const Color(0xFFCFC3AE)),
      ),
      // Rattrapage d'hier trouvé : l'énigme d'aujourd'hui, si elle reste à jouer.
      if (_day != daily.today && !daily.solvedToday) ...[
        const SizedBox(height: 10),
        Center(
          child: OutlinedButton(
            key: const ValueKey('dailyToToday'),
            onPressed: () => setState(() => _setDay(daily.today)),
            style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.goldBright)),
            child: Text(tr(context, "L'ÉNIGME D'AUJOURD'HUI", "TODAY'S RIDDLE"),
                style: AppTextStyles.body(size: 12.5, weight: FontWeight.w800, color: AppColors.goldBright)),
          ),
        ),
      ],
      if (r != null && !_reminderDone && daily.shouldOfferReminder) ...[
        const SizedBox(height: 12),
        _ReminderCard(
          hour: _hour,
          onHour: (h) => setState(() => _hour = h),
          onYes: () => _answerReminder(true),
          onNo: () => _answerReminder(false),
        ),
      ],
      // Retour dans la partie : l'énigme du jour ne doit pas faire venir le joueur pour 30 secondes seulement.
      if (widget.canContinue) ...[
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const ValueKey('dailyContinue'),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.play_arrow, color: Colors.white, size: 26),
            label: Text(tr(context, "CONTINUER L'AVENTURE", 'CONTINUE THE ADVENTURE'),
                style: AppTextStyles.display(size: 21, color: Colors.white)),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.crimson,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.goldBright)),
            ),
          ),
        ),
      ],
    ];
  }

  String _weeklyLeft(BuildContext context, int streak, int every) {
    final left = every - streak % every;
    if (streak > 0 && streak % every == 0) return tr(context, 'bonus de la semaine gagné !', 'weekly bonus earned!');
    return tr(context, 'encore ${_days(context, left)} pour le bonus de la semaine',
        left == 1 ? '1 more day until the weekly bonus' : '$left more days until the weekly bonus');
  }
}

/// Le pitch avec les noms de l'énigme, dans leur couleur de départ (comme dans le jeu).
List<InlineSpan> dailyPitchSpans(Puzzle p, String loc, AppColors colors, {bool colorblind = false}) {
  InlineSpan name(PersonRef person, NameColor c) {
    // Même filet que dans le jeu (GameState._shownColors) : un nom vide dans la langue du joueur (contenu pas encore
    // traduit) laisserait un trou dans le pitch ; il est alors montré en bleu, le nom de l'acteur, toujours renseigné.
    if (person.displayFor(c, loc).trim().isEmpty) c = NameColor.blue;
    final text = person.displayFor(c, loc);
    return TextSpan(
        text: colorblind ? '${AppColors.symbolForNameColor(c)} $text' : text,
        style: TextStyle(color: colors.forNameColor(c), fontWeight: FontWeight.w800));
  }

  return _fill(p.pitchTemplateFor(loc), {
    '{p1}': name(p.p1, p.p1InitialColor),
    if (p.hasP2) '{p2}': name(p.p2, p.p2InitialColor),
  });
}

/// La révélation, une phrase par nom : « Michael Corleone, c'est Al Pacino, qui joue ici Vincent Hanna. »
List<InlineSpan> dailyRevealSpans(BuildContext context, Puzzle p, String loc, AppColors colors, {bool colorblind = false}) {
  TextSpan colored(String text, NameColor c) => TextSpan(
      text: colorblind ? '${AppColors.symbolForNameColor(c)} $text' : text,
      style: TextStyle(color: colors.forNameColor(c), fontWeight: FontWeight.w800));
  List<InlineSpan> one(PersonRef person, NameColor c) {
    final shown = person.displayFor(c, loc), actor = person.actorFor(loc), real = person.realFor(loc);
    final realSpan = colored(real, NameColor.green), actorSpan = colored(actor, NameColor.blue);
    if (actor.trim().isEmpty || c == NameColor.green || c == NameColor.violet || shown.trim().isEmpty) {
      if (actor.trim().isEmpty) return [realSpan, const TextSpan(text: '.')];
      // « rôle tenu par » : s'accorde avec un personnage masculin comme féminin (« Marion Crane, rôle tenu par… »).
      return [realSpan, TextSpan(text: tr(context, ', rôle tenu par ', ', played by ')), actorSpan, const TextSpan(text: '.')];
    }
    return switch (c) {
      NameColor.blue => [actorSpan, TextSpan(text: tr(context, ' joue ici ', ' plays ')), realSpan, TextSpan(text: tr(context, '.', ' here.'))],
      NameColor.orange => [
          colored(shown, c),
          TextSpan(text: tr(context, ' a aussi joué ce rôle ; ici, c\'est ', ' also played this role; here, ')),
          actorSpan,
          TextSpan(text: tr(context, ' qui joue ', ' plays ')),
          realSpan,
          const TextSpan(text: '.'),
        ],
      _ => [
          colored(shown, c),
          TextSpan(text: tr(context, ', c\'est ', ' is ')),
          actorSpan,
          TextSpan(text: tr(context, ', qui joue ici ', ', who plays ')),
          realSpan,
          TextSpan(text: tr(context, '.', ' here.')),
        ],
    };
  }

  return [
    ...one(p.p1, p.p1InitialColor),
    if (p.hasP2) ...[const TextSpan(text: ' '), ...one(p.p2, p.p2InitialColor)],
  ];
}

List<InlineSpan> _fill(String template, Map<String, InlineSpan> tokens) {
  final out = <InlineSpan>[];
  var rest = template;
  while (rest.isNotEmpty) {
    var at = -1;
    String? key;
    for (final k in tokens.keys) {
      final i = rest.indexOf(k);
      if (i != -1 && (at == -1 || i < at)) {
        at = i;
        key = k;
      }
    }
    if (key == null) {
      out.add(TextSpan(text: rest));
      break;
    }
    if (at > 0) out.add(TextSpan(text: rest.substring(0, at)));
    out.add(tokens[key]!);
    rest = rest.substring(at + key.length);
  }
  return out;
}

/// La semaine du joueur : les 6 jours d'avant et aujourd'hui (✓ trouvé, ? à rattraper, ★ aujourd'hui).
class _WeekRow extends StatelessWidget {
  final int today;
  final int playing;
  final DailyRiddleState daily;
  const _WeekRow({required this.today, required this.playing, required this.daily});

  @override
  Widget build(BuildContext context) {
    final catchUp = daily.catchUpDay;
    return Row(
      key: const ValueKey('dailyWeek'),
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var d = today - 6; d <= today; d++)
          if (d >= 0)
            Column(
              children: [
                _DayDot(
                  solved: daily.streak.isSolved(d),
                  catchUp: d == catchUp,
                  today: d == today,
                  playing: d == playing,
                ),
                const SizedBox(height: 3),
                Text(d == today ? tr(context, 'auj.', 'today') : _weekdayShort(context, DailyCalendar.dateOf(d)),
                    style: AppTextStyles.body(size: 10.5, weight: FontWeight.w600, color: _kMuted)),
              ],
            ),
      ],
    );
  }
}

class _DayDot extends StatelessWidget {
  final bool solved, catchUp, today, playing;
  const _DayDot({required this.solved, required this.catchUp, required this.today, required this.playing});

  @override
  Widget build(BuildContext context) {
    final (fill, border, text, color) = solved
        ? (AppColors.gold, AppColors.goldBright, '✓', const Color(0xFF241A10))
        : catchUp
            ? (Colors.transparent, AppColors.goldBright, '?', AppColors.goldBright)
            : today
                ? (const Color(0x33C9A24B), AppColors.goldBright, '★', AppColors.goldBright)
                : (Colors.transparent, const Color(0x44C9A24B), '', _kMuted);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: playing ? 2.5 : 1.2),
      ),
      // « ★ » en demi-gras (600) : la police n'a pas ce signe en graisse normale.
      child: Text(text, style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: color)),
    );
  }
}

class _CatchUpCard extends StatelessWidget {
  final VoidCallback onTap;
  const _CatchUpCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('dailyCatchUp'),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
                tr(context, "L'énigme d'hier t'attend encore. Trouve-la aujourd'hui et ta série continue.",
                    "Yesterday's riddle is still open. Solve it today to keep your streak going."),
                style: AppTextStyles.body(size: 12.5, color: _kCream).copyWith(height: 1.35)),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: const ValueKey('dailyCatchUpButton'),
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.goldBright),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            child: Text(tr(context, 'RATTRAPER HIER', 'CATCH UP'),
                style: AppTextStyles.body(size: 11.5, weight: FontWeight.w800, color: AppColors.goldBright)),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          color: const Color(0xE6120D09),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
        ),
        child: child,
      );
}

class _SmallCard extends StatelessWidget {
  final String title;
  final String text;
  const _SmallCard({super.key, required this.title, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xCC120D09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: AppColors.goldBright)),
            const SizedBox(height: 3),
            Text(text,
                textAlign: TextAlign.center, style: AppTextStyles.body(size: 11.5, color: const Color(0xFFCFC3AE))),
          ],
        ),
      );
}

class _ReminderCard extends StatelessWidget {
  final int hour;
  final ValueChanged<int> onHour;
  final VoidCallback onYes;
  final VoidCallback onNo;
  const _ReminderCard({required this.hour, required this.onHour, required this.onYes, required this.onNo});

  @override
  Widget build(BuildContext context) {
    String h(int x) => tr(context, '$x h', x == 12 ? '12 PM' : (x < 12 ? '$x AM' : '${x - 12} PM'));
    return Container(
      key: const ValueKey('dailyReminder'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xF0120D09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.goldBright, width: 1.5),
      ),
      child: Column(
        children: [
          Text(tr(context, 'UN RAPPEL CHAQUE JOUR ?', 'A DAILY REMINDER?'),
              textAlign: TextAlign.center, style: AppTextStyles.display(size: 22, color: AppColors.goldBright)),
          const SizedBox(height: 6),
          Text(
              tr(context, "Une notification quand la nouvelle énigme t'attend. Une par jour, pas plus.",
                  'A notification when the new riddle is waiting. One a day, no more.'),
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 12.5, color: _kCream).copyWith(height: 1.35)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final x in kDailyReminderHours)
                ChoiceChip(
                  key: ValueKey('dailyHour$x'),
                  label: Text(h(x)),
                  selected: x == hour,
                  onSelected: (_) => onHour(x),
                  showCheckmark: false,
                  labelStyle: AppTextStyles.body(
                      size: 12.5, weight: FontWeight.w800, color: x == hour ? const Color(0xFF241A10) : AppColors.goldBright),
                  selectedColor: AppColors.goldBright,
                  backgroundColor: const Color(0xCC120D09),
                  side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('dailyReminderYes'),
              onPressed: onYes,
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: Text(tr(context, 'OUI, VERS ${h(hour).toUpperCase()}', 'YES, AROUND ${h(hour).toUpperCase()}'),
                  style: AppTextStyles.display(size: 19, color: const Color(0xFF241A10))),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: const ValueKey('dailyReminderNo'),
              onPressed: onNo,
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.goldBright),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: Text(tr(context, 'Non merci', 'No thanks'),
                  style: AppTextStyles.body(size: 13.5, weight: FontWeight.w800, color: AppColors.goldBright)),
            ),
          ),
          const SizedBox(height: 6),
          // « Paramètres » : le nom de l'écran dans le jeu (app_fr.arb).
          Text(tr(context, 'Tu pourras le changer ou le couper dans les Paramètres.', 'You can change it or turn it off in Settings.'),
              textAlign: TextAlign.center, style: AppTextStyles.body(size: 11, color: _kMuted)),
        ],
      ),
    );
  }
}

/// Fond : le continent flouté et assombri, comme le Carnet.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF0C0906)),
        ClipRect(
          child: RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7, tileMode: TileMode.clamp),
              child: Image(
                image: const ResizeImage(AssetImage(MapAssets.continentImage), width: 480, policy: ResizeImagePolicy.fit),
                fit: BoxFit.cover,
                filterQuality: FilterQuality.low,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xE60C0906), Color(0xB30C0906), Color(0xCC0C0906)],
              stops: [0, 0.25, 1],
            ),
          ),
        ),
      ],
    );
  }
}

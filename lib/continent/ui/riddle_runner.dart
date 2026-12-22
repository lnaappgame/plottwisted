import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/puzzles_data.dart';
import '../../l10n/app_localizations.dart';
import '../../models/joker.dart';
import '../../models/puzzle.dart';
import '../../screens/game_screen.dart';
import '../../screens/single_riddle.dart';
import '../../services/game_state.dart';
import '../../widgets/joker_style.dart';
import '../data/continent_data.dart';
import '../data/continent_map.dart';
import '../logic/continent_rules.dart';
import '../logic/map_progress.dart';
import '../logic/red_name_bonus.dart';
import '../naming.dart';
import '../data/fun_quiz.dart';
import 'common.dart';
import 'fun_view.dart';
import 'picto_view.dart';
import 'red_name_bonus_card.dart';

/// Enchaîne les énigmes d'une zone (écrites : la page d'énigme de la v1 en
/// mode « énigme seule » ; pictos : PictoRiddleView), enregistre les
/// résultats sur la carte et revient à la carte quand la zone est finie ou
/// que le joueur le demande.
class RiddleRunner extends StatefulWidget {
  /// Zone jouée ; null pour le tutoriel de la v1 (rejoué depuis l'aide, sans étoiles).
  final MapZone? zone;
  final List<ZoneRiddle> riddles;
  final int startIndex;
  final ImageProvider? background;

  /// Relecture seule (Carnet, 2.2.0) : on rouvre un film déjà trouvé, on ne
  /// passe pas à l'énigme suivante, et le bouton ramène au Carnet.
  final bool rereadOnly;

  const RiddleRunner({
    super.key,
    required this.zone,
    required this.riddles,
    required this.startIndex,
    this.background,
    this.rereadOnly = false,
  });

  /// Ouvre l'énigme [index] de [zone]. Avec [rereadOnly] (Carnet), seulement
  /// si elle est déjà trouvée : une énigme à faire ne s'ouvre jamais par là.
  static Future<void> open(BuildContext context,
      {required MapZone zone, required int index, ImageProvider? background, bool rereadOnly = false}) {
    final game = context.read<ContinentGame>();
    final riddles = game.data.riddlesOf(zone.id);
    if (index < 0 || index >= riddles.length) return Future.value();
    if (rereadOnly && game.progress.statusOf(riddles[index].key) != RiddleStatus.found) return Future.value();
    _prepare(context, riddles[index], riddles.length, game.progress);
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RiddleRunner(
          zone: zone, riddles: riddles, startIndex: index, background: background, rereadOnly: rereadOnly),
    ));
  }

  /// Rejoue le tutoriel de la v1 (4 énigmes du monde 0), sans étoiles.
  static Future<void> openTutorial(BuildContext context) {
    final world = GameWorld(
        number: 0, categoryLabel: 'Tutoriel', categoryLabelUs: 'Tutorial', puzzles: kTutorialPuzzles);
    final riddles = [for (var i = 0; i < kTutorialPuzzles.length; i++) WrittenRiddle(i, world, i + 1)];
    _prepare(context, riddles.first, riddles.length, null);
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RiddleRunner(zone: null, riddles: riddles, startIndex: 0),
    ));
  }

  /// Charge une énigme écrite dans GameState (avant de construire sa page).
  static void _prepare(BuildContext context, ZoneRiddle r, int count, MapProgress? progress) {
    if (r is! WrittenRiddle) return;
    final found = progress?.statusOf(r.key) == RiddleStatus.found;
    context.read<GameState>().startSingle(
          r.world,
          r.level,
          title: 'Énigme ${r.index + 1}/$count',
          titleUs: 'Riddle ${r.index + 1}/$count',
          alreadySolved: found,
        );
  }

  @override
  State<RiddleRunner> createState() => _RiddleRunnerState();
}

class _RiddleRunnerState extends State<RiddleRunner> {
  late int _index = widget.startIndex;
  int _generation = 0;

  /// Mini-zone fun : la question de la case en cours, fixée à l'ouverture (une
  /// question ratée fait passer la case à la suivante, mais la révélation
  /// montre celle qui vient d'être jouée).
  FunQuestion? _funQuestion;

  /// L'énigme écrite courante vient d'être trouvée pour la première fois (étoile gagnée).
  bool _freshFind = false;

  /// Étoile et avancée de la zone pour la révélation (null : rien à montrer).
  ZoneGain? _zoneGain() {
    final zone = widget.zone;
    if (!_freshFind || zone == null || widget.rereadOnly) return null;
    final total = widget.riddles.length;
    final found = widget.riddles.where((x) => _progress.statusOf(x.key) == RiddleStatus.found).length;
    return ZoneGain(zoneName: _game.data.zoneName(zone, isEn(context) ? 'en' : 'fr'), found: found, total: total);
  }

  ZoneRiddle get _current => widget.riddles[_index];
  ContinentGame get _game => context.read<ContinentGame>();
  MapProgress get _progress => context.read<MapProgress>();

  /// Prochaine énigme à jouer après la courante (null : la zone est finie).
  ZoneRiddle? _next({bool skipCurrent = true}) {
    if (widget.rereadOnly) return null;
    final zone = widget.zone;
    if (zone == null) {
      return _index + 1 < widget.riddles.length ? widget.riddles[_index + 1] : null;
    }
    final next = _game.nextUnsolved(zone.id, fromIndex: _index);
    if (next == null || (skipCurrent && next.index == _index)) return null;
    return next;
  }

  String _nextLabel() => widget.rereadOnly
      ? tr(context, 'RETOUR AU CARNET', 'BACK TO THE JOURNAL')
      : _next() == null
          ? tr(context, 'RETOUR À LA CARTE', 'BACK TO THE MAP')
          : _current is FunZoneRiddle
              ? tr(context, 'QUESTION SUIVANTE', 'NEXT QUESTION')
              : tr(context, 'ÉNIGME SUIVANTE', 'NEXT RIDDLE');

  void _goTo(ZoneRiddle r) {
    RiddleRunner._prepare(context, r, widget.riddles.length, widget.zone == null ? null : _progress);
    setState(() {
      _index = r.index;
      _generation++;
      _freshFind = false;
      _funQuestion = null;
    });
  }

  void _goNext() {
    final next = _next();
    if (next == null) {
      _close();
    } else {
      _goTo(next);
    }
  }

  void _close() {
    if (_current is WrittenRiddle) context.read<GameState>().leaveSingle();
    Navigator.of(context).pop();
  }

  void _skip() {
    // Relecture depuis le Carnet : rien à passer, on referme.
    if (widget.rereadOnly) return _close();
    final zone = widget.zone;
    if (zone != null && _progress.statusOf(_current.key) == RiddleStatus.todo) {
      _game.record(zone, _current, RiddleStatus.skipped);
    }
    if (zone != null) context.read<GameState>().analytics.logMapRiddleSkip(zone: zone.id, kind: _kindOf(zone));
    final next = _next();
    if (next == null) {
      showMapToast(context, tr(context, 'Dernière énigme de la zone', 'Last riddle of the zone'),
          tr(context, 'Reviens-y quand tu veux depuis la carte.', 'Come back to it any time from the map.'));
      _close();
    } else {
      _goTo(next);
    }
  }

  static String _kindOf(MapZone zone) => zone.isPictos ? 'pictos' : (zone.isFun ? 'fun' : 'written');

  /// Mesure de la carte (2.0.0) : Storyboards, mini-zones fun, zones et
  /// régions. Les énigmes écrites gardent level_completed (GameState).
  void _measure(MapZone zone, ZoneRiddle riddle, int status, int? attempts, RecordEffect effect) {
    final analytics = context.read<GameState>().analytics;
    final stars = _game.rules.stars;
    if (status == RiddleStatus.found || status == RiddleStatus.failed) {
      final result = status == RiddleStatus.found ? 'found' : 'failed';
      if (riddle is PictoZoneRiddle) {
        analytics.logMapStoryboard(zone: zone.id, film: riddle.picto.film, result: result, attempts: attempts ?? 1);
      } else if (riddle is FunZoneRiddle) {
        analytics.logMapFunAnswer(zone: zone.id, kind: zone.funKind ?? '', result: result, attempts: attempts ?? 1);
      }
    }
    if (effect.zoneConquered) {
      analytics.logMapZoneConquered(zone: zone.id, region: zone.regionId, kind: _kindOf(zone), stars: stars);
    }
    for (final id in effect.newRegions) {
      analytics.logMapRegionUnlock(region: id, stars: stars);
    }
    for (final id in effect.completedRegions) {
      analytics.logMapRegionComplete(region: id, stars: stars);
    }
    // Fin de toutes les énigmes principales, puis de toute la carte (garde-fou :
    // test/continent_completion_test.dart, à garder vert à chaque version).
    final rules = _game.rules;
    if (effect.mainRiddlesCompleted) {
      analytics.logMainRiddlesCompleted(riddles: rules.mainRiddleCount, zones: rules.mainZoneCount, stars: stars);
    }
    if (effect.mapCompleted) analytics.logMapCompleted(zones: rules.conquered.length, stars: stars);
  }

  /// Résultat d'une énigme : étoile, zones ouvertes, récompense de conquête.
  void _record(int status, {int? attempts}) {
    final zone = widget.zone;
    if (zone == null) return; // tutoriel : rien sur la carte
    final effect = _game.record(zone, _current, status, attempts: attempts);
    _measure(zone, _current, status, attempts, effect);
    final data = _game.data;
    final en = isEn(context);
    final loc = en ? 'en' : 'fr';
    if (effect.zoneConquered) _game.justConquered = zone.id;
    if (effect.zoneConquered && _progress.claimZoneReward(zone.id)) {
      // Récompense de conquête : un joker mineur, et un majeur une zone sur
      // deux (même rythme que la v1 : 2 mineurs + 1 majeur pour 10 énigmes).
      final gameState = context.read<GameState>();
      final t = AppLocalizations.of(context);
      final labels = <String>[gameState.grantMinorJoker()];
      if (_progress.rewardedZones.length.isEven) labels.add(gameState.grantMajorJoker());
      gameState.grantJokers(); // sauvegarde + mise à jour de l'affichage
      final names = [
        for (final l in labels)
          if (JokerKind.fromLabel(l) case final k?) '${k.icon} ${jokerName(k, t)}'
      ];
      _game.pendingEvents.add(MapEventMessage(
        icon: '👑',
        title: tr(context, 'ZONE CONQUISE !', 'ZONE CONQUERED!'),
        body: tr(context, '« ${data.zoneName(zone, loc)} » : 5 ★ sur 5.\nRécompense : ${names.join(', ')}',
            '“${data.zoneName(zone, loc)}”: 5 ★ out of 5.\nReward: ${names.join(', ')}'),
      ));
    }
    for (final regionId in effect.completedRegions) {
      // Région terminée à 100 % : un joker majeur, et la fête sur le continent
      // (bannière, région peinte en or) au retour sur la carte.
      if (!_progress.claimRegionReward(regionId)) continue;
      final gameState = context.read<GameState>();
      final kind = JokerKind.fromLabel(gameState.grantMajorJoker());
      gameState.grantJokers(); // sauvegarde + mise à jour de l'affichage
      final t = AppLocalizations.of(context);
      _game.regionCelebrations.add((regionId: regionId, reward: kind == null ? '' : '${kind.icon} ${jokerName(kind, t)}'));
    }
    final first = data.map.premiereZone;
    if (first != null && effect.newZones.contains(first.id)) {
      // Ordre de départ : après la première zone écrite, le Storyboard.
      _game.pendingEvents.add(MapEventMessage(
        icon: '🎞️',
        title: tr(context, 'NOUVEAU : ${kStoryboardName.toUpperCase()}', 'NEW: ${kStoryboardName.toUpperCase()}'),
        body: tr(
            context,
            '« ${data.zoneName(first, loc)} » s\'ouvre : 4 images racontent un film, trouve son titre parmi 4 réponses. Gare aux pièges !',
            '“${data.zoneName(first, loc)}” is open: 4 pictures tell a movie, pick its title among 4 answers. Beware of traps!'),
      ));
    }
    for (final id in effect.newRegions) {
      final r = data.map.regionById[id]!;
      _game.pendingEvents.add(MapEventMessage(
        icon: '🗺️',
        title: tr(context, 'RÉGION DÉBLOQUÉE !', 'REGION UNLOCKED!'),
        body: tr(context,
            '« ${r.nameFor(loc)} » s\'ouvre : tu as ${_game.rules.stars} ★. Entre-y depuis le continent.',
            '“${r.nameFor(loc)}” is open: you have ${_game.rules.stars} ★. Enter it from the continent.'),
      ));
    }
    final newZones = effect.newZones.where((id) => !effect.newRegions.contains(data.map.zoneById[id]?.regionId));
    if (newZones.isNotEmpty && !effect.zoneConquered) {
      // Les nouvelles zones d'une conquête sont déjà annoncées par le ruban sur la carte.
      showMapToast(context, tr(context, 'Nouvelle terre !', 'New land!'),
          newZones.map((id) => data.zoneName(data.map.zoneById[id]!, loc)).join(', '));
    }
  }

  Widget? _bonusFor(WrittenRiddle r, VoidCallback done) {
    if (widget.zone == null) return null;
    final key = r.key;
    if (_progress.bonusOf(key) != null) return null;
    final loc = isEn(context) ? 'en' : 'fr';
    // Mauvaises réponses tirées des seules énigmes de la carte (jamais la réserve).
    final bonus = RedNameBonus.forPuzzle(r.puzzle, key, loc, pool: _game.data.filmPool(loc));
    if (bonus == null) return null;
    return RedNameBonusCard(bonus: bonus, onAnswered: (won) => _progress.setBonus(key, won), onDone: done);
  }

  @override
  Widget build(BuildContext context) {
    final r = _current;
    final zone = widget.zone;
    final Widget page = switch (r) {
      WrittenRiddle() => GameScreen(
          key: ValueKey('single-$_generation'),
          onBackToMenu: _close,
          single: SingleRiddleSetup(
            background: widget.background,
            onSolved: (result) {
              // Étoile à montrer sur la révélation : seulement pour une énigme de la carte tout juste trouvée.
              _freshFind = zone != null && !widget.rereadOnly && _progress.statusOf(r.key) != RiddleStatus.found;
              _record(RiddleStatus.found, attempts: result.attempts);
            },
            interlude: (done) => _bonusFor(r, done),
            gain: _zoneGain,
            nextLabel: _nextLabel,
            onNext: _goNext,
            onSkip: _skip,
          ),
        ),
      PictoZoneRiddle() => PictoRiddleView(
          key: ValueKey('picto-$_generation'),
          riddle: r,
          count: widget.riddles.length,
          zoneName: zone == null ? '' : _game.data.zoneName(zone, isEn(context) ? 'en' : 'fr'),
          background: widget.background,
          alreadyFound: _progress.statusOf(r.key) == RiddleStatus.found,
          initialState: _progress.qcmOf(r.key),
          onStateChanged: (s) => _progress.setQcm(r.key, s),
          onResult: (status, attempts) => _record(status, attempts: attempts),
          nextLabel: _nextLabel,
          onNext: _goNext,
          onBack: _close,
        ),
      FunZoneRiddle() => FunRiddleView(
          key: ValueKey('fun-$_generation'),
          riddle: r,
          question: _funQuestion ??= r.questionAt(_progress.funTurnOf(r.key)),
          kind: zone?.funKind,
          count: widget.riddles.length,
          zoneName: zone == null ? '' : _game.data.zoneName(zone, isEn(context) ? 'en' : 'fr'),
          background: widget.background,
          alreadyFound: _progress.statusOf(r.key) == RiddleStatus.found,
          initialState: _progress.qcmOf(r.key),
          onStateChanged: (s) => _progress.setQcm(r.key, s),
          onResult: (status, attempts) {
            _record(status, attempts: attempts);
            // Ratée : la prochaine visite de cette case montrera une autre question.
            if (status == RiddleStatus.failed) _progress.advanceFunTurn(r.key);
          },
          nextLabel: _nextLabel,
          onNext: _goNext,
          onBack: _close,
        ),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: page,
    );
  }
}

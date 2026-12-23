import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../clint/clint_island_screen.dart';
import '../../clint/clint_progress.dart';
import '../../data/defis_data.dart';
import '../../screens/advent_calendar_screen.dart';
import '../../screens/defi_screen.dart';
import '../../screens/enigme_screen.dart';
import '../../screens/multiplayer_screen.dart';
import '../../screens/soiree_setup_screen.dart';
import '../../services/app_settings.dart';
import '../../services/defi_service.dart';
import '../../services/defi_state.dart';
import '../../services/enigme_service.dart';
import '../../services/enigme_state.dart';
import '../../services/game_state.dart';
import '../../services/internal_build.dart';
import '../../services/remote_flags.dart';
import '../../soiree/party_config.dart' show kSoireeModeEnabled;
import '../../theme/app_theme.dart';
import '../../widgets/clapper_transition.dart';
import '../../widgets/blurred_backdrop.dart';
import '../../widgets/daily_wheel_dialog.dart';
import '../data/continent_map.dart';
import 'common.dart';
import 'indicators.dart';
import 'map_tap.dart';
import 'map_view.dart' show MapZoom;

/// Ce qu'une île montre : pastille, sous-titre (compte à rebours...), halo.
class IslandStatus {
  final bool actionable; // quelque chose attend le joueur : pastille « ! » + halo
  final bool locked; // « bientôt » (cadenas)
  final String subtitle;
  const IslandStatus({required this.actionable, required this.locked, required this.subtitle});
}

String _countdown(BuildContext context, Duration d) {
  if (d.inDays >= 1) {
    final days = d.inDays + (d.inHours % 24 >= 12 ? 1 : 0);
    return tr(context, '$days j', '${days}d');
  }
  if (d.inHours >= 1) return tr(context, '${d.inHours} h', '${d.inHours}h');
  return tr(context, '${d.inMinutes.clamp(1, 59)} min', '${d.inMinutes.clamp(1, 59)} min');
}

/// État de chaque île, d'après les modes de la v1 (sans effet de bord : on
/// lit l'état sauvegardé, sans « rafraîchir » les modes).
IslandStatus islandStatus(BuildContext context, MapIsland island) {
  final now = DateTime.now();
  switch (island.id) {
    case 'defi':
      final defi = context.watch<DefiState>();
      final settings = context.watch<AppSettings>();
      final today = kDefis[defiIndexFor(now, settings.firstLaunchDay)];
      final done = defi.playedDefiIds.contains(today.id) && defi.currentIndex == defiIndexFor(now, settings.firstLaunchDay);
      final next = defiDayStart(now).add(const Duration(days: 1)).difference(now.toUtc());
      return IslandStatus(
        actionable: !done,
        locked: false,
        subtitle: done
            ? tr(context, 'Nouveau défi dans ${_countdown(context, next)}', 'New challenge in ${_countdown(context, next)}')
            : tr(context, 'Défi du jour !', 'Daily challenge!'),
      );
    case 'enigme':
      final enigme = context.watch<EnigmeState>();
      final solved = enigme.solved && enigme.currentIndex == enigmeIndexFor(now);
      final next = enigmeWeekStart(now).add(const Duration(days: 7)).difference(now.toUtc());
      return IslandStatus(
        actionable: !solved,
        locked: false,
        subtitle: solved
            ? tr(context, 'Nouvelle énigme dans ${_countdown(context, next)}',
                'New riddle in ${_countdown(context, next)}')
            : tr(context, 'Énigme de la semaine', 'Riddle of the week'),
      );
    case 'roue':
      final game = context.watch<GameState>();
      final free = game.wheelFreeSpinAvailable;
      final tomorrow = DateTime(now.year, now.month, now.day + 1).difference(now);
      return IslandStatus(
        actionable: free,
        locked: false,
        subtitle: free
            ? tr(context, 'Tour gratuit !', 'Free spin!')
            : tr(context, 'Encore dans ${_countdown(context, tomorrow)}', 'Again in ${_countdown(context, tomorrow)}'),
      );
    case 'arene':
      return IslandStatus(
        actionable: false,
        locked: kInternalBuild,
        subtitle: kInternalBuild ? tr(context, 'Bientôt', 'Soon') : tr(context, 'Multijoueur', 'Multiplayer'),
      );
    case 'evenements':
      // Calendrier de l'Avent (1.0.16), du 1er décembre au 3 janvier : les
      // cases à ouvrir allument la pastille.
      final advent = context.watch<GameState>().advent;
      if (!advent.isActive) {
        return IslandStatus(actionable: false, locked: true, subtitle: tr(context, 'Bientôt', 'Soon'));
      }
      final toPlay = advent.toPlayCount;
      return IslandStatus(
        actionable: toPlay > 0,
        locked: false,
        subtitle: toPlay > 0
            ? tr(context, 'Avent : $toPlay case${toPlay > 1 ? 's' : ''} à ouvrir',
                'Advent: $toPlay door${toPlay > 1 ? 's' : ''} to open')
            : tr(context, 'Calendrier de l\'Avent', 'Advent calendar'),
      );
    case 'soiree':
      // Mode Soirée (2.1.0) : un jeu de plateau à plusieurs. Pas de pastille
      // (rien n'« attend » le joueur) ; la soirée de Noël s'annonce dès
      // qu'elle s'ouvre.
      return IslandStatus(
        actionable: false,
        locked: false,
        subtitle: christmasPartyIsNew(now)
            ? tr(context, 'Nouveau : soirée de Noël', 'New: Christmas evening')
            : tr(context, 'Jeu à plusieurs', 'Play together'),
      );
    case 'clint':
      // Hommage (2.2.0) : la pastille reste tant que les 40 questions ne sont pas faites.
      final clint = ClintProgress.shared..ensureLoaded();
      return IslandStatus(
        actionable: !clint.finished,
        locked: false,
        subtitle: clint.finished
            ? tr(context, 'Score : ${clint.score}/${clint.total}', 'Score: ${clint.score}/${clint.total}')
            : tr(context, 'Hommage · ${clint.answered}/${clint.total}', 'Tribute · ${clint.answered}/${clint.total}'),
      );
    default:
      return IslandStatus(actionable: false, locked: true, subtitle: tr(context, 'Bientôt', 'Soon'));
  }
}

/// La soirée de Noël du mode Soirée s'ouvre le 18 décembre ; l'île l'annonce
/// jusqu'au 6 janvier.
bool christmasPartyIsNew(DateTime now) {
  final start = DateTime(2026, 12, 18);
  final end = DateTime(2027, 1, 7);
  return !now.isBefore(start) && now.isBefore(end);
}

/// Îles montrées sur la carte. L'île de la Soirée n'existe qu'en français :
/// le contenu du mode Soirée (pitchs, questions, thèmes, finales) n'a pas
/// encore de version anglaise.
bool islandVisible(BuildContext context, MapIsland island) {
  if (island.id == 'soiree') return kSoireeModeEnabled && !isEn(context);
  // Hommage à Clint Eastwood : coupé à distance (Remote Config island_clint_enabled).
  if (island.id == 'clint') return RemoteFlags.clintIslandEnabled;
  return true;
}

/// Toucher une île : le mode de la v1 correspondant (ou « bientôt »).
void openIsland(BuildContext context, MapIsland island) {
  void push(Widget screen) => ClapperTransition.play(context, () {
        if (context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
      });
  switch (island.id) {
    case 'defi':
      // Fond : gros plan flouté de la Grande Forêt, face au Phare.
      push(BackdropScope(image: regionBackdrop(6), child: const DefiScreen()));
    case 'enigme':
      // Même fond que les énigmes écrites : gros plan flouté d'une région
      // (les Falaises du Levant, face à l'île de l'Énigme).
      push(EnigmeScreen(background: regionBackdrop(4)));
    case 'roue':
      showDialog(context: context, barrierDismissible: false, builder: (_) => const DailyWheelDialog());
    case 'arene':
      if (kInternalBuild) {
        _soon(context, island,
            tr(context, 'Le multijoueur arrive bientôt dans la version de test.',
                'Multiplayer is coming soon to the test version.'));
      } else {
        push(BackdropScope(image: regionBackdrop(1), child: const MultiplayerScreen()));
      }
    case 'evenements':
      if (context.read<GameState>().advent.isActive) {
        push(const AdventCalendarScreen());
      } else {
        _soon(context, island,
            tr(context, 'Les grands événements (Noël, Oscars, Halloween…) accosteront ici.',
                'Big events (Christmas, Oscars, Halloween…) will land here.'));
      }
    case 'soiree':
      push(const SoireeSetupScreen());
    case 'clint':
      try {
        context.read<GameState>().analytics.logClintIsland(step: 'open', score: ClintProgress.shared.score);
      } catch (_) {
        // Sans mesure : rien.
      }
      push(const ClintIslandScreen());
    case 'frise':
      _soon(context, island,
          tr(context, 'Remonte le temps de décennie en décennie : bientôt.',
              'Travel through the decades: coming soon.'));
    default:
      _soon(context, island, tr(context, 'Bientôt.', 'Coming soon.'));
  }
}

void _soon(BuildContext context, MapIsland island, String text) {
  showMapToast(context, '🔒 ${island.nameFor(isEn(context) ? 'en' : 'fr')}', text);
}

/// Médaillon d'une île sur la carte, avec ses indicateurs.
class IslandMarker extends StatelessWidget {
  final MapIsland island;
  final VoidCallback onTap;
  const IslandMarker({super.key, required this.island, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // La progression de l'hommage change le sous-titre de l'île Clint.
    return ListenableBuilder(
      listenable: island.id == 'clint' ? ClintProgress.shared : _noChange,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final status = islandStatus(context, island);
    final far = MapZoom.of(context) == 0;
    final symbolIsText = island.symbol.runes.every((r) => r < 0x2000 || r == 0x2605);
    final medal = Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-0.4, -0.4), colors: [island.color1, island.color2]),
        border: Border.all(color: AppColors.goldBright, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: symbolIsText
          ? Text(island.symbol,
              style: AppTextStyles.display(size: island.symbol.length > 2 ? 14 : 19, color: AppColors.goldBright))
          : Text(island.symbol, style: const TextStyle(fontSize: 22)),
    );
    // Toucher tolérant (voir MapTap), sur tout le repère : médaillon, marge et
    // nom (au moins 60 × 56 dp).
    return MapTap(
      key: ValueKey('island:${island.id}'),
      onTap: onTap,
      child: Padding(
        // La pastille « ! » déborde du médaillon : la marge la contient
        // (l'anti-chevauchement compte toute la taille du repère).
        padding: const EdgeInsets.fromLTRB(6, 6, 8, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Pulse(
                  active: status.actionable,
                  glow: true,
                  child: Opacity(opacity: status.locked ? 0.75 : 1, child: medal),
                ),
                if (status.actionable) const Positioned(top: -4, right: -6, child: RedBadge(text: '!')),
                if (status.locked)
                  const Positioned(
                      bottom: -2,
                      right: -4,
                      child: Icon(Icons.lock, size: 16, color: AppColors.goldBright, shadows: [
                        Shadow(color: Colors.black, blurRadius: 4),
                      ])),
              ],
            ),
            // De loin (continent entier), le médaillon seul et sa pastille :
            // le nom revient en zoomant (place pour les noms des régions).
            if (!far) const SizedBox(height: 3),
            if (!far)
              Container(
              constraints: const BoxConstraints(maxWidth: 118),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xD9120D09), borderRadius: BorderRadius.circular(8)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(island.nameFor(isEn(context) ? 'en' : 'fr'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: AppTextStyles.body(size: 10.5, weight: FontWeight.w800, color: AppColors.goldBright)
                          .copyWith(height: 1.1)),
                  Text(status.subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: AppTextStyles.body(
                              size: 9.5,
                              weight: FontWeight.w600,
                              color: status.actionable ? const Color(0xFFFFB4A8) : const Color(0xFFCFC3AE))
                          .copyWith(height: 1.1)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Écouteur sans changement (îles sans progression propre).
final ValueNotifier<int> _noChange = ValueNotifier<int>(0);

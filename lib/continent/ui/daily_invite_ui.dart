import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/daily_riddle_state.dart';
import '../../services/game_state.dart';
import '../../theme/app_theme.dart';
import '../data/continent_data.dart';
import 'common.dart';
import 'daily_screen.dart';

// L'invitation unique à l'énigme du jour (2.2.0, « premier quart d'heure ») : une fenêtre, une seule fois, au retour
// sur la carte quand la 2e zone vient d'être conquise (la conquête de « Premières images » dans le parcours de
// départ). Textes validés par le fondateur le 22/12/2026.

/// Zones conquises, en tout, à partir desquelles l'invitation peut s'ouvrir : la 2e. Règle simple : « au moins 2 »,
/// plutôt que « exactement 2 », pour qu'un joueur qui conquiert sa 2e zone pendant que l'énigme du jour est déjà
/// trouvée, ou pendant l'offre de bienvenue, la reçoive à la conquête suivante (le drapeau garde l'unicité).
const int kDailyInviteAfterZones = 2;

/// L'invitation peut-elle s'ouvrir maintenant ? Ne change rien. Vrai si l'énigme du jour est chargée, pas encore
/// trouvée aujourd'hui, l'invitation jamais montrée, et au moins [kDailyInviteAfterZones] zones conquises.
bool dailyInviteDue(BuildContext context) {
  final daily = context.read<DailyRiddleState?>();
  if (daily == null || !daily.loaded || daily.inviteShown || daily.solvedToday) return false;
  final zones = context.read<ContinentGame?>()?.rules.conquered.length ?? 0;
  return zones >= kDailyInviteAfterZones;
}

/// Ouvre l'invitation si elle est due (voir [dailyInviteDue]) et si aucune autre fenêtre n'est ouverte par-dessus
/// la carte : sinon rien n'est marqué, elle reviendra à la conquête suivante. « JOUER L'ÉNIGME DU JOUR » ouvre
/// l'écran de l'énigme du jour, comme le bandeau de la carte.
Future<void> maybeShowDailyInvite(BuildContext context) async {
  if (!dailyInviteDue(context)) return;
  if (ModalRoute.of(context)?.isCurrent == false) return;
  final daily = context.read<DailyRiddleState>();
  final analytics = context.read<GameState?>()?.analytics;
  // Marquée avant l'ouverture : jamais deux fois, même si l'appli est fermée pendant la fenêtre.
  await daily.markInviteShown();
  if (!context.mounted) return;
  final choice = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const DailyInviteDialog(),
  );
  final play = choice == 'play';
  analytics?.logDailyInvite(choice: play ? 'play' : 'later');
  if (play && context.mounted) await DailyScreen.open(context);
}

class DailyInviteDialog extends StatelessWidget {
  const DailyInviteDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop('later');
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
        child: Container(
          key: const ValueKey('dailyInvite'),
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
          decoration: BoxDecoration(
            color: const Color(0xFF241C16),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.goldBright.withValues(alpha: 0.75)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('🎬', textAlign: TextAlign.center, style: TextStyle(fontSize: 34)),
                const SizedBox(height: 6),
                Text(tr(context, "L'ÉNIGME DU JOUR", 'THE DAILY RIDDLE'),
                    key: const ValueKey('dailyInviteTitle'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.display(size: 30, color: AppColors.goldBright)),
                const SizedBox(height: 10),
                Text(
                    tr(
                        context,
                        "Chaque jour, une énigme, la même pour tous les joueurs. Trouve celle d'aujourd'hui : "
                        '1 joker tout de suite, et ta série de jours commence.',
                        "One riddle a day, the same for every player. Solve today's: 1 joker right away, "
                        'and your streak begins.'),
                    key: const ValueKey('dailyInviteBody'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 14, color: const Color(0xFFECE3D2)).copyWith(height: 1.45)),
                const SizedBox(height: 16),
                ElevatedButton(
                  key: const ValueKey('dailyInvitePlay'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.crimson,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => Navigator.of(context).pop('play'),
                  child: Text(tr(context, "JOUER L'ÉNIGME DU JOUR", 'PLAY THE DAILY RIDDLE'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.display(size: 16, color: const Color(0xFFECE3D2))),
                ),
                TextButton(
                  key: const ValueKey('dailyInviteLater'),
                  onPressed: () => Navigator.of(context).pop('later'),
                  child: Text(tr(context, 'Plus tard', 'Later'),
                      style: AppTextStyles.body(size: 13, color: const Color(0xFFCFC3AE))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

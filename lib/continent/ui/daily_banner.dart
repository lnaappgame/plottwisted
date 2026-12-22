import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/daily_riddle_state.dart';
import '../../theme/app_theme.dart';
import '../logic/daily_riddle.dart';
import 'common.dart';
import 'daily_screen.dart';
import 'indicators.dart';

/// Hauteur réservée au bandeau sous la barre du haut de la carte (marge comprise).
const double kDailyBannerHeight = 68;

/// Le rendez-vous en haut de la carte (maquette VwGSvgNpxDWbRh89GnV9Z3) : l'énigme du jour, sa série, et la pastille
/// « ! » tant qu'elle reste à trouver (ou que la veille attend son rattrapage). Un toucher ouvre l'énigme.
class DailyBanner extends StatelessWidget {
  /// Ce que fait le bouton CONTINUER de la carte ; proposé sur l'écran « Trouvée » (« Continuer l'aventure »).
  /// Null : rien à continuer, pas de bouton.
  final VoidCallback? onContinue;
  const DailyBanner({super.key, this.onContinue});

  Future<void> _open(BuildContext context) async {
    final go = await DailyScreen.open(context, canContinue: onContinue != null);
    if (go == true) onContinue?.call();
  }

  @override
  Widget build(BuildContext context) {
    final daily = context.watch<DailyRiddleState>();
    final today = daily.today;
    final solved = daily.solvedToday;
    final catchUp = daily.catchUpDay;
    final streak = daily.currentStreak;
    final alert = !solved || catchUp != null;
    final subtitle = !solved
        ? tr(context, "N° ${DailyCalendar.numberFor(today)} · à jouer aujourd'hui",
            'No. ${DailyCalendar.numberFor(today)} · ready to play')
        : catchUp != null
            ? tr(context, "✓ Trouvée · l'énigme d'hier t'attend", "✓ Solved · yesterday's riddle is still open")
            : tr(context, '✓ Trouvée · la suivante dans ${dailyCountdown(context, daily.clock())}',
                '✓ Solved · next one in ${dailyCountdown(context, daily.clock())}');
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('dailyBanner'),
            onTap: () => _open(context),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 58,
              padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: alert
                      ? const [Color(0xF2551A22), Color(0xF23A1216)]
                      : const [Color(0xE6201812), Color(0xE6140F0B)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: alert ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.5), width: alert ? 1.5 : 1),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0x33C9A24B),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Text('🎬', style: TextStyle(fontSize: 20)),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(tr(context, 'ÉNIGME DU JOUR', 'DAILY RIDDLE'),
                              style: AppTextStyles.display(size: 20, color: AppColors.goldBright)),
                        ),
                        // Comme le titre : la ligne rétrécit au lieu d'être coupée (« la suivante dans 15 h 48 »).
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(subtitle,
                              key: const ValueKey('dailyBannerLine'),
                              maxLines: 1,
                              style: AppTextStyles.body(size: 11.5, weight: FontWeight.w600, color: const Color(0xFFECE3D2))),
                        ),
                      ],
                    ),
                  ),
                  if (streak > 0) ...[
                    const SizedBox(width: 6),
                    HudChip(chipKey: const ValueKey('dailyBannerStreak'), leading: '🔥', text: '$streak'),
                  ],
                  const Icon(Icons.chevron_right, color: AppColors.goldBright, size: 22),
                ],
              ),
            ),
          ),
        ),
        if (alert) const Positioned(top: -7, right: -5, child: RedBadge(text: '!')),
      ],
    );
  }
}

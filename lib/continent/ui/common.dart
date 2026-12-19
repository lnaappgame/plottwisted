import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/joker.dart';
import '../../services/game_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/joker_style.dart';
import '../data/continent_data.dart';
import '../logic/island_light.dart';

/// Textes du Continent : français et anglais côte à côte (v0 — à passer dans
/// les fichiers ARB quand les écrans seront stabilisés).
String tr(BuildContext context, String fr, String en) =>
    Localizations.localeOf(context).languageCode == 'en' ? en : fr;

bool isEn(BuildContext context) => Localizations.localeOf(context).languageCode == 'en';

/// Sous-titre d'une région à deux lumières (l'Île Prime Time) à l'heure
/// [now] : le temps qu'il reste avant 20 h, ou « allumées » de 20 h à 6 h.
String islandLightLine(BuildContext context, DateTime now) {
  final left = IslandLight.untilLightsOn(now);
  if (left == null) return tr(context, 'Les lumières sont allumées', 'The lights are on');
  final t = left.inHours >= 1
      ? tr(context, '${left.inHours} h', '${left.inHours}h')
      : '${left.inMinutes.clamp(1, 59)} min';
  return tr(context, "Les lumières s'allument dans $t", 'The lights come on in $t');
}

/// Nombre avec virgule décimale à la française.
String frNumber(double v, BuildContext context, {int digits = 1}) {
  final s = v.toStringAsFixed(digits);
  return isEn(context) ? s : s.replaceAll('.', ',');
}

/// Pastille de la barre du haut (fond sombre translucide).
class HudChip extends StatelessWidget {
  final String text;
  final String? leading;
  final VoidCallback? onTap;
  final Key? chipKey;
  const HudChip({super.key, required this.text, this.leading, this.onTap, this.chipKey});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: chipKey,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xCC120D09),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (leading != null) ...[
            Text(leading!, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 4),
          ],
          Text(text,
              style: AppTextStyles.body(size: 12.5, weight: FontWeight.w800, color: AppColors.goldBright)),
        ]),
      ),
    );
  }
}

class HudIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Key? buttonKey;
  const HudIconButton({super.key, required this.icon, required this.onTap, this.tooltip, this.buttonKey});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xCC120D09),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
          ),
          child: Icon(icon, color: AppColors.goldBright, size: 18),
        ),
      ),
    );
  }
}

/// Bandeau d'information en bas de l'écran (toast).
void showMapToast(BuildContext context, String title, String text) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: const Color(0xF0241C16),
    duration: const Duration(milliseconds: 3200),
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12), side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5))),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.display(size: 17, color: AppColors.goldBright)),
        if (text.isNotEmpty)
          Text(text, style: AppTextStyles.body(size: 13, color: const Color(0xFFECE3D2)).copyWith(height: 1.35)),
      ],
    ),
  ));
}

/// Total de jokers en stock (tous types).
int totalJokers(GameState game) => JokerKind.values.fold(0, (n, k) => n + game.countOf(k)) + game.skipJokerCount;

/// Détail des jokers en stock.
class JokersDialog extends StatelessWidget {
  const JokersDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameState>();
    final t = AppLocalizations.of(context);
    const colors = AppColors(false);
    return Dialog(
      backgroundColor: const Color(0xFF241C16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr(context, 'TES JOKERS', 'YOUR JOKERS'),
                textAlign: TextAlign.center, style: AppTextStyles.display(size: 22)),
            const SizedBox(height: 12),
            for (final k in JokerKind.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: jokerColor(k, colors), shape: BoxShape.circle),
                    child: Text(k.icon, style: const TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(jokerName(k, t),
                          style: AppTextStyles.body(size: 14, color: const Color(0xFFECE3D2)))),
                  Text('${game.countOf(k)}',
                      style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: AppColors.goldBright)),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const SizedBox(width: 26, child: Text('⏭️', textAlign: TextAlign.center)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(t.gameSkipForGood,
                        style: AppTextStyles.body(size: 14, color: const Color(0xFFECE3D2)))),
                Text('${game.skipJokerCount}',
                    style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: AppColors.goldBright)),
              ]),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.commonClose, style: AppTextStyles.body(size: 13, color: AppColors.gold)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Montre, l'un après l'autre, les messages en attente (zone conquise,
/// région débloquée...) quand la carte redevient visible.
Future<void> showPendingMapEvents(BuildContext context, ContinentGame game) async {
  while (game.pendingEvents.isNotEmpty && context.mounted) {
    final e = game.pendingEvents.removeAt(0);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF241C16),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18), side: BorderSide(color: AppColors.gold.withValues(alpha: 0.6))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(e.icon, textAlign: TextAlign.center, style: const TextStyle(fontSize: 44)),
              const SizedBox(height: 6),
              Text(e.title, textAlign: TextAlign.center, style: AppTextStyles.display(size: 26)),
              const SizedBox(height: 8),
              Text(e.body,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 14, color: const Color(0xFFECE3D2)).copyWith(height: 1.45)),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(tr(context, 'SUPER !', 'GREAT!'),
                    style: AppTextStyles.display(size: 16, color: const Color(0xFFECE3D2))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dégradé sombre derrière la barre du haut, qui laisse passer les touchers
/// vers la carte (îles et étiquettes juste sous la barre).
class TopFade extends StatelessWidget {
  final Widget child;
  const TopFade({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xE60B0806), Color(0x000B0806)],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Fond flouté des pages posées sur la carte : petite version du gros plan
/// de la région [regionId] (480 px de large suffisent, il est flouté).
ImageProvider regionBackdrop(int regionId) =>
    ResizeImage(AssetImage(MapAssets.regionImage(regionId)), width: 480, policy: ResizeImagePolicy.fit);

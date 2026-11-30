import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../data/continent_data.dart';
import '../logic/continent_rules.dart';
import '../logic/map_progress.dart';
import '../naming.dart';
import 'common.dart';

/// Fiche d'une zone : ses 5 énigmes (à faire / trouvée ★ / ratée / passée),
/// le bonus « nom rouge » gagné, et le bouton Jouer. Renvoie l'index de
/// l'énigme choisie (ou null).
class ZoneSheet extends StatelessWidget {
  final int zoneId;
  const ZoneSheet({super.key, required this.zoneId});

  @override
  Widget build(BuildContext context) {
    final game = context.read<ContinentGame>();
    final progress = context.watch<MapProgress>();
    final data = game.data;
    final rules = game.rules;
    final zone = data.map.zoneById[zoneId]!;
    final region = data.map.regionById[zone.regionId]!;
    final riddles = data.riddlesOf(zoneId);
    final en = isEn(context);
    final loc = en ? 'en' : 'fr';
    final stars = rules.starsIn(zoneId), n = riddles.length;
    final conquered = rules.conquered.contains(zoneId);
    final next = game.nextUnsolved(zoneId);
    final world = riddles.whereType<WrittenRiddle>().firstOrNull?.gameWorld;

    String subtitle;
    if (zone.isPictos) {
      subtitle = tr(context, '$kStoryboardName : $n films racontés en images · trouve le titre parmi 4 réponses',
          '$kStoryboardName: $n movies told in pictures · pick the title among 4 answers');
    } else if (zone.isFun) {
      subtitle = tr(context, 'Pause fun : $n questions pour rire · trouve la bonne réponse parmi 4',
          'Fun break: $n light questions · pick the right answer among 4');
    } else {
      final w = world?.categoryLabelFor(loc) ?? zone.monde;
      subtitle = tr(context, '$n énigmes écrites · monde « $w »', '$n written riddles · “$w” world');
    }

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A211A), Color(0xFF1A1410)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0x66C9A24B), borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 8),
            Text(
                '${region.nameFor(loc)} · ${conquered ? tr(context, 'conquise', 'conquered') : tr(context, 'terre ouverte', 'open land')}',
                style: AppTextStyles.body(size: 11.5, weight: FontWeight.w700, color: AppColors.gold)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(data.zoneName(zone, loc).toUpperCase(),
                      style: AppTextStyles.display(size: 26, color: AppColors.goldBright)),
                ),
                Text('$stars / $n ★', style: AppTextStyles.display(size: 24, color: AppColors.goldBright)),
              ],
            ),
            Text(subtitle, style: AppTextStyles.body(size: 12.5, color: const Color(0xFFCFC3AE))),
            const SizedBox(height: 10),
            for (final r in riddles) _RiddleRow(riddle: r, progress: progress),
            const SizedBox(height: 10),
            ElevatedButton(
              key: const ValueKey('zonePlay'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.crimson,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: next == null ? null : () => Navigator.of(context).pop(next.index),
              child: Text(
                next == null
                    ? tr(context, 'ZONE CONQUISE 👑', 'ZONE CONQUERED 👑')
                    : stars > 0
                        ? tr(context, 'CONTINUER · ${n - stars} à trouver', 'CONTINUE · ${n - stars} to find')
                        : zone.isFun
                            ? tr(context, 'JOUER · 1 ★ par bonne réponse', 'PLAY · 1 ★ per right answer')
                            : tr(context, 'JOUER · 1 ★ par titre trouvé', 'PLAY · 1 ★ per title found'),
                style: AppTextStyles.display(size: 17, color: const Color(0xFFECE3D2)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RiddleRow extends StatelessWidget {
  final ZoneRiddle riddle;
  final MapProgress progress;
  const _RiddleRow({required this.riddle, required this.progress});

  @override
  Widget build(BuildContext context) {
    final status = progress.statusOf(riddle.key);
    final bonus = progress.bonusOf(riddle.key);
    final en = isEn(context);
    final found = status == RiddleStatus.found;
    String title;
    String sub;
    if (found) {
      final r = riddle;
      title = switch (r) {
        WrittenRiddle() => '${r.puzzle.titleFor(en ? 'en' : 'fr')} (${r.puzzle.year})',
        PictoZoneRiddle() => r.picto.titleFor(en ? 'en' : 'fr'),
        FunZoneRiddle() => () {
            final qcm = r.questionAt(progress.funTurnOf(r.key)).qcmFor(en ? 'en' : 'fr');
            return qcm.choices[qcm.answer];
          }(),
      };
      sub = tr(context, 'Trouvée · revoir la révélation', 'Found · see the reveal again');
    } else {
      final fun = riddle is FunZoneRiddle;
      title = fun
          ? tr(context, 'Question ${riddle.index + 1}', 'Question ${riddle.index + 1}')
          : tr(context, 'Énigme ${riddle.index + 1}', 'Riddle ${riddle.index + 1}');
      sub = switch (status) {
        RiddleStatus.failed when fun =>
          tr(context, 'Ratée · une autre question t\'attend', 'Missed · another question awaits'),
        RiddleStatus.failed => tr(context, 'Ratée · à retenter', 'Missed · try again'),
        RiddleStatus.skipped => tr(context, 'Passée · à reprendre', 'Skipped · come back to it'),
        _ => tr(context, 'À faire', 'To do'),
      };
    }
    final pip = found
        ? '★'
        : status == RiddleStatus.failed
            ? '✗'
            : status == RiddleStatus.skipped
                ? '⏭'
                : '${riddle.index + 1}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        key: ValueKey('zoneRiddle:${riddle.index}'),
        onTap: () => Navigator.of(context).pop(riddle.index),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: found ? const Color(0x33C9A24B) : const Color(0x22000000),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: found ? AppColors.gold.withValues(alpha: 0.6) : const Color(0x33C9A24B)),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: found
                      ? AppColors.goldBright
                      : status == RiddleStatus.failed
                          ? AppColors.crimsonBright
                          : const Color(0x33FFFFFF),
                ),
                child: Text(pip,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: found ? const Color(0xFF2A1A08) : Colors.white)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(
                            size: 14, weight: FontWeight.w700, color: found ? AppColors.goldBright : const Color(0xFFECE3D2))),
                    Text(sub, style: AppTextStyles.body(size: 11, color: const Color(0xFF9C8D78))),
                  ],
                ),
              ),
              if (bonus == true)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Tooltip(
                    message: tr(context, 'Bonus nom rouge réussi', 'Red name bonus won'),
                    child: const Text('🎀', style: TextStyle(fontSize: 16)),
                  ),
                ),
              const Icon(Icons.chevron_right, color: AppColors.gold),
            ],
          ),
        ),
      ),
    );
  }
}

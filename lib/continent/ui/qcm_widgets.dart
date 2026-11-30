import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'common.dart';

// Widgets du QCM, communs aux Storyboards (picto_view.dart) et aux mini-zones
// fun (fun_view.dart) : une réponse à toucher, les points d'essais, un encadré.

enum QcmTileState { idle, trap, cut, right, dim }

/// Une réponse du QCM.
class QcmChoiceTile extends StatelessWidget {
  final String label;
  final QcmTileState state;
  final VoidCallback? onTap;

  /// Étiquette d'une réponse fausse touchée : « PIÈGE ! » (Storyboards) par
  /// défaut, « FAUX ! » dans les mini-zones fun.
  final String? wrongTag;
  const QcmChoiceTile({super.key, required this.label, required this.state, required this.onTap, this.wrongTag});

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (state) {
      QcmTileState.idle => (const Color(0xE6120D09), AppColors.gold, const Color(0xFFECE3D2)),
      QcmTileState.trap => (const Color(0xFF5A1620), AppColors.redBright, const Color(0xCCFFFFFF)),
      QcmTileState.cut => (const Color(0x66120D09), const Color(0x33C9A24B), const Color(0x55ECE3D2)),
      QcmTileState.right => (const Color(0xFF3E6B3E), AppColors.greenBright, Colors.white),
      QcmTileState.dim => (const Color(0x99120D09), const Color(0x44C9A24B), const Color(0x99ECE3D2)),
    };
    final struck = state == QcmTileState.trap || state == QcmTileState.cut;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: state == QcmTileState.idle ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: state == QcmTileState.right ? 2 : 1),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 58,
                child: state == QcmTileState.cut
                    ? const Text('✂️', style: TextStyle(fontSize: 13, color: Color(0x88FFFFFF)))
                    : null,
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: fg).copyWith(
                    decoration: struck ? TextDecoration.lineThrough : null,
                    decorationColor: state == QcmTileState.trap ? Colors.white : fg,
                    decorationThickness: 2,
                  ),
                ),
              ),
              SizedBox(
                width: 58,
                child: switch (state) {
                  QcmTileState.trap => Container(
                      key: const ValueKey('pictoTrapTag'),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.redBright, borderRadius: BorderRadius.circular(6)),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        // ExtraBold (w800) : la graisse Black n'est pas embarquée
                        // (assets/google_fonts), elle provoquait une erreur de police.
                        child: Text(wrongTag ?? tr(context, 'PIÈGE !', 'TRAP!'),
                            style: AppTextStyles.body(size: 10.5, weight: FontWeight.w800, color: Colors.white)),
                      ),
                    ),
                  QcmTileState.right => const Align(
                      alignment: Alignment.centerRight, child: Icon(Icons.check_circle, color: Colors.white, size: 20)),
                  _ => null,
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QcmAttemptDots extends StatelessWidget {
  final int left;
  final int total;
  const QcmAttemptDots({super.key, required this.left, required this.total});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var k = 0; k < total; k++)
          Container(
            width: 11,
            height: 11,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: k < left ? AppColors.goldBright : const Color(0x33FFFFFF),
            ),
          ),
      ],
    );
  }
}

class QcmInfoBox extends StatelessWidget {
  final String icon;
  final String text;
  const QcmInfoBox({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
      ),
      child: Text('$icon  $text',
          style: AppTextStyles.body(size: 13, color: const Color(0xFFECE3D2)).copyWith(height: 1.45)),
    );
  }
}

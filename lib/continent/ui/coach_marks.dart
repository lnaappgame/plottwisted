import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'common.dart';

/// Une bulle d'aide du premier lancement.
class CoachStep {
  final String icon;
  final String text;

  /// Où poser la bulle sur l'écran (Alignment), et le point montré par la
  /// flèche, en fraction de l'écran (null : pas de flèche).
  final Alignment bubble;
  final Offset? pointAt;
  const CoachStep({required this.icon, required this.text, required this.bubble, this.pointAt});
}

/// Les trois bulles de la première arrivée sur la carte (2.2.0) : le but, le rendez-vous du jour, la première
/// zone. [regions] et [stars] viennent des règles du jeu ; [startZoneName] est le nom de la zone de départ ;
/// [banner] est le point du bandeau de l'énigme du jour (null : pas de bandeau, la bulle est omise).
/// Le toucher de la dernière bulle fait ce que fait CONTINUER (voir ContinentScreen._nextCoach).
List<CoachStep> continentCoachSteps(BuildContext context,
        {required int regions, required int stars, required String startZoneName, Offset? heart, Offset? banner}) =>
    [
      CoachStep(
        icon: '🗺️',
        text: tr(
            context,
            'Voici le Continent du cinéma : $regions régions, $stars étoiles à gagner. Ton but : le conquérir, zone par zone.',
            'This is the Continent of Cinema: $regions regions, $stars stars to win. Your goal: conquer it, zone by zone.'),
        bubble: const Alignment(0, 0.3),
      ),
      if (banner != null)
        CoachStep(
          icon: '📅',
          text: tr(
              context,
              'Chaque jour, une énigme du jour ici, la même pour tous. 30 secondes, 1 joker, et une série à faire grandir.',
              'Every day, a daily riddle here, the same for everyone. 30 seconds, 1 joker, and a streak to grow.'),
          bubble: const Alignment(0, -0.1),
          pointAt: banner,
        ),
      CoachStep(
        icon: '👆',
        text: tr(
            context,
            'Ta première zone : $startZoneName.\n5 titres trouvés = 5 ★ = zone conquise. Touche pour commencer !',
            'Your first zone: $startZoneName.\n5 titles found = 5 ★ = zone conquered. Tap to start!'),
        bubble: const Alignment(0, 0.62),
        pointAt: heart,
      ),
    ];

/// Voile + bulle d'aide ; toucher n'importe où passe à la suivante.
class CoachOverlay extends StatelessWidget {
  final CoachStep step;
  final int index;
  final int count;
  final VoidCallback onNext;
  const CoachOverlay({super.key, required this.step, required this.index, required this.count, required this.onNext});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('coachOverlay'),
      behavior: HitTestBehavior.opaque,
      onTap: onNext,
      child: LayoutBuilder(builder: (context, c) {
        final size = c.biggest;
        final point = step.pointAt == null ? null : Offset(step.pointAt!.dx * size.width, step.pointAt!.dy * size.height);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _SpotlightPainter(point)),
            ),
            if (point != null)
              Positioned(
                left: point.dx - 24,
                top: point.dy - 24,
                child: const IgnorePointer(
                  child: Icon(Icons.touch_app, size: 48, color: AppColors.goldBright, shadows: [
                    Shadow(color: Colors.black, blurRadius: 8),
                  ]),
                ),
              ),
            Align(
              alignment: step.bubble,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                constraints: const BoxConstraints(maxWidth: 380),
                decoration: BoxDecoration(
                  color: const Color(0xFF241C16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.goldBright, width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 16)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(step.icon, style: const TextStyle(fontSize: 30, color: AppColors.goldBright)),
                    const SizedBox(height: 6),
                    // « ★ » : la police du corps (400) ne le dessine pas, il faut une graisse 600 ou 700.
                    Text.rich(
                      TextSpan(children: [
                        for (final part in RegExp('★|[^★]+').allMatches(step.text).map((m) => m[0]!))
                          part == '★'
                              ? TextSpan(text: part, style: const TextStyle(fontWeight: FontWeight.w700))
                              : TextSpan(text: part),
                      ]),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(size: 15, color: const Color(0xFFECE3D2)).copyWith(height: 1.45),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${index + 1} / $count', style: AppTextStyles.body(size: 12, color: AppColors.gold)),
                        Text(index + 1 < count ? tr(context, 'SUIVANT ›', 'NEXT ›') : tr(context, "C'EST PARTI !", "LET'S GO!"),
                            style: AppTextStyles.display(size: 16, color: AppColors.goldBright)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Offset? point;
  _SpotlightPainter(this.point);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    canvas.drawRect(rect, Paint()..color = const Color(0xB3000000));
    if (point != null) {
      canvas.drawCircle(point!, 62, Paint()..blendMode = BlendMode.clear);
    }
    canvas.restore();
    if (point != null) {
      canvas.drawCircle(
          point!,
          62,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = AppColors.goldBright);
    }
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.point != point;
}

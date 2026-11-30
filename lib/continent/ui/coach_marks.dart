import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../naming.dart';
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

List<CoachStep> continentCoachSteps(BuildContext context, {Offset? heart, Offset? island, Offset? lockedRegion}) => [
      CoachStep(
        icon: '👆',
        text: tr(
            context,
            'Touche le Cœur du cinéma, au centre du continent : ta première zone, « Blockbusters · 1 », t\'y attend.',
            'Tap the Heart of Cinema, in the middle of the continent: your first zone, “Blockbusters · 1”, is waiting there.'),
        bubble: const Alignment(0, 0.62),
        pointAt: heart,
      ),
      CoachStep(
        icon: '★',
        text: tr(
            context,
            'Une zone = 5 énigmes : 1 ★ par titre trouvé, 5 ★ = zone conquise. Ensuite, « Premières images » '
                's\'ouvre : le $kStoryboardName, des films racontés en 4 images.',
            'A zone = 5 riddles: 1 ★ per title found, 5 ★ = zone conquered. Then “First Frames” opens: '
                'the $kStoryboardName, movies told in 4 pictures.'),
        bubble: const Alignment(0, 0.55),
      ),
      CoachStep(
        icon: '🔒',
        text: tr(context, 'Tes étoiles ouvrent de nouvelles régions : le cadenas indique combien il en faut.',
            'Your stars open new regions: the padlock shows how many you need.'),
        bubble: const Alignment(0, 0.6),
        pointAt: lockedRegion,
      ),
      CoachStep(
        icon: '🏝️',
        text: tr(
            context,
            'Les îles autour du continent sont les défis : défi du jour, énigme de la semaine, bobine, arène… '
                'Une pastille rouge = quelque chose t\'attend !',
            'The islands around the continent are the challenges: daily challenge, weekly riddle, reel, arena… '
                'A red badge = something is waiting for you!'),
        bubble: const Alignment(0, 0.25),
        pointAt: island,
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
                    Text(step.text,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body(size: 15, color: const Color(0xFFECE3D2)).copyWith(height: 1.45)),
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

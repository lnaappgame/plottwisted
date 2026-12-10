import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// « Page de pub (pour rire) » : une fausse pub humoristique entre deux
/// manches, dans un petit téléviseur d'un autre temps. Volontairement très
/// différente d'une vraie pub : couleurs du jeu, bandeau « PUB POUR RIRE »,
/// aucun bouton qui imite la fermeture d'une pub, aucun lien cliquable.
///
/// Animation FINIE (1,3 s, jamais en boucle, pour que les tests s'arrêtent) :
/// l'écran s'allume en un trait lumineux qui s'ouvre, un balayage passe, puis
/// l'image scintille un instant avant de se stabiliser.
class PartyJokeAd extends StatefulWidget {
  final String banner;
  final String product;
  final String slogan;
  final List<String> lines;
  const PartyJokeAd({
    super.key,
    required this.banner,
    required this.product,
    required this.slogan,
    required this.lines,
  });

  @override
  State<PartyJokeAd> createState() => _PartyJokeAdState();
}

class _PartyJokeAdState extends State<PartyJokeAd> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        // Allumage : le trait s'élargit (0 à 0,2) puis s'ouvre en hauteur (0,15 à 0,5).
        final w = Curves.easeOut.transform((t / 0.2).clamp(0.0, 1.0));
        final h = Curves.easeOutCubic.transform(((t - 0.15) / 0.35).clamp(0.0, 1.0));
        // Scintillement qui s'éteint peu à peu après l'allumage.
        final flicker = t < 0.5 ? 1.0 : 1.0 - 0.22 * math.sin(t * 90) * (1 - t) * 2;
        final sweep = ((t - 0.3) / 0.6).clamp(0.0, 1.0);
        return Transform.scale(
          scaleX: 0.25 + 0.75 * w,
          scaleY: 0.02 + 0.98 * h,
          child: Opacity(
            opacity: flicker.clamp(0.0, 1.0),
            child: Container(
              key: const ValueKey('partyJokeAdTv'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF241A12),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: AppColors.gold, width: 3),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      color: const Color(0xFF1A1410), // écran toujours sombre, quel que soit le thème
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            key: const ValueKey('partyJokeAdBanner'),
                            color: AppColors.crimsonBright,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(widget.banner,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.display(size: 24, color: AppColors.goldBright).copyWith(letterSpacing: 4)),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
                            child: Column(
                              children: [
                                Text(widget.product,
                                    key: const ValueKey('partyJokeAdProduct'),
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.display(size: 34, color: AppColors.goldBright)),
                                const SizedBox(height: 8),
                                Text(widget.slogan,
                                    key: const ValueKey('partyJokeAdSlogan'),
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.body(size: 19, weight: FontWeight.w800, color: AppColors.orangeBright)
                                        .copyWith(fontStyle: FontStyle.italic)),
                                const SizedBox(height: 14),
                                for (final line in widget.lines)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(line,
                                        key: const ValueKey('partyJokeAdLine'),
                                        textAlign: TextAlign.center,
                                        style: AppTextStyles.body(size: 20, color: const Color(0xFFECE3D2))),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Lignes de balayage fixes, comme sur un vieux tube cathodique.
                    Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _ScanlinePainter(sweep)))),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ScanlinePainter extends CustomPainter {
  /// Avancée du balayage lumineux (0 à 1), qui descend une fois.
  final double sweep;
  const _ScanlinePainter(this.sweep);

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..color = Colors.black.withValues(alpha: 0.13);
    for (double y = 0; y < size.height; y += 4) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1.5), line);
    }
    if (sweep > 0 && sweep < 1) {
      final y = size.height * sweep;
      final band = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, y - 30, size.width, 60));
      canvas.drawRect(Rect.fromLTWH(0, y - 30, size.width, 60), band);
    }
  }

  @override
  bool shouldRepaint(_ScanlinePainter old) => old.sweep != sweep;
}

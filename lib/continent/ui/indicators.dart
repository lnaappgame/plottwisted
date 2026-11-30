import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Indicateurs classiques de jeu mobile, partagés par la carte, les régions
/// et les îles : pastille rouge, ruban NOUVEAU, halo qui pulse, flèche qui
/// rebondit vers la zone conseillée.

/// Pastille rouge avec « ! » ou un nombre.
class RedBadge extends StatelessWidget {
  final String text;
  final double size;
  const RedBadge({super.key, required this.text, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      padding: EdgeInsets.symmetric(horizontal: text.length > 1 ? 4 : 0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE53935),
        borderRadius: BorderRadius.circular(size / 2),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 3, offset: Offset(0, 1))],
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: size * 0.6, fontWeight: FontWeight.w900, color: Colors.white, height: 1.05)),
    );
  }
}

/// Petit ruban (« NOUVEAU », « NOUVELLE », « BIENTÔT »...).
class Ribbon extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;
  const Ribbon({super.key, required this.text, this.color = const Color(0xFFE53935), this.textColor = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 3, offset: Offset(0, 1))],
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: textColor, height: 1.1)),
    );
  }
}

/// Fait battre doucement son enfant (échelle) et, si [glow], l'entoure d'un
/// halo doré qui pulse.
class Pulse extends StatefulWidget {
  final Widget child;
  final bool active;
  final bool glow;
  final Color glowColor;
  final double minScale, maxScale;
  final double glowRadius;
  const Pulse({
    super.key,
    required this.child,
    this.active = true,
    this.glow = false,
    this.glowColor = AppColors.goldBright,
    this.minScale = 0.94,
    this.maxScale = 1.06,
    this.glowRadius = 30,
  });

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.active && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        final scale = widget.minScale + (widget.maxScale - widget.minScale) * t;
        Widget out = Transform.scale(scale: scale, child: child);
        if (widget.glow) {
          out = DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.glowColor.withValues(alpha: 0.25 + 0.45 * t),
                  blurRadius: widget.glowRadius * (0.6 + 0.6 * t),
                  spreadRadius: 2 + 6 * t,
                ),
              ],
            ),
            child: out,
          );
        }
        return out;
      },
    );
  }
}

/// Flèche (ou main) qui rebondit en montrant le point juste en dessous (ou
/// juste au-dessus avec [pointUp] : la flèche passe alors sous sa cible,
/// pointe vers le haut et l'étiquette est dessous).
class BouncingArrow extends StatefulWidget {
  final String label;
  final bool pointUp;
  const BouncingArrow({super.key, this.label = '', this.pointUp = false});

  @override
  State<BouncingArrow> createState() => _BouncingArrowState();
}

class _BouncingArrowState extends State<BouncingArrow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          // Le rebond s'éloigne de la cible.
          final up = widget.pointUp;
          final dy = (up ? 10 : -10) * Curves.easeInOut.transform(_c.value);
          final pill = widget.label.isEmpty
              ? null
              : Container(
                  margin: up ? const EdgeInsets.only(top: 2) : const EdgeInsets.only(bottom: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.goldBright,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 4)],
                  ),
                  child: Text(widget.label,
                      style: const TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF2A1A08), letterSpacing: 0.5)),
                );
          final arrow = Transform.rotate(
            angle: up ? -math.pi / 2 : math.pi / 2,
            child: const Icon(Icons.play_arrow_rounded, size: 34, color: AppColors.goldBright, shadows: [
              Shadow(color: Color(0xCC000000), blurRadius: 6),
            ]),
          );
          return Transform.translate(
            offset: Offset(0, dy),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: up ? [arrow, if (pill != null) pill] : [if (pill != null) pill, arrow],
            ),
          );
        },
      ),
    );
  }
}

/// Barre de progression fine (étiquettes de régions).
class ThinProgress extends StatelessWidget {
  final double value;
  final double width;
  const ThinProgress({super.key, required this.value, this.width = 90});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 4,
      decoration: BoxDecoration(color: const Color(0x55000000), borderRadius: BorderRadius.circular(2)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(color: AppColors.goldBright, borderRadius: BorderRadius.circular(2)),
        ),
      ),
    );
  }
}

/// Animation de conquête d'une zone (jouée une fois) : l'étiquette éclate
/// puis se pose, un anneau de la couleur de la région s'élargit, des étoiles
/// jaillissent, et un ruban « CONQUISE ! » apparaît.
class ConquestBurst extends StatefulWidget {
  final Widget child;
  final Color color;
  const ConquestBurst({super.key, required this.child, required this.color});

  @override
  State<ConquestBurst> createState() => _ConquestBurstState();
}

class _ConquestBurstState extends State<ConquestBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        // Pop : 0,6 → 1,25 → 1.
        final scale = t < 0.35
            ? 0.6 + 0.65 * Curves.easeOut.transform(t / 0.35)
            : 1.25 - 0.25 * Curves.easeInOut.transform(((t - 0.35) / 0.4).clamp(0.0, 1.0));
        final ring = Curves.easeOut.transform(t);
        // La taille de l'ensemble est celle de l'étiquette (enfant non
        // positionné) : l'anneau et les étoiles débordent autour, le ruban se
        // pose juste au-dessus de l'étiquette.
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.scale(scale: scale, child: child),
            // Anneau qui s'élargit et s'efface.
            Positioned.fill(
              child: IgnorePointer(
                child: OverflowBox(
                  maxWidth: 260,
                  maxHeight: 260,
                  child: Opacity(
                    opacity: (1 - ring).clamp(0.0, 1.0),
                    child: Container(
                      width: 40 + 160 * ring,
                      height: 40 + 160 * ring,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.goldBright, width: 3),
                        color: widget.color.withValues(alpha: 0.35 * (1 - ring)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Étoiles qui jaillissent.
            for (var i = 0; i < 8; i++)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: Offset(math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)) * (20 + 70 * ring),
                      child: Opacity(
                        opacity: (1 - t).clamp(0.0, 1.0),
                        child: const Text('★', style: TextStyle(fontSize: 18, color: AppColors.goldBright, shadows: [
                          Shadow(color: Colors.black, blurRadius: 4),
                        ])),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: -14,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Opacity(
                    // Le ruban apparaît, reste un instant, puis s'efface.
                    opacity: (t < 0.8 ? t * 3 : (1 - t) * 5).clamp(0.0, 1.0),
                    child: Ribbon(text: en ? 'CONQUERED!' : 'CONQUISE !', color: const Color(0xFFB8860B)),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

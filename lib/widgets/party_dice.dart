import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Les deux dés d'une équipe, avec un court lancer animé (1,2 s) quand la
/// valeur arrive. Purement visuel : les valeurs [d1] et [d2] viennent du
/// journal de partie (identiques sur tous les téléphones), l'animation ne
/// fait que faire défiler des faces avant de s'arrêter dessus. Tant que
/// l'équipe n'a pas lancé ([d1] nul), deux dés vides.
class PartyDice extends StatefulWidget {
  final int? d1;
  final int? d2;
  final Color color;
  final double size;

  const PartyDice({super.key, required this.d1, required this.d2, required this.color, this.size = 34});

  /// Durée du lancer : 1,5 s au plus.
  static const Duration rollDuration = Duration(milliseconds: 1200);

  @override
  State<PartyDice> createState() => _PartyDiceState();
}

class _PartyDiceState extends State<PartyDice> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: PartyDice.rollDuration);

  @override
  void initState() {
    super.initState();
    if (widget.d1 != null) _controller.forward();
  }

  @override
  void didUpdateWidget(PartyDice old) {
    super.didUpdateWidget(old);
    if (widget.d1 != null && (old.d1 != widget.d1 || old.d2 != widget.d2)) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final rolling = widget.d1 != null && t < 1;
        // Une face au hasard toutes les 90 ms environ, tirée d'un compteur :
        // sans importance pour la partie.
        final tick = (t * PartyDice.rollDuration.inMilliseconds / 90).floor();
        int shown(int salt, int? value) {
          if (value == null) return 0;
          if (!rolling) return value;
          return 1 + math.Random(tick * 13 + salt).nextInt(6);
        }

        Widget die(int salt, int? value) => Transform.rotate(
              angle: rolling ? math.sin(t * 24 + salt) * (1 - t) * 0.5 : 0,
              child: _DieFace(value: shown(salt, value), color: widget.color, size: widget.size),
            );

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [die(1, widget.d1), SizedBox(width: widget.size * 0.25), die(2, widget.d2)],
        );
      },
    );
  }
}

/// Une face de dé : points blancs sur fond de la couleur de l'équipe ; vide
/// pour [value] = 0.
class _DieFace extends StatelessWidget {
  final int value;
  final Color color;
  final double size;
  const _DieFace({required this.value, required this.color, required this.size});

  // Position des points sur une grille 3 × 3 (ligne, colonne).
  static const Map<int, List<(int, int)>> _pips = {
    1: [(1, 1)],
    2: [(0, 0), (2, 2)],
    3: [(0, 0), (1, 1), (2, 2)],
    4: [(0, 0), (0, 2), (2, 0), (2, 2)],
    5: [(0, 0), (0, 2), (1, 1), (2, 0), (2, 2)],
    6: [(0, 0), (1, 0), (2, 0), (0, 2), (1, 2), (2, 2)],
  };

  @override
  Widget build(BuildContext context) {
    final pad = size * 0.14;
    final cell = (size - 2 * pad) / 3;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: value == 0 ? Colors.black26 : color,
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: Colors.white54, width: 1.5),
      ),
      child: value == 0
          ? Center(child: Text('?', style: TextStyle(color: Colors.white70, fontSize: size * 0.5, fontWeight: FontWeight.w800)))
          : Stack(
              children: [
                for (final (r, c) in _pips[value]!)
                  Positioned(
                    left: pad + c * cell + cell * 0.2,
                    top: pad + r * cell + cell * 0.2,
                    child: Container(
                      width: cell * 0.6,
                      height: cell * 0.6,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
    );
  }
}

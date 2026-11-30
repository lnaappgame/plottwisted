import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart' show Matrix4;

/// Vue inclinée de la carte (perspective), comme le prototype web :
/// `perspective(P) rotateX(angle)` autour du centre de l'écran, avec
/// P = 1,25 × le plus grand côté. Le haut du plateau s'éloigne.
///
/// Le « plan » est le plateau non incliné, dans le repère de l'écran ; la
/// carte y est posée avec une translation et une échelle (voir MapView).
class TiltProjection {
  final Size viewport;
  final double angleDeg;
  late final double _sin, _cos, _p, _ox, _oy;

  TiltProjection(this.viewport, this.angleDeg) {
    final a = angleDeg * math.pi / 180;
    _sin = math.sin(a);
    _cos = math.cos(a);
    _p = math.max(viewport.width, viewport.height) * 1.25;
    _ox = viewport.width / 2;
    _oy = viewport.height / 2;
  }

  /// Point du plan → point de l'écran.
  Offset toScreen(Offset plane) {
    final u = plane.dx - _ox, v = plane.dy - _oy;
    final d = _p - v * _sin;
    return Offset(_ox + u * _p / d, _oy + v * _p * _cos / d);
  }

  /// Point de l'écran → point du plan (inverse exact de [toScreen]).
  Offset toPlane(Offset screen) {
    final u = screen.dx - _ox, v = screen.dy - _oy;
    final yp = v * _p / (_p * _cos + v * _sin);
    final xp = u * (_p - yp * _sin) / _p;
    return Offset(_ox + xp, _oy + yp);
  }

  /// Matrice à appliquer au canevas pour dessiner le plan incliné (même
  /// transformation que [toScreen]).
  Matrix4 get matrix {
    final k = Matrix4.identity()
      ..setEntry(1, 1, _cos)
      ..setEntry(3, 1, -_sin / _p);
    return Matrix4.translationValues(_ox, _oy, 0)
      ..multiply(k)
      ..multiply(Matrix4.translationValues(-_ox, -_oy, 0));
  }
}

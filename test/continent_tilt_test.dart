import 'dart:ui';

import 'package:cine_devinette/continent/ui/tilt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/painting.dart' show MatrixUtils;

void main() {
  test('vue inclinée : écran → plan → écran retombe sur le même point', () {
    final proj = TiltProjection(const Size(412, 892), 15);
    for (final p in const [Offset(0, 0), Offset(206, 446), Offset(400, 10), Offset(30, 880), Offset(206, 100)]) {
      final back = proj.toScreen(proj.toPlane(p));
      expect((back - p).distance, lessThan(1e-6), reason: '$p');
    }
  });

  test('la matrice du canevas applique la même projection que toScreen', () {
    final proj = TiltProjection(const Size(412, 892), 15);
    final m = proj.matrix;
    for (final p in const [Offset(10, 20), Offset(206, 446), Offset(390, 850)]) {
      final v = MatrixUtils.transformPoint(m, p);
      final expected = proj.toScreen(p);
      expect(v.dx, closeTo(expected.dx, 1e-6));
      expect(v.dy, closeTo(expected.dy, 1e-6));
    }
  });

  test('le haut du plateau s\'éloigne (rétréci), le bas se rapproche', () {
    final proj = TiltProjection(const Size(400, 800), 15);
    final topWidth = proj.toScreen(const Offset(400, 0)).dx - proj.toScreen(const Offset(0, 0)).dx;
    final bottomWidth = proj.toScreen(const Offset(400, 800)).dx - proj.toScreen(const Offset(0, 800)).dx;
    expect(topWidth, lessThan(400));
    expect(bottomWidth, greaterThan(400));
  });
}

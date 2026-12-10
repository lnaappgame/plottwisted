import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Charge d'avance les polices embarquées du jeu (assets/google_fonts/).
///
/// Sans cela, la première image d'un test d'écran est mise en page avec la
/// police de secours, puis la vraie police arrive entre la mise en page et le
/// dessin : Flutter lève alors « debugSize == size » (TextPainter.paint).
/// À appeler dans `setUpAll`, hors de `testWidgets` (vrai temps).
Future<void> preloadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Graisses embarquées seulement (de Regular à ExtraBold, pas de Black).
  const weights = [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700, FontWeight.w800];
  for (final w in weights) {
    GoogleFonts.libreFranklin(fontWeight: w);
    GoogleFonts.libreFranklin(fontWeight: w, fontStyle: FontStyle.italic);
    GoogleFonts.lexend(fontWeight: w);
  }
  GoogleFonts.bebasNeue();
  await GoogleFonts.pendingFonts();
}

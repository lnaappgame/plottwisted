// Lumière de « L'Île Prime Time » (2.2.0) : la même île, de jour ou de soir
// selon l'heure du téléphone. Décision de Damien du 18/12/2026 :
// - plein jour de 7 h à 19 h ;
// - les lumières montent de 19 h à 20 h (« à 20 h, l'île s'allume ») ;
// - soir de 20 h à 6 h ;
// - le soir s'efface de 6 h à 7 h.
// Heure locale du téléphone : ni position, ni autorisation, ni table des
// saisons. Fonctions pures, testées aux bornes (test/island_light_test.dart).
import '../../services/internal_build.dart';

class IslandLight {
  IslandLight._();

  /// Bornes, en minutes depuis minuit.
  static const int dawnStart = 6 * 60; // le soir commence à s'effacer
  static const int dayStart = 7 * 60; // plein jour
  static const int duskStart = 19 * 60; // les lumières commencent à monter
  static const int nightStart = 20 * 60; // plein soir

  /// Part du soir à l'instant [t] : 0 = toile du jour seule, 1 = toile du
  /// soir entière, entre les deux pendant l'heure de fondu (en ligne droite).
  static double duskAt(DateTime t) {
    final m = t.hour * 60 + t.minute + t.second / 60.0;
    if (m >= nightStart || m <= dawnStart) return 1;
    if (m >= dayStart && m <= duskStart) return 0;
    if (m < dayStart) return 1 - (m - dawnStart) / (dayStart - dawnStart);
    return (m - duskStart) / (nightStart - duskStart);
  }

  /// Les lumières sont allumées (de 20 h à 6 h).
  static bool lightsOn(DateTime t) {
    final m = t.hour * 60 + t.minute;
    return m >= nightStart || m < dawnStart;
  }

  /// Temps restant avant 20 h, pour « Les lumières s'allument dans… » ;
  /// null quand elles sont déjà allumées.
  static Duration? untilLightsOn(DateTime t) {
    if (lightsOn(t)) return null;
    return DateTime(t.year, t.month, t.day, 20).difference(t);
  }

  /// APK de test seulement, jamais en production :
  /// `--dart-define=ILE_HEURE_TEST=21:30` (ou `21`) fait croire à l'île qu'il
  /// est cette heure-là, pour voir le soir en plein jour. Sans effet hors de
  /// la version interne, même si la valeur est passée par erreur.
  static const String _testHour = String.fromEnvironment('ILE_HEURE_TEST');

  /// L'heure qui compte pour l'île : [real], ou la même date à l'heure de
  /// test dans une version interne.
  static DateTime clock(DateTime real, {String testHour = _testHour, bool internal = kInternalBuild}) {
    if (!internal || testHour.trim().isEmpty) return real;
    final parts = testHour.trim().split(':');
    final h = int.tryParse(parts[0]);
    final m = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return real;
    return DateTime(real.year, real.month, real.day, h, m);
  }

  /// L'heure de l'île, maintenant.
  static DateTime now() => clock(DateTime.now());
}

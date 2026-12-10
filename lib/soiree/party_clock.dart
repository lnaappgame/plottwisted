/// Horloge commune d'une partie du mode Soirée.
///
/// Toutes les actions portent un horodatage pris sur cette horloge, et les
/// manches minutées (pitch mot à mot, 10 s du ping-pong, lettres de la
/// finale aux dés, blocage de 3 s) se calculent à partir de ces horodatages,
/// jamais de l'heure locale de l'appareil qui applique l'action. Ainsi, en
/// mode connecté (phase 2), tous les téléphones qui rejouent les mêmes
/// actions dans le même ordre obtiennent exactement le même état.
abstract interface class PartyClock {
  /// Millisecondes sur l'horloge de référence de la partie.
  int nowMs();
}

/// Horloge du téléphone, éventuellement recalée sur une référence commune.
///
/// En phase 1 (un seul téléphone), le décalage reste à 0. En phase 2, le
/// salon Firestore mesure l'écart avec l'heure du serveur (horodatage
/// serveur écrit puis relu) et le range dans [offsetMs].
class SystemPartyClock implements PartyClock {
  int offsetMs;
  SystemPartyClock({this.offsetMs = 0});

  @override
  int nowMs() => DateTime.now().millisecondsSinceEpoch + offsetMs;
}

/// Horloge pilotée à la main : tests du moteur, rejeu d'une partie.
class ManualPartyClock implements PartyClock {
  int _now;
  ManualPartyClock([this._now = 0]);

  @override
  int nowMs() => _now;

  set now(int value) => _now = value;
  void advance(int ms) => _now += ms;
}

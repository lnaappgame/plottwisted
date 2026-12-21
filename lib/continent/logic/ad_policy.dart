/// Pub forcée (interstitielle) du Continent : LE seul endroit à régler.
///
/// Même esprit que la v1 (GameState.mustShowForcedAd) :
/// - jamais le premier jour (la v1 : jamais pendant le premier monde) ;
/// - une interstitielle au retour sur la carte après une zone conquise, jamais
///   au milieu d'une zone ;
/// - au moins [minRiddlesBetween] énigmes trouvées depuis la précédente (la
///   v1, palier « 2e à 4e monde » : pas plus d'une pub forcée tous les 5
///   niveaux ; une zone en compte 5).
///
/// - jamais juste avant la fenêtre de l'offre de bienvenue (2.2.0) : une pub
///   plein écran avant une proposition d'achat fait mauvais effet. Cette
///   conquête-là seulement ; le compteur d'énigmes n'est pas remis à zéro, la
///   pub viendra à la conquête suivante.
///
/// Dans la version interne, la pub forcée est sans effet (NoAdService).
abstract final class ContinentAdPolicy {
  /// Pas de pub forcée le jour du premier lancement (jour UTC, comme le Défi).
  static const bool skipFirstDay = true;

  /// Énigmes trouvées au minimum entre deux pubs forcées.
  static const int minRiddlesBetween = 5;

  /// Faut-il montrer une interstitielle maintenant ? Appelé au retour sur la
  /// carte quand une zone vient d'être conquise. [offerWindowNext] : la
  /// fenêtre de l'offre de bienvenue va s'ouvrir à ce retour-ci.
  static bool shouldShowAfterConquest({
    required DateTime now,
    required DateTime firstLaunchDay,
    required int riddlesFoundSinceLastAd,
    bool offerWindowNext = false,
  }) {
    if (offerWindowNext) return false;
    if (skipFirstDay && _utcDay(now) == _utcDay(firstLaunchDay)) return false;
    return riddlesFoundSinceLastAd >= minRiddlesBetween;
  }

  static DateTime _utcDay(DateTime d) {
    final u = d.toUtc();
    return DateTime.utc(u.year, u.month, u.day);
  }
}

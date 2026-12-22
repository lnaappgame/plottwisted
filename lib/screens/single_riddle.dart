import 'package:flutter/widgets.dart';

import '../models/joker.dart';

/// Résultat d'une énigme jouée en mode « énigme seule » (Plot Twisted 2 —
/// Continent), rendu à la carte.
class SingleRiddleResult {
  /// Trouvée (bonne réponse, ou joker « Passer définitivement »).
  final bool solved;
  final bool withSkipJoker;

  /// Nombre de validations (essais) sur cette énigme.
  final int attempts;
  final List<JokerKind> jokers;

  const SingleRiddleResult({
    required this.solved,
    required this.withSkipJoker,
    required this.attempts,
    required this.jokers,
  });
}

/// Ce que le joueur vient de gagner sur la carte en trouvant une énigme écrite
/// (étoile et avancée de la zone), montré en tête de la révélation. Jamais pour
/// une relecture, le tutoriel ni les autres modes.
class ZoneGain {
  final String zoneName;

  /// Énigmes trouvées dans la zone, celle-ci comprise, sur [total].
  final int found;
  final int total;

  const ZoneGain({required this.zoneName, required this.found, required this.total});

  bool get conquered => found >= total;

  /// « ★ +1 · Blockbusters · 1 : 2 / 5 ».
  String headline() => '+1 · $zoneName : $found / $total';

  /// « Encore 3 titres pour conquérir la zone », ou « Zone conquise ! ».
  String progressLine(bool en) {
    if (conquered) return en ? 'Zone conquered!' : 'Zone conquise !';
    final left = total - found;
    if (en) return left == 1 ? '1 more title to conquer the zone' : '$left more titles to conquer the zone';
    return left == 1 ? 'Encore 1 titre pour conquérir la zone' : 'Encore $left titres pour conquérir la zone';
  }
}

/// Paramètres de l'écran de jeu de la v1 utilisé pour UNE énigme lancée
/// depuis la carte. L'énigme doit déjà être chargée par
/// `GameState.startSingle` avant de construire l'écran.
class SingleRiddleSetup {
  /// Fond de la page : gros plan de la région, flouté et assombri.
  final ImageProvider? background;

  /// Appelé dès la bonne réponse (avant la révélation) : l'étoile est
  /// enregistrée tout de suite, même si l'app est fermée ensuite.
  final void Function(SingleRiddleResult result) onSolved;

  /// Écran intercalé entre la bonne réponse et la révélation (bonus « nom
  /// rouge »), ou null. Le widget appelle `done` quand il a fini.
  final Widget? Function(VoidCallback done)? interlude;

  /// Libellé du bouton de la révélation, calculé au moment de l'afficher.
  final String Function() nextLabel;

  /// Bouton de la révélation : énigme suivante de la zone, ou retour à la carte.
  final VoidCallback onNext;

  /// « Passer, j'y reviendrai » : énigme suivante de la zone (ou retour).
  final VoidCallback onSkip;

  /// Étoile et avancée de la zone pour l'énigme tout juste trouvée, calculées
  /// au moment d'afficher la révélation ; null (ou renvoie null) : rien à montrer.
  final ZoneGain? Function()? gain;

  const SingleRiddleSetup({
    required this.onSolved,
    required this.nextLabel,
    required this.onNext,
    required this.onSkip,
    this.background,
    this.interlude,
    this.gain,
  });
}

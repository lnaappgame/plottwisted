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

  const SingleRiddleSetup({
    required this.onSolved,
    required this.nextLabel,
    required this.onNext,
    required this.onSkip,
    this.background,
    this.interlude,
  });
}

// Répliques de l'écran de fin du mode Soirée : une pour l'équipe gagnante,
// une de consolation pour chaque équipe perdante.
//
// Les listes sont VIDES pour l'instant : Cowork fournit les répliques
// sourcées, qu'on ajoutera ensuite. Aucune réplique n'est inventée. Tant
// qu'une liste est vide, l'écran n'affiche que le titre (« Vous avez
// gagné ! » ou « Perdu… de peu ! »).

import '../soiree/party_content.dart';

class PartyEndQuote {
  /// La réplique, dans sa langue ([lang]).
  final String text;

  /// Film d'où elle vient, et année : obligatoires (comme les nanars).
  final String film;
  final int year;

  /// Où la vérifier (pour la relecture, jamais affiché).
  final String source;

  /// 'fr' ou 'en'.
  final String lang;

  /// Convient aussi au mode Famille (sinon : mode Amis seulement).
  final bool family;

  const PartyEndQuote({
    required this.text,
    required this.film,
    required this.year,
    required this.source,
    required this.lang,
    required this.family,
  });
}

/// Répliques pour l'équipe qui gagne.
const List<PartyEndQuote> kSoireeWinQuotes = [];

/// Répliques de consolation pour les équipes qui perdent.
const List<PartyEndQuote> kSoireeLoseQuotes = [];

/// Réplique de l'équipe [team] : tirage déterministe (graine de la partie,
/// équipe), donc le même sur tous les téléphones. Null si aucune réplique ne
/// convient (liste vide, par exemple).
PartyEndQuote? pickEndQuote(List<PartyEndQuote> quotes,
    {required int seed, required int team, required bool family, required String locale}) {
  final inLang = quotes.where((q) => q.lang == locale && (q.family || !family)).toList();
  final pool = inLang.isNotEmpty ? inLang : quotes.where((q) => q.family || !family).toList();
  if (pool.isEmpty) return null;
  return pool[answerOrder(seed, 'end:$team:${pool.length}', pool.length).first];
}

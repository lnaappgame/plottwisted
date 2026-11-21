// Répliques de l'écran de fin du mode Soirée : une pour l'équipe gagnante,
// une de consolation pour chaque équipe perdante.
//
// Répliques de Cowork (21/11/2026) : 11 de victoire, 11 de défaite, texte VF
// exact recopié de la source. Il manque une réplique de chaque côté (12
// demandées) : Cowork préfère ne pas en ajouter une douteuse. Sans réplique
// pour le public, l'écran n'affiche que le titre.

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
const List<PartyEndQuote> kSoireeWinQuotes = [
  PartyEndQuote(
    text: 'Vers l\'infini et au-delà !',
    film: 'Toy Story',
    year: 1995,
    source: 'https://vl-media.fr/10-repliques-cultes-de-la-saga-toy-story/',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Je suis le maître du monde !',
    film: 'Titanic',
    year: 1997,
    source: 'https://www.allocine.fr/article/fichearticle_gen_carticle=18713443.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Okaaayyy !',
    film: 'Les Visiteurs',
    year: 1993,
    source: 'https://www.allocine.fr/film/fichefilm_gen_cfilm=5241.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'C\'est diiinnngue !',
    film: 'Les Visiteurs',
    year: 1993,
    source: 'https://www.allocine.fr/film/fichefilm_gen_cfilm=5241.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Je suis, mon cher ami, très heureux de te voir.',
    film: 'Astérix et Obélix : Mission Cléopâtre',
    year: 2002,
    source: 'https://divertissements.orange.fr/cinema-series/toutes-les-actus-cinema/depuis-24-ans-cette-reference-placee-par-alain-chabat-dans-asterix-mission-cleopatre-echappe-meme-aux-plus-grands-fans-CNT000002pQLAC.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Vous ne passerez pas !',
    film: 'Le Seigneur des anneaux : La Communauté de l\'anneau',
    year: 2001,
    source: 'https://www.allocine.fr/article/fichearticle_gen_carticle=18695902.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Force et honneur !',
    film: 'Gladiator',
    year: 2000,
    source: 'https://www.citation-celebre.com/citations/85922',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Que la Force soit avec toi !',
    film: 'La Guerre des étoiles',
    year: 1977,
    source: 'https://www.universalis.fr/encyclopedie/la-guerre-des-etoiles/',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'No problemo !',
    film: 'Terminator 2 : Le Jugement dernier',
    year: 1991,
    source: 'https://www.allocine.fr/article/fichearticle_gen_carticle=1000145472.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Aujourd\'hui, j\'ai vu un esclave devenir plus puissant que l\'empereur de Rome.',
    film: 'Gladiator',
    year: 2000,
    source: 'https://www.topito.com/top-repliques-gladiator-film-peplum',
    lang: 'fr',
    family: false,
  ),
  PartyEndQuote(
    text: 'Hasta la vista, baby',
    film: 'Terminator 2 : Le Jugement dernier',
    year: 1991,
    source: 'https://www.allocine.fr/article/fichearticle_gen_carticle=1000145472.html',
    lang: 'fr',
    family: false,
  ),
];

/// Répliques de consolation pour les équipes qui perdent.
const List<PartyEndQuote> kSoireeLoseQuotes = [
  PartyEndQuote(
    text: 'Houston, on a un problème.',
    film: 'Apollo 13',
    year: 1995,
    source: 'https://areq.net/lang/fr/Apollo_13_(film).html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'J\'ai glissé, chef !',
    film: 'Mais où est donc passée la 7e compagnie ?',
    year: 1973,
    source: 'https://www.topito.com/top-replique-culte-7eme-compagnie-j_ai_glisse_chef',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Si j\'aurais su, j\'aurais pas venu.',
    film: 'La Guerre des boutons',
    year: 1962,
    source: 'https://divertissements.orange.fr/cinema-series/toutes-les-actus-cinema/64-ans-apres-on-utilise-encore-cette-replique-culte-du-cinema-entree-dans-le-langage-courant-suite-au-succes-de-son-film-CNT000002rrZL5.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'C\'est pas son jour, dites donc. – C\'est jamais son jour.',
    film: 'La Chèvre',
    year: 1981,
    source: 'https://divertissements.orange.fr/cinema-series/toutes-les-actus-cinema/45-ans-apres-cette-replique-fait-toujours-autant-rire-et-elle-est-parfaitement-dite-par-pierre-richard-CNT000002pyoXW.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Je ne sais pas, j\'m\'enfonce.',
    film: 'La Chèvre',
    year: 1981,
    source: 'https://divertissements.orange.fr/cinema-series/toutes-les-actus-cinema/45-ans-apres-cette-replique-fait-toujours-autant-rire-et-elle-est-parfaitement-dite-par-pierre-richard-CNT000002pyoXW.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Je suis arrivé à un contrôle total. En route.',
    film: 'La Chèvre',
    year: 1981,
    source: 'https://divertissements.orange.fr/cinema-series/toutes-les-actus-cinema/45-ans-apres-cette-replique-fait-toujours-autant-rire-et-elle-est-parfaitement-dite-par-pierre-richard-CNT000002pyoXW.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Moi, je crois pas qu\'il y ait de bonne ou de mauvaise situation !',
    film: 'Astérix et Obélix : Mission Cléopâtre',
    year: 2002,
    source: 'https://www.allocine.fr/article/fichearticle_gen_carticle=1000179576.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Qu\'est-ce que c\'est que ce binnnzzzz !',
    film: 'Les Visiteurs',
    year: 1993,
    source: 'https://www.allocine.fr/film/fichefilm_gen_cfilm=5241.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Je reviendrai.',
    film: 'Terminator',
    year: 1984,
    source: 'https://www.allocine.fr/article/fichearticle_gen_carticle=1000075721.html',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'Bonjour, j\'m\'appelle Dory.',
    film: 'Le Monde de Nemo',
    year: 2003,
    source: 'https://www.citation-celebre.com/film/le-monde-de-nemo',
    lang: 'fr',
    family: true,
  ),
  PartyEndQuote(
    text: 'On sait jamais, sur un malentendu ça peut marcher.',
    film: 'Les Bronzés font du ski',
    year: 1979,
    source: 'https://www.citation-celebre.com/citations/85742',
    lang: 'fr',
    family: false,
  ),
];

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

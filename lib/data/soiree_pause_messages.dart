// Messages affichés pendant la « PAUSE 10 s » de la finale aux dés (mode
// Soirée connecté), sur le ton de l'humour : jamais méchants ni vulgaires.
//
// À COMPLÉTER : les répliques de nanars (films cultes ratés) seront
// ajoutées avec leurs sources, fournies par Cowork. AUCUNE réplique ne doit
// être inventée ni reformulée : texte exact, film et année vérifiés.
//
// Pour ajouter un message, copier une ligne et remplir :
// - fr, en : le texte (« {team} » est remplacé par le nom de l'équipe qui a
//   mis pause) ;
// - kind : PauseMessageKind.humour ou PauseMessageKind.replique ;
// - audience : PauseAudience.others (équipes qui ne voient plus les
//   lettres) ou PauseAudience.mine (l'équipe qui a mis pause) ;
// - family : true si le message convient aussi en mode Famille (sinon, mode
//   Amis seulement) ;
// - pour une réplique : film (titre FR), filmEn (titre US) et year, affichés
//   en petit sous la citation, et source (où la vérifier).
//
// Exemple de réplique (modèle, à remplacer par une vraie citation sourcée) :
//   PauseMessage(
//     fr: '…', en: '…',
//     kind: PauseMessageKind.replique, audience: PauseAudience.others,
//     family: false, film: '…', filmEn: '…', year: 1900, source: '…',
//   ),

/// Humour maison, ou réplique de film.
enum PauseMessageKind { humour, replique }

/// À qui s'adresse le message.
enum PauseAudience {
  /// Les équipes qui ne voient plus les lettres.
  others,

  /// L'équipe qui a mis pause.
  mine,
}

class PauseMessage {
  final String fr;
  final String en;
  final PauseMessageKind kind;
  final PauseAudience audience;

  /// Convient aussi au mode Famille (sinon : mode Amis seulement).
  final bool family;

  /// Réplique : titre du film (FR et US) et année, affichés sous la citation.
  final String? film;
  final String? filmEn;
  final int? year;

  /// Réplique : où la vérifier (pour la relecture, jamais affiché).
  final String? source;

  const PauseMessage({
    required this.fr,
    required this.en,
    required this.kind,
    required this.audience,
    required this.family,
    this.film,
    this.filmEn,
    this.year,
    this.source,
  });

  bool get isQuote => kind == PauseMessageKind.replique;

  /// Le texte dans la langue [locale], avec le nom de l'équipe qui a mis
  /// pause.
  String text(String locale, {required String team}) => (locale == 'en' ? en : fr).replaceAll('{team}', team);

  /// Sous une réplique : « Film (année) ».
  String? credit(String locale) {
    if (!isQuote || film == null) return null;
    final title = locale == 'en' && (filmEn ?? '').isNotEmpty ? filmEn! : film!;
    return year == null ? title : '$title ($year)';
  }
}

const _h = PauseMessageKind.humour;
const _others = PauseAudience.others;
const _mine = PauseAudience.mine;

const List<PauseMessage> kPauseMessages = [
  // ─── Chez les équipes qui ne voient plus les lettres ───
  PauseMessage(fr: 'Alors, on stresse ?', en: 'Feeling the pressure?', kind: _h, audience: _others, family: true),
  PauseMessage(
      fr: 'S\'ils trouvent maintenant, tout est perdu…',
      en: 'If they get it now, it\'s all over…',
      kind: _h,
      audience: _others,
      family: true),
  PauseMessage(fr: 'Respirez. Ou pas.', en: 'Breathe. Or don\'t.', kind: _h, audience: _others, family: true),
  PauseMessage(
      fr: 'Vous aviez bien regardé les lettres, hein ?',
      en: 'You did look at those letters, right?',
      kind: _h,
      audience: _others,
      family: true),
  PauseMessage(
      fr: 'C\'est le moment de prier le dieu du cinéma.',
      en: 'Time to pray to the movie gods.',
      kind: _h,
      audience: _others,
      family: true),
  PauseMessage(
      fr: 'Suspense signé {team}…', en: 'Suspense brought to you by {team}…', kind: _h, audience: _others, family: true),
  PauseMessage(
      fr: 'Mémoire de poisson rouge, ça vous parle ?', en: 'Goldfish memory, anyone?', kind: _h, audience: _others, family: true),
  PauseMessage(
      fr: '10 secondes pour vous souvenir. Bonne chance.',
      en: '10 seconds to remember. Good luck.',
      kind: _h,
      audience: _others,
      family: true),
  PauseMessage(
      fr: 'Fermez les yeux et visualisez l\'affiche.',
      en: 'Close your eyes and picture the poster.',
      kind: _h,
      audience: _others,
      family: true),
  PauseMessage(
      fr: 'Le pop-corn ne vous aidera pas cette fois.',
      en: 'The popcorn won\'t help you this time.',
      kind: _h,
      audience: _others,
      family: true),
  PauseMessage(
      fr: 'Ils ne trouveront jamais… hein ?', en: 'They\'ll never find it… right?', kind: _h, audience: _others, family: true),
  PauseMessage(
      fr: 'Ils vont trouver. Ils vont trouver…',
      en: 'They\'re going to find it. They\'re going to find it…',
      kind: _h,
      audience: _others,
      family: true),

  // ─── Chez l'équipe qui a mis pause ───
  PauseMessage(
      fr: 'Les autres sont dans le noir. À vous de jouer !',
      en: 'The others are in the dark. Your move!',
      kind: _h,
      audience: _mine,
      family: true),
  PauseMessage(
      fr: 'Pression maximale… sur les autres.', en: 'Maximum pressure… on everyone else.', kind: _h, audience: _mine, family: true),
  PauseMessage(
      fr: 'Silence, on réfléchit. Eux, ils transpirent.',
      en: 'Quiet, you\'re thinking. They\'re sweating.',
      kind: _h,
      audience: _mine,
      family: true),
  PauseMessage(
      fr: 'Profitez-en : vous êtes les seuls à voir les lettres.',
      en: 'Make it count: you\'re the only ones who can see the letters.',
      kind: _h,
      audience: _mine,
      family: true),
  PauseMessage(fr: 'Ils trouveront jamais…', en: 'They\'ll never find it…', kind: _h, audience: _mine, family: true),
  PauseMessage(fr: 'Tranquilles.', en: 'Chill.', kind: _h, audience: _mine, family: true),
  PauseMessage(
      fr: 'On a tout notre temps.', en: 'We\'ve got all the time in the world.', kind: _h, audience: _mine, family: true),
];

/// Le message de la pause pour un téléphone : tiré parmi ceux qui
/// conviennent ([audience], mode Famille ou Amis), de façon stable pendant
/// toute la pause ([seed] : début de la pause et équipe du téléphone).
PauseMessage pickPauseMessage({
  required PauseAudience audience,
  required bool family,
  required int seed,
  List<PauseMessage> pool = kPauseMessages,
}) {
  final candidates = [for (final m in pool) if (m.audience == audience && (m.family || !family)) m];
  final list = candidates.isEmpty ? [for (final m in pool) if (m.audience == audience) m] : candidates;
  return list[seed.abs() % list.length];
}

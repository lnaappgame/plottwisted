// Messages affichés pendant la « PAUSE 10 s » de la finale aux dés (mode
// Soirée connecté), sur le ton de l'humour : jamais méchants ni vulgaires.
//
// Les répliques de nanars (films cultes ratés) viennent de Cowork, avec leurs
// sources. AUCUNE réplique ne doit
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

  // ─── Répliques de nanars (doublage français), sourcées par Cowork (Nanarland / AlloCiné) ───
  // Texte exact, fautes et « euh » compris. En famille : les 12 marquées « famille ».
  // R-01
  PauseMessage(
      fr: 'Mona vous êtes bath',
      en: 'Mona, you\'re a brick',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Doc Savage arrive',
      filmEn: 'Doc Savage: The Man of Bronze',
      year: 1974,
      source: 'https://www.nanarland.com/chroniques/nanars-epiques/aventures/doc-savage-arrive.html'),
  // R-02
  PauseMessage(
      fr: 'Oh ! un hélicoptère de gredins !',
      en: 'Oh! A helicopter full of scoundrels!',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Piège mortel à Hawaï',
      filmEn: 'Hard Ticket to Hawaii',
      year: 1987,
      source: 'https://www.nanarland.com/chroniques/nanars-d-action/pur-et-dur/piege-mortel-a-hawai.html'),
  // R-03
  PauseMessage(
      fr: 'Tiens ! prends ça, vilain !',
      en: 'Here! Take that, you naughty man!',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Piège mortel à Hawaï',
      filmEn: 'Hard Ticket to Hawaii',
      year: 1987,
      source: 'https://www.nanarland.com/chroniques/nanars-d-action/pur-et-dur/piege-mortel-a-hawai.html'),
  // R-04
  PauseMessage(
      fr: 'Qu\'est-ce que je vous sers ? – Euh… Une paire de cafés !',
      en: 'What can I get you? – Uh… A pair of coffees!',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Piège mortel à Hawaï',
      filmEn: 'Hard Ticket to Hawaii',
      year: 1987,
      source: 'https://www.nanarland.com/chroniques/nanars-d-action/pur-et-dur/piege-mortel-a-hawai.html'),
  // R-05
  PauseMessage(
      fr: 'Mais que vont dire nos enfants, si leur père a une tête pareille ?',
      en: 'What will our children say if their father has a head like that?',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Blood Freak',
      filmEn: 'Blood Freak',
      year: 1972,
      source: 'https://www.nanarland.com/chroniques/nanars-monstrueux/epouvante/blood-freak.html'),
  // R-06
  PauseMessage(
      fr: 'C\'est pas tant son apparence… c\'est sa tête !',
      en: 'It\'s not so much his looks… it\'s his head!',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Blood Freak',
      filmEn: 'Blood Freak',
      year: 1972,
      source: 'https://www.nanarland.com/chroniques/nanars-monstrueux/epouvante/blood-freak.html'),
  // R-07
  PauseMessage(
      fr: 'Et… et s\'ils ressemblent à leur père ??',
      en: 'And… and what if they look like their father??',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Blood Freak',
      filmEn: 'Blood Freak',
      year: 1972,
      source: 'https://www.nanarland.com/chroniques/nanars-monstrueux/epouvante/blood-freak.html'),
  // R-08
  PauseMessage(
      fr: 'J\'ai bien fait de prendre ma crème solaire, moi.',
      en: 'Good thing I brought my sunscreen.',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Air Strike',
      filmEn: 'Air Strike',
      year: 2002,
      source: 'https://www.nanarland.com/chroniques/nanars-d-action/guerre/air-strike.html'),
  // R-09
  PauseMessage(
      fr: 'Alors ça, c\'est un bon tir ! – Je suis 100 % d\'accord !',
      en: 'Now that\'s a good shot! – I agree 100%!',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Air Strike',
      filmEn: 'Air Strike',
      year: 2002,
      source: 'https://www.nanarland.com/chroniques/nanars-d-action/guerre/air-strike.html'),
  // R-10
  PauseMessage(
      fr: 'On se croirait au tir aux pigeons !',
      en: 'It\'s like a pigeon shoot!',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: false,
      film: 'Air Strike',
      filmEn: 'Air Strike',
      year: 2002,
      source: 'https://www.nanarland.com/chroniques/nanars-d-action/guerre/air-strike.html'),
  // R-11
  PauseMessage(
      fr: 'oulala, ça mouille',
      en: 'Oh dear, it\'s wet',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Eaux sauvages',
      filmEn: 'Savage Water',
      year: 1978,
      source: 'https://www.nanarland.com/chroniques/nanars-monstrueux/slasher/eaux-sauvages.html'),
  // R-12
  PauseMessage(
      fr: 'Whaou j\'en ai pris plein la poire',
      en: 'Whoa, I got it right in the face',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Eaux sauvages',
      filmEn: 'Savage Water',
      year: 1978,
      source: 'https://www.nanarland.com/chroniques/nanars-monstrueux/slasher/eaux-sauvages.html'),
  // R-13
  PauseMessage(
      fr: 'Vous sentez l\'ambiance dans l\'atmosphère ?',
      en: 'Can you feel the ambiance in the atmosphere?',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: true,
      film: 'Dumbbells',
      filmEn: 'Dumbbells',
      year: 2014,
      source: 'https://www.nanarland.com/chroniques/comedies-nanardes/teenage-comedies/dumbbells.html'),
  // R-14
  PauseMessage(
      fr: 'Elles-euh m\'inspirééé... elles-euh m\'aimééééééé',
      en: 'They-uh inspired meee… they-uh loved meeeee',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: false,
      film: 'Jaguar Force',
      filmEn: 'Jaguar Force Thunderbolt',
      year: 1981,
      source: 'https://www.nanarland.com/chroniques/nanars-a-main-armee/crimes-et-delits/jaguar-force.html'),
  // R-15
  PauseMessage(
      fr: 'Je mets les pieds où je veux, Littlejohn, et c\'est souvent dans la gueule !',
      en: 'I put my feet wherever I want, Littlejohn, and it\'s often in your face!',
      kind: PauseMessageKind.replique,
      audience: _others,
      family: false,
      film: 'Braddock : Portés disparus III',
      filmEn: 'Braddock: Missing in Action III',
      year: 1988,
      source: 'https://www.allocine.fr/article/fichearticle_gen_carticle=1000122411.html'),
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

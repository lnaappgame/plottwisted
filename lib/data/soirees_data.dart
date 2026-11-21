// ignore_for_file: prefer_const_constructors
// Les 3 soirées et la soirée de Noël du mode Soirée (phase 3).
//
// - Manche 1 : pitchs de la base de PT (puzzles_data.dart), désignés par
//   monde et titre. Mode Famille : monde 24 (animation) et autres films tous
//   publics, vrais noms. Mode Amis : mondes 31 à 35, un nom rouge avec le
//   film d'où il vient (bonus +1). Chaque soirée a 10 pitchs par public,
//   de quoi jouer à 4 équipes (2 × 4 + 2 = 10).
// - Manche 2 et 3 : contenu sourcé de Cowork (soiree_banks_data.dart), 10
//   questions et 5 thèmes par soirée.
// - Finale aux dés : une énigme de la base de PT (énigmes de la semaine) par
//   public ; Noël : NF-1 et NF-2 de Cowork. Finale « Double twist » (un seul
//   téléphone) : pitchs piégés des mondes 31 à 35.
// - Aucune question ne se répète d'une soirée à l'autre (un test le vérifie).
//
// Les étiquettes « famille » des pitchs sont le choix de PT (dessins animés
// et films tous publics) : à relire par Damien.

import '../soiree/party_content.dart';
import 'soiree_banks_data.dart';
import 'soiree_data.dart';

/// Pour les tests (et un déverrouillage manuel de PT prime) : tout est
/// débloqué, Noël compris.
bool kSoireeUnlockAll = false;

/// Les soirées proposées, dans l'ordre du choix.
final List<SoireeContent> kSoirees = [_soiree1, _soiree2, _soiree3, _noel];

/// La soirée d'identifiant [id] (champ `content` du salon) ; la soirée
/// d'essai pour les anciens salons ; null si l'id est inconnu.
SoireeContent? soireeById(String id) {
  if (id == kSoireeEssai.id || id == 'essai') return kSoireeEssai;
  for (final s in kSoirees) {
    if (s.id == id) return s;
  }
  return null;
}

/// Soirée à jouer pour l'id d'un salon : jamais null (première soirée si
/// l'id est inconnu).
SoireeContent soireeForRoom(String id) => soireeById(id) ?? kSoirees.first;

/// La soirée est-elle jouable à la date locale [now] ?
bool isSoireeUnlocked(SoireeContent s, {DateTime? now}) => kSoireeUnlockAll || !s.isLocked(now ?? DateTime.now());

List<ChoiceQuestion> _choices(List<ChoiceQuestion> bank, List<int> numbers) =>
    [for (final n in numbers) bank.firstWhere((c) => c.id == 'm2-${n.toString().padLeft(2, '0')}')];

List<PingPongTheme> _themes(List<int> numbers) =>
    [for (final n in numbers) kThemeBank.firstWhere((t) => t.id == 'm3-${n.toString().padLeft(2, '0')}')];

final SoireeContent _soiree1 = SoireeContent(
  id: 'soiree-1',
  title: 'Soirée 1 : Avant-première',
  titleUs: 'Evening 1: Premiere',
  blurb: 'Pitchs, titres traduits de travers et ping-pong de films, en famille ou entre amis.',
  blurbUs: 'Pitches, mangled translated titles and movie ping-pong, with family or friends.',
  pitches: [
    // Famille
    PitchRef(24, 'TOY STORY', family: true),
    PitchRef(24, 'LA REINE DES NEIGES', family: true),
    PitchRef(24, 'ZOOTOPIE', family: true),
    PitchRef(24, 'LE ROI LION', family: true),
    PitchRef(7, 'HARRY POTTER', family: true),
    PitchRef(27, 'JUMANJI', family: true),
    PitchRef(2, 'IRON MAN', family: true),
    PitchRef(12, 'LA NUIT AU MUSÉE', family: true),
    PitchRef(22, 'LE MAGICIEN D\'OZ', family: true),
    PitchRef(27, 'LES GOONIES', family: true),
    // Amis
    PitchRef(31, 'LÉON', family: false),
    PitchRef(32, 'FORREST GUMP', family: false),
    PitchRef(33, 'KILL BILL', family: false),
    PitchRef(35, 'TOP GUN : MAVERICK', family: false),
    PitchRef(32, 'GHOST', family: false),
    PitchRef(33, 'MISERY', family: false),
    PitchRef(35, 'FREE GUY', family: false),
    PitchRef(32, 'LE DIABLE S\'HABILLE EN PRADA', family: false),
    PitchRef(33, 'DUNE', family: false),
    PitchRef(31, 'GILBERT GRAPE', family: false),
  ],
  choices: _choices(kChoiceBank, [2, 3, 6, 12, 16, 1, 5, 13, 19, 26]),
  themes: _themes([1, 2, 4, 5, 9]),
  finals: [
    PitchRef(31, 'E.T.', family: true),
    PitchRef(31, 'HUGO CABRET', family: true),
    PitchRef(34, 'HOT FUZZ', family: false),
    PitchRef(34, 'STARSKY ET HUTCH', family: false),
    PitchRef(34, 'MURDER MYSTERY', family: false),
  ],
  extraThemes: kThemeBank,
  finalEnigmas: [
    FinalEnigma.base('JACK SPARROW', family: true),
    FinalEnigma.base('JENNIFER LAWRENCE', family: true),
    FinalEnigma.base('MORGAN FREEMAN', family: true),
    FinalEnigma.base('JOHNNY DEPP', family: true),
    FinalEnigma.base('LES DENTS DE LA MER', family: false),
    FinalEnigma.base('LE TERMINATOR', family: false),
    FinalEnigma.base('ROCKY', family: false),
    FinalEnigma.base('CHARLIZE THERON', family: false),
  ],
);

final SoireeContent _soiree2 = SoireeContent(
  id: 'soiree-2',
  title: 'Soirée 2 : Salle comble',
  titleUs: 'Evening 2: Packed house',
  blurb: 'Pitchs, titres traduits de travers et ping-pong de films, en famille ou entre amis.',
  blurbUs: 'Pitches, mangled translated titles and movie ping-pong, with family or friends.',
  pitches: [
    // Famille
    PitchRef(24, 'RATATOUILLE', family: true),
    PitchRef(24, 'KUNG FU PANDA', family: true),
    PitchRef(24, 'MONSTRES ET CIE', family: true),
    PitchRef(7, 'LE MONDE DE NARNIA', family: true),
    PitchRef(22, 'CHARLIE ET LA CHOCOLATERIE', family: true),
    PitchRef(27, 'LE MASQUE DE ZORRO', family: true),
    PitchRef(2, 'BLACK PANTHER', family: true),
    PitchRef(12, 'MADAME DOUBTFIRE', family: true),
    PitchRef(7, 'LES ANIMAUX FANTASTIQUES', family: true),
    PitchRef(22, 'HOOK', family: true),
    // Amis
    PitchRef(31, 'ENTRETIEN AVEC UN VAMPIRE', family: false),
    PitchRef(32, 'LE GRAND BLEU', family: false),
    PitchRef(33, 'CASINO ROYALE', family: false),
    PitchRef(35, 'OPPENHEIMER', family: false),
    PitchRef(32, 'SPEED', family: false),
    PitchRef(33, 'VOLTE/FACE', family: false),
    PitchRef(35, 'BULLET TRAIN', family: false),
    PitchRef(32, 'MAMMA MIA !', family: false),
    PitchRef(32, 'SISTER ACT', family: false),
    PitchRef(31, 'PANIC ROOM', family: false),
  ],
  choices: _choices(kChoiceBank, [4, 8, 10, 17, 22, 7, 9, 14, 20, 27]),
  themes: _themes([3, 6, 7, 11, 12]),
  finals: [
    PitchRef(35, 'WONKA', family: true),
    PitchRef(35, 'AVATAR : LA VOIE DE L\'EAU', family: true),
    PitchRef(34, 'LA GUERRE DES ROSE', family: false),
    PitchRef(34, 'DOGMA', family: false),
    PitchRef(34, 'FAMILLE RECOMPOSÉE', family: false),
  ],
  extraThemes: kThemeBank,
  finalEnigmas: [
    FinalEnigma.base('BARBIE', family: true),
    FinalEnigma.base('NATALIE PORTMAN', family: true),
    FinalEnigma.base('CHRIS HEMSWORTH', family: true),
    FinalEnigma.base('LEONARDO DICAPRIO', family: true),
    FinalEnigma.base('APOCALYPSE NOW', family: false),
    FinalEnigma.base('LE PARRAIN', family: false),
    FinalEnigma.base('JASON VOORHEES', family: false),
    FinalEnigma.base('ANA DE ARMAS', family: false),
  ],
);

final SoireeContent _soiree3 = SoireeContent(
  id: 'soiree-3',
  title: 'Soirée 3 : Clap de fin',
  titleUs: 'Evening 3: Final cut',
  blurb: 'Pitchs, titres traduits de travers et ping-pong de films, en famille ou entre amis.',
  blurbUs: 'Pitches, mangled translated titles and movie ping-pong, with family or friends.',
  pitches: [
    // Famille
    PitchRef(24, 'SHREK', family: true),
    PitchRef(24, 'LES INDESTRUCTIBLES', family: true),
    PitchRef(24, 'MOI, MOCHE ET MÉCHANT', family: true),
    PitchRef(7, 'LE SEIGNEUR DES ANNEAUX', family: true),
    PitchRef(22, 'LA BELLE ET LA BÊTE', family: true),
    PitchRef(27, 'VOYAGE AU CENTRE DE LA TERRE', family: true),
    PitchRef(2, 'AVENGERS', family: true),
    PitchRef(12, 'MEN IN BLACK', family: true),
    PitchRef(22, 'MALÉFIQUE', family: true),
    PitchRef(22, 'STARDUST', family: true),
    // Amis
    PitchRef(31, 'L\'EMPIRE DU SOLEIL', family: false),
    PitchRef(32, 'LE CINQUIÈME ÉLÉMENT', family: false),
    PitchRef(33, 'BATMAN', family: false),
    PitchRef(33, 'AVENGERS : INFINITY WAR', family: false),
    PitchRef(33, 'ROBIN DES BOIS, PRINCE DES VOLEURS', family: false),
    PitchRef(32, 'LA LA LAND', family: false),
    PitchRef(35, 'EVERYTHING EVERYWHERE ALL AT ONCE', family: false),
    PitchRef(35, 'NAPOLÉON', family: false),
    PitchRef(35, 'DEADPOOL & WOLVERINE', family: false),
    PitchRef(34, 'ENTRE DEUX RIVES', family: false),
  ],
  choices: _choices(kChoiceBank, [11, 18, 23, 24, 25, 29, 15, 21, 28, 30]),
  themes: _themes([8, 10, 13, 14, 15]),
  finals: [
    PitchRef(31, 'LA FAMILLE ADDAMS', family: true),
    PitchRef(34, 'JUST MARRIED (OU PRESQUE)', family: false),
    PitchRef(34, 'VOUS AVEZ UN MESS@GE', family: false),
    PitchRef(34, 'LES NOCES REBELLES', family: false),
  ],
  extraThemes: kThemeBank,
  // Le MJ choisit parmi 4 énigmes de la semaine par public (160 à 200
  // caractères), propres à la soirée.
  finalEnigmas: [
    FinalEnigma.base('KATNISS EVERDEEN', family: true),
    FinalEnigma.base('THANOS', family: true),
    FinalEnigma.base('SAMUEL L. JACKSON', family: true),
    FinalEnigma.base('NICOLE KIDMAN', family: true),
    FinalEnigma.base('SUEURS FROIDES', family: false),
    FinalEnigma.base('LE PROTECTEUR', family: false),
    FinalEnigma.base('CHRISTIAN BALE', family: false),
    FinalEnigma.base('FLORENCE PUGH', family: false),
  ],
);

final SoireeContent _noel = SoireeContent(
  id: 'noel',
  title: 'Soirée de Noël',
  titleUs: 'Christmas evening',
  blurb: 'Films de Noël pour toute la famille.',
  blurbUs: 'Christmas movies for the whole family.',
  unlockAt: DateTime(2026, 12, 18),
  unlockLabel: 'le 18 décembre',
  unlockLabelUs: 'on December 18',
  pitches: [
    PitchRef(27, 'LE TOUR DU MONDE EN 80 JOURS', family: true),
    PitchRef(27, 'BENJAMIN GATES', family: true),
    PitchRef(27, 'LA MOMIE', family: true),
    PitchRef(2, 'CAPTAIN AMERICA', family: true),
    PitchRef(2, 'WONDER WOMAN', family: true),
    PitchRef(2, 'AQUAMAN', family: true),
    PitchRef(2, 'DOCTOR STRANGE', family: true),
    PitchRef(12, 'THE MASK', family: true),
    PitchRef(27, 'INDIANA JONES', family: true),
    PitchRef(22, 'EDWARD AUX MAINS D\'ARGENT', family: true),
  ],
  choices: kChoiceBankNoel,
  themes: kThemeBankNoel,
  finals: [
    PitchRef(33, 'LES 101 DALMATIENS', family: true),
    PitchRef(33, 'LES GARDIENS DE LA GALAXIE', family: true),
    PitchRef(31, 'ENOLA HOLMES', family: true),
  ],
  finalEnigmas: [
    FinalEnigma.text(
      id: 'nf-1',
      answer: "MAMAN, J'AI RATÉ L'AVION !",
      text: 'Sa famille s\'envole pour Paris fêter Noël et l\'oublie à la maison. À 8 ans, il défend seul la maison contre deux cambrioleurs, le soir du réveillon.',
      source: 'https://fr.wikipedia.org/wiki/Maman,_j%27ai_rat%C3%A9_l%27avion_!',
    ),
    FinalEnigma.text(
      id: 'nf-2',
      answer: 'LE GRINCH',
      text: 'Il vit dans une grotte au-dessus de Chouville. Déguisé en Père Noël, avec son chien déguisé en renne, il vole les cadeaux de tout le village. Une petite fille de six ans l\'invite pourtant à la fête du village.',
      source: 'https://fr.wikipedia.org/wiki/Le_Grinch_(film,_2000)',
    ),
  ],
);

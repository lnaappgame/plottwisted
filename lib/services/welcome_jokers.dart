import '../models/joker.dart';

/// Les jokers de bienvenue d'un joueur NEUF (2.2.0, « premier quart d'heure ») : crédités une seule fois, à la fin du
/// tutoriel du premier lancement (voir GameState). Jamais pour un joueur qui reprend une partie ou vient de la
/// 1.0.x : il a déjà reçu les siens, et son premier lancement allégé n'a pas lieu.
///
/// Le nombre de chaque joker est réglable à distance (Remote Config : voir RemoteFlags.welcomeJokersReveal et
/// ses voisines). Valeur embarquée : 1 Révéler, 1 Éliminer, 1 Personnage. Lue de façon tolérante : un nombre absent,
/// négatif ou démesuré ne donne jamais plus de [maxEach] ni moins de 0. Règle du studio : une 1re session lit les
/// valeurs du binaire tant que Firebase n'a rien activé ; une lecture déjà reçue (ou arrivée avant la fin du
/// tutoriel) fait foi.
class WelcomeJokers {
  final int reveal;
  final int eliminate;
  final int character;
  const WelcomeJokers({this.reveal = 1, this.eliminate = 1, this.character = 1});

  /// Valeur embarquée : 1 de chaque.
  static const embedded = WelcomeJokers();

  /// Plafond par joker : une valeur distante absurde (faute de frappe) ne vide pas l'économie du jeu.
  static const int maxEach = 5;

  /// Les valeurs en vigueur (embarquées, puis celles de Remote Config une fois lues). Modifiées par remote_flags.dart.
  static WelcomeJokers current = embedded;

  /// Lecture tolérante de trois nombres venus de l'extérieur.
  factory WelcomeJokers.tolerant(int reveal, int eliminate, int character) =>
      WelcomeJokers(reveal: _clamp(reveal), eliminate: _clamp(eliminate), character: _clamp(character));

  static int _clamp(int v) => v < 0 ? 0 : (v > maxEach ? maxEach : v);

  int get total => reveal + eliminate + character;
  bool get isEmpty => total <= 0;

  /// Les jokers offerts avec leur nombre, dans l'ordre Révéler, Éliminer, Personnage (ceux à 0 sont omis).
  List<(JokerKind, int)> get entries => [
        if (reveal > 0) (JokerKind.reveal, reveal),
        if (eliminate > 0) (JokerKind.eliminate, eliminate),
        if (character > 0) (JokerKind.character, character),
      ];

  @override
  bool operator ==(Object other) =>
      other is WelcomeJokers && other.reveal == reveal && other.eliminate == eliminate && other.character == character;

  @override
  int get hashCode => Object.hash(reveal, eliminate, character);
}

/// Configuration d'une partie du mode Soirée : public (Famille ou Amis),
/// joueurs, équipes et maître du jeu.
library;

/// Entrée « 🎉 Mode Soirée » de l'accueil. Allumée sur la branche `soiree`
/// pour le test web ; à remettre à false avant toute version des stores qui
/// ne doit pas encore contenir le mode (sortie prévue en 1.0.17).
const bool kSoireeModeEnabled = true;

/// Famille : plus de dessins animés et de films récents, vrais noms dans les
/// manches 1 à 3. Amis : noms piégés dès la manche 1.
enum PartyMode { family, friends }

/// Maître du jeu (MJ) : un joueur dédié, hors équipe, ou un rôle qui tourne
/// entre les équipes.
enum GmMode { dedicated, rotating }

/// Un seul téléphone posé entre les équipes (phase 1), ou chacun sur son
/// téléphone dans un salon en ligne (phase 2). Nom envoyé tel quel dans
/// l'évènement `party_start` (paramètre `mode`).
enum PartyLink { single, connected }

/// Finale aux dés (mode connecté) ou « Double twist » (un seul téléphone).
enum FinaleKind { doubleTwist, dice }

enum PartyConfigError { teamCount, tooFewPlayers, tooManyPlayers, emptyTeamName }

class PartyTeam {
  final String name;

  /// Index de la couleur de l'équipe (rouge, bleu, vert, jaune), voir
  /// l'écran du mode Soirée.
  final int color;

  const PartyTeam(this.name, this.color);

  PartyTeam copyWith({String? name, int? color}) => PartyTeam(name ?? this.name, color ?? this.color);

  Map<String, Object?> toJson() => {'name': name, 'color': color};

  factory PartyTeam.fromJson(Map<String, Object?> json) =>
      PartyTeam(json['name'] as String, (json['color'] as num).toInt());
}

class PartyConfig {
  static const int minTeams = 2;
  static const int maxTeams = 4;
  static const int minPlayers = 2;
  static const int maxPlayers = 30;

  final PartyMode mode;
  final PartyLink link;

  /// Nombre total de joueurs, MJ dédié compris.
  final int players;
  final List<PartyTeam> teams;
  final GmMode gm;

  /// Graine du tirage des questions et de l'ordre des lettres de la finale
  /// aux dés : la même pour tous les téléphones d'un salon (phase 2).
  final int seed;

  /// Langue du contenu ('fr' ou 'en').
  final String locale;

  const PartyConfig({
    required this.mode,
    required this.players,
    required this.teams,
    required this.gm,
    required this.seed,
    this.link = PartyLink.single,
    this.locale = 'fr',
  });

  bool get family => mode == PartyMode.family;
  int get teamCount => teams.length;
  bool get hasDedicatedGm => gm == GmMode.dedicated;

  /// Joueurs répartis dans les équipes (le MJ dédié n'est dans aucune).
  int get playersInTeams => players - (hasDedicatedGm ? 1 : 0);

  /// La finale aux dés exige le mode connecté ; sur un seul téléphone, on
  /// joue la finale « Double twist ».
  FinaleKind get finale => link == PartyLink.connected ? FinaleKind.dice : FinaleKind.doubleTwist;

  /// Nombre de joueurs impair, et assez nombreux pour qu'il reste au moins
  /// [teamCount] joueurs (donc 2 équipes d'au moins 1 joueur) une fois le MJ
  /// retiré : on propose qu'un joueur soit MJ dédié. Jamais à moins de 3.
  static bool offersDedicatedGm(int players, {int teamCount = minTeams}) =>
      players.isOdd && players >= teamCount + 1;

  /// Joueurs nécessaires : au moins un par équipe, plus le MJ dédié.
  static int minPlayersFor(int teamCount, GmMode gm) {
    final needed = teamCount + (gm == GmMode.dedicated ? 1 : 0);
    return needed < minPlayers ? minPlayers : needed;
  }

  PartyConfigError? get error {
    if (teamCount < minTeams || teamCount > maxTeams) return PartyConfigError.teamCount;
    if (players > maxPlayers) return PartyConfigError.tooManyPlayers;
    if (players < minPlayersFor(teamCount, gm)) return PartyConfigError.tooFewPlayers;
    if (teams.any((t) => t.name.trim().isEmpty)) return PartyConfigError.emptyTeamName;
    return null;
  }

  bool get isValid => error == null;

  /// Même configuration, nouveau tirage : la revanche.
  PartyConfig rematch(int newSeed) =>
      PartyConfig(mode: mode, players: players, teams: teams, gm: gm, seed: newSeed, link: link, locale: locale);

  Map<String, Object?> toJson() => {
        'mode': mode.name,
        'link': link.name,
        'players': players,
        'teams': [for (final t in teams) t.toJson()],
        'gm': gm.name,
        'seed': seed,
        'locale': locale,
      };

  factory PartyConfig.fromJson(Map<String, Object?> json) => PartyConfig(
        mode: PartyMode.values.byName(json['mode'] as String),
        link: PartyLink.values.byName(json['link'] as String),
        players: (json['players'] as num).toInt(),
        teams: [for (final t in json['teams'] as List) PartyTeam.fromJson((t as Map).cast<String, Object?>())],
        gm: GmMode.values.byName(json['gm'] as String),
        seed: (json['seed'] as num).toInt(),
        locale: json['locale'] as String? ?? 'fr',
      );
}

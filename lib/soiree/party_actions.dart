/// Les actions d'une partie du mode Soirée : tout ce qu'un joueur, une
/// équipe ou le maître du jeu peut faire.
///
/// Le moteur ne change d'état qu'en appliquant ces actions, reçues de la
/// couche transport (voir party_transport.dart). Chacune porte l'horodatage
/// de l'horloge commune au moment où elle a été émise, et se convertit en
/// JSON pour voyager dans le salon en ligne de la phase 2.
library;

sealed class PartyAction {
  /// Horodatage sur l'horloge commune (voir PartyClock).
  final int atMs;

  /// Appareil ou joueur émetteur. « local » sur un seul téléphone ; en
  /// phase 2, l'identifiant anonyme Firebase, pour que les règles du salon
  /// vérifient par exemple que seul le MJ valide.
  final String by;

  const PartyAction(this.atMs, {this.by = 'local'});

  String get type;
  Map<String, Object?> get fields => const {};

  Map<String, Object?> toJson() => {'type': type, 'at': atMs, 'by': by, ...fields};

  static PartyAction fromJson(Map<String, Object?> json) {
    final at = (json['at'] as num).toInt();
    final by = json['by'] as String? ?? 'local';
    int i(String k) => (json[k] as num).toInt();
    return switch (json['type']) {
      'startParty' => StartPartyAction(at, by: by),
      'startRound' => StartRoundAction(at, by: by),
      'next' => NextAction(at, by: by),
      'buzz' => BuzzAction(at, i('team'), by: by),
      'judge' => JudgeAction(at, correct: json['correct'] as bool, bonus: json['bonus'] as bool? ?? false, by: by),
      'skip' => SkipAction(at, by: by),
      'gmReady' => GmReadyAction(at, by: by),
      'choose' => ChooseAction(at, i('team'), i('choice'), by: by),
      'timeout' => TurnTimeoutAction(at, i('team'), by: by),
      'roll' => RollDiceAction(at, i('team'), i('d1'), i('d2'), by: by),
      'propose' => ProposeTitleAction(at, i('team'), json['text'] as String, by: by),
      'pause' => PauseAction(at, i('team'), by: by),
      'hold' => HoldAction(at, on: json['correct'] as bool, by: by),
      'adjust' => AdjustAction(at, i('team'), i('delta'), by: by),
      'endRound' => EndRoundAction(at, by: by),
      'adDone' => AdDoneAction(at, i('team'), by: by),
      final other => throw FormatException('Action inconnue : $other'),
    };
  }
}

/// Fin de la configuration (ou du salon) : la partie commence.
class StartPartyAction extends PartyAction {
  const StartPartyAction(super.atMs, {super.by});
  @override
  String get type => 'startParty';
}

/// Fin du carton d'annonce : la manche en cours commence.
class StartRoundAction extends PartyAction {
  const StartRoundAction(super.atMs, {super.by});
  @override
  String get type => 'startRound';
}

/// Question (ou thème) suivante, une fois la précédente résolue.
class NextAction extends PartyAction {
  const NextAction(super.atMs, {super.by});
  @override
  String get type => 'next';
}

/// Une équipe buzze (manche 1, finale « Double twist »).
class BuzzAction extends PartyAction {
  final int team;
  const BuzzAction(super.atMs, this.team, {super.by});
  @override
  String get type => 'buzz';
  @override
  Map<String, Object?> get fields => {'team': team};
}

/// Validation ✓ ou ✗ de la réponse donnée à voix haute, par le MJ ou par
/// une autre équipe. [bonus] : en manche 1, l'équipe a aussi donné le film
/// d'où vient le nom rouge.
class JudgeAction extends PartyAction {
  final bool correct;
  final bool bonus;
  const JudgeAction(super.atMs, {required this.correct, this.bonus = false, super.by});
  @override
  String get type => 'judge';
  @override
  Map<String, Object?> get fields => {'correct': correct, 'bonus': bonus};
}

/// Personne ne trouve : on passe (ou on arrête le thème du ping-pong).
class SkipAction extends PartyAction {
  const SkipAction(super.atMs, {super.by});
  @override
  String get type => 'skip';
}

/// Manche 2 : le lecteur a lu la question et les réponses, l'équipe
/// interrogée reçoit les touches A, B, C, D.
class GmReadyAction extends PartyAction {
  const GmReadyAction(super.atMs, {super.by});
  @override
  String get type => 'gmReady';
}

/// Manche 2 : réponse A (0), B (1), C (2) ou D (3) de l'équipe interrogée.
class ChooseAction extends PartyAction {
  final int team;
  final int choice;
  const ChooseAction(super.atMs, this.team, this.choice, {super.by});
  @override
  String get type => 'choose';
  @override
  Map<String, Object?> get fields => {'team': team, 'choice': choice};
}

/// Manche 3 : les 10 s de l'équipe [team] sont écoulées.
class TurnTimeoutAction extends PartyAction {
  final int team;
  const TurnTimeoutAction(super.atMs, this.team, {super.by});
  @override
  String get type => 'timeout';
  @override
  Map<String, Object?> get fields => {'team': team};
}

/// Finale aux dés : lancer de l'équipe [team]. Les valeurs sont tirées par
/// l'appareil qui lance et voyagent dans l'action, pour que tous les
/// téléphones voient les mêmes dés.
class RollDiceAction extends PartyAction {
  final int team;
  final int d1;
  final int d2;
  const RollDiceAction(super.atMs, this.team, this.d1, this.d2, {super.by});
  @override
  String get type => 'roll';
  @override
  Map<String, Object?> get fields => {'team': team, 'd1': d1, 'd2': d2};
}

/// Finale aux dés : l'équipe [team] met « PAUSE 10 s » (une fois par
/// finale). Plus aucune lettre ne s'ajoute, et les autres équipes ne voient
/// plus les lettres pendant 10 s (décision de Damien, 21/11).
class PauseAction extends PartyAction {
  final int team;
  const PauseAction(super.atMs, this.team, {super.by});
  @override
  String get type => 'pause';
  @override
  Map<String, Object?> get fields => {'team': team};
}

/// Finale aux dés : proposition de titre tapée au clavier.
class ProposeTitleAction extends PartyAction {
  final int team;
  final String text;
  const ProposeTitleAction(super.atMs, this.team, this.text, {super.by});
  @override
  String get type => 'propose';
  @override
  Map<String, Object?> get fields => {'team': team, 'text': text};
}

/// Panneau du MJ : pause générale ([on] vrai) ou reprise ([on] faux). Tout
/// s'arrête pour tous : pitch, chrono, finale. Le booléen voyage dans le
/// champ `correct` (déjà accepté par les règles Firestore).
class HoldAction extends PartyAction {
  final bool on;
  const HoldAction(super.atMs, {required this.on, super.by});
  @override
  String get type => 'hold';
  @override
  Map<String, Object?> get fields => {'correct': on};
}

/// Panneau du MJ : correction de score, +1 ou -1 pour l'équipe [team].
class AdjustAction extends PartyAction {
  final int team;
  final int delta;
  const AdjustAction(super.atMs, this.team, this.delta, {super.by});
  @override
  String get type => 'adjust';
  @override
  Map<String, Object?> get fields => {'team': team, 'delta': delta};
}

/// Panneau du MJ : terminer la manche en cours maintenant.
class EndRoundAction extends PartyAction {
  const EndRoundAction(super.atMs, {super.by});
  @override
  String get type => 'endRound';
}

/// Manche 2 : la pub de la question en cours est terminée (fermée, refusée,
/// absente ou en échec) sur le téléphone d'un joueur de l'équipe [team]. Le
/// moteur compte les joueurs (champ `by`) pour libérer le MJ.
class AdDoneAction extends PartyAction {
  final int team;
  const AdDoneAction(super.atMs, this.team, {super.by});
  @override
  String get type => 'adDone';
  @override
  Map<String, Object?> get fields => {'team': team};
}

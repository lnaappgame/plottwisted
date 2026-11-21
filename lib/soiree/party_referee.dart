import 'party_actions.dart';
import 'party_engine.dart';
import 'party_room.dart';
import 'party_rounds.dart';
import 'party_rules.dart';

/// Arbitre du mode connecté : il lit l'état du moteur (sans le modifier)
/// pour dire qui peut faire quoi, et pour décrire l'état vu par un joueur.
///
/// - Chaque téléphone s'en sert pour savoir quoi afficher (buzzer de son
///   équipe, question du lecteur, touches A B C D, ✓ ou ✗…).
/// - L'hôte s'en sert pour écarter une action qui ne revient pas à son
///   auteur, ou qui visait une question déjà dépassée.
///
/// Le mode connecté a toujours un maître du jeu (MJ) dédié, hors équipe :
/// lui seul valide, mène la partie et tient la barre de commandes.
class PartyReferee {
  PartyReferee(this.engine);

  final PartyEngine engine;

  /// Actions qui ne valent que pour l'état où elles ont été décidées : une
  /// validation ✓ ✗ envoyée par deux joueurs à la fois ne compte qu'une
  /// fois, un « suivant » ou un « passer » tardif ne saute pas la question
  /// d'après.
  static bool needsContext(PartyAction action) =>
      action is StartRoundAction ||
      action is NextAction ||
      action is SkipAction ||
      action is JudgeAction ||
      action is GmReadyAction ||
      action is ChooseAction ||
      action is EndRoundAction ||
      action is AdDoneAction ||
      action is TurnTimeoutAction;

  /// Résumé de l'état de la partie : étape, transition, carton d'annonce,
  /// question, et ce qui est en train d'être jugé.
  String contextKey() {
    final e = engine;
    final r = e.round;
    final head = '${e.stage.index}:${e.intro ? 1 : 0}:${e.outro}:${e.held ? 1 : 0}:${r?.index ?? -1}';
    if (r == null || e.between) return head;
    final sub = switch (r) {
      PitchRound p => '${p.buzzTeam}/${p.locked.length}/${p.resolved}/${p.awaitingResume}',
      ChoiceRound c => c.step.name,
      PingPongRound p => '${p.turnStartMs}/${p.themeOver}/${p.awaitingStart}',
      DiceFinal d => '${d.step.name}/${d.buzzTeam}/${d.wrongCount}',
      TwistFinal t => '${t.step.name}/${t.buzzTeam}/${t.locked.length}',
      _ => '',
    };
    return '$head:$sub';
  }

  /// L'occasion de buzzer en cours (question, équipes déjà bloquées), ou
  /// null si personne ne peut buzzer maintenant.
  String? buzzKey() {
    final e = engine;
    final r = e.round;
    if (r == null || e.between || e.held || r.finished) return null;
    String locked(Set<int> s) => (s.toList()..sort()).join(',');
    bool anyone(bool Function(int) canBuzz) => [for (var t = 0; t < r.teamCount; t++) t].any(canBuzz);
    if (r is PitchRound && !r.resolved && r.buzzTeam == null && anyone(r.canBuzz)) {
      return 'pitch:${r.index}:${locked(r.locked)}';
    }
    if (r is TwistFinal && !r.resolved && r.buzzTeam == null && anyone(r.canBuzz)) {
      return 'twist:${r.index}:${r.step.name}:${locked(r.locked)}';
    }
    if (r is DiceFinal && r.step == DiceStep.racing && r.buzzTeam == null) {
      return 'dice:${r.wrongCount}:${r.lastWrongTeam}';
    }
    return null;
  }

  /// L'équipe [team] peut-elle buzzer maintenant ?
  bool canBuzz(int team) {
    if (engine.between || engine.held) return false;
    return switch (engine.round) {
      PitchRound p => p.canBuzz(team),
      TwistFinal t => t.canBuzz(team),
      DiceFinal d => d.canBuzz(team, engine.now),
      _ => false,
    };
  }

  /// Équipe qui doit répondre maintenant (elle ne se valide pas elle-même),
  /// ou null.
  int? get answeringTeam {
    if (engine.between) return null;
    return switch (engine.round) {
      PitchRound p => p.resolved ? null : p.buzzTeam,
      PingPongRound p => p.themeOver ? null : p.currentTeam,
      TwistFinal t => t.resolved ? null : t.buzzTeam,
      DiceFinal d => d.resolved ? null : d.buzzTeam,
      _ => null,
    };
  }

  /// Le joueur [m] peut-il valider ✓ ou ✗ maintenant ? Le MJ dédié ; à un
  /// seul téléphone, c'est la personne qui tient le téléphone.
  bool canJudge(PartyMember? m) {
    if (m == null || answeringTeam == null) return false;
    return m.gm;
  }

  /// Manche 2 : [m] est-il le lecteur de la question en cours ? Le MJ.
  bool isReader(PartyMember? m) {
    final r = engine.round;
    if (m == null || r is! ChoiceRound || engine.between) return false;
    return m.gm;
  }

  /// Qui mène la partie (« C'est parti », « Suivant », « Personne ne
  /// trouve ») : le MJ ; l'hôte garde la main s'il n'y a pas de MJ.
  static bool canPilot(PartyMember? m, {required bool isHost}) => (m?.gm ?? false) || (isHost && m == null);

  /// L'hôte accepte-t-il cette action venue du joueur [m] ? (Les actions
  /// de l'hôte lui-même ne passent pas par ici.)
  bool allows(PartyAction action, PartyMember? m) {
    if (m == null) return false;
    return switch (action) {
      StartPartyAction() || TurnTimeoutAction() || ProposeTitleAction() => false,
      StartRoundAction() ||
      NextAction() ||
      SkipAction() ||
      GmReadyAction() ||
      RollDiceAction() ||
      HoldAction() ||
      AdjustAction() ||
      EndRoundAction() =>
        m.gm,
      JudgeAction() => canJudge(m),
      ChooseAction() when engine.round is DiceFinal => m.gm,
      BuzzAction(:final team) ||
      ChooseAction(:final team) ||
      PauseAction(:final team) ||
      AdDoneAction(:final team) =>
        m.team == team,
    };
  }

  /// Finale aux dés : caractères du pitch d'avance de l'équipe [team] (0 tant
  /// que personne n'a lancé).
  int headStart(int team) {
    final f = engine.finaleRound;
    if (f is! DiceFinal || f.headStarts.isEmpty) return 0;
    return f.headStarts[team];
  }

  /// Finale aux dés : millisecondes avant le début de la course (0 si elle
  /// a commencé).
  int countdownMs(int now) {
    final f = engine.finaleRound;
    if (f is! DiceFinal || f.step != DiceStep.racing) return 0;
    return (f.raceStartMs - now).clamp(0, PartyRules.diceCountdownMs);
  }
}

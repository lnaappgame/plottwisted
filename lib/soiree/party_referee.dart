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
      action is TurnTimeoutAction;

  /// Résumé de l'état de la partie : étape, carton d'annonce, question, et
  /// ce qui est en train d'être jugé.
  String contextKey() {
    final e = engine;
    final r = e.round;
    final head = '${e.stage.index}:${e.intro ? 1 : 0}:${r?.index ?? -1}';
    if (r == null || e.intro) return head;
    final sub = switch (r) {
      PitchRound p => '${p.buzzTeam}/${p.locked.length}/${p.resolved}',
      ChoiceRound c => c.step.name,
      PingPongRound p => '${p.turnStartMs}/${p.themeOver}/${p.awaitingStart}',
      DiceFinal d => d.step.name,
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
    if (r == null || e.intro || r.finished) return null;
    String locked(Set<int> s) => (s.toList()..sort()).join(',');
    bool anyone(bool Function(int) canBuzz) => [for (var t = 0; t < r.teamCount; t++) t].any(canBuzz);
    if (r is PitchRound && !r.resolved && r.buzzTeam == null && anyone(r.canBuzz)) {
      return 'pitch:${r.index}:${locked(r.locked)}';
    }
    if (r is TwistFinal && !r.resolved && r.buzzTeam == null && anyone(r.canBuzz)) {
      return 'twist:${r.index}:${r.step.name}:${locked(r.locked)}';
    }
    return null;
  }

  /// L'équipe [team] peut-elle buzzer maintenant ?
  bool canBuzz(int team) {
    if (engine.intro) return false;
    return switch (engine.round) {
      PitchRound p => p.canBuzz(team),
      TwistFinal t => t.canBuzz(team),
      _ => false,
    };
  }

  /// Équipe qui doit répondre maintenant (elle ne peut pas se valider
  /// elle-même), ou null.
  int? get answeringTeam {
    if (engine.intro) return null;
    return switch (engine.round) {
      PitchRound p => p.resolved ? null : p.buzzTeam,
      PingPongRound p => p.themeOver ? null : p.currentTeam,
      TwistFinal t => t.resolved ? null : t.buzzTeam,
      _ => null,
    };
  }

  bool get _dedicatedGm => engine.config.hasDedicatedGm;

  /// Le joueur [m] peut-il valider ✓ ou ✗ maintenant ? Le MJ dédié s'il y
  /// en a un ; sinon un joueur d'une autre équipe que celle qui répond.
  bool canJudge(PartyMember? m) {
    if (m == null) return false;
    final answering = answeringTeam;
    if (answering == null) return false;
    if (_dedicatedGm) return m.gm;
    return m.team != null && m.team != answering;
  }

  /// Manche 2 : [m] est-il le lecteur de la question en cours ? Le MJ dédié,
  /// ou un joueur de l'équipe qui lit.
  bool isReader(PartyMember? m) {
    final r = engine.round;
    if (m == null || r is! ChoiceRound || engine.intro) return false;
    final reader = r.readerTeam;
    return reader == null ? m.gm : m.team == reader;
  }

  /// Qui mène la partie (« C'est parti », « Suivant », « Personne ne
  /// trouve ») : l'hôte, et le MJ dédié s'il y en a un.
  static bool canPilot(PartyMember? m, {required bool isHost}) => isHost || (m?.gm ?? false);

  /// L'hôte accepte-t-il cette action venue du joueur [m] ? (Les actions
  /// de l'hôte lui-même ne passent pas par ici.)
  bool allows(PartyAction action, PartyMember? m) {
    if (m == null) return false;
    return switch (action) {
      StartPartyAction() || TurnTimeoutAction() => false,
      StartRoundAction() || NextAction() || SkipAction() => m.gm,
      GmReadyAction() => engine.round is PingPongRound ? m.gm : isReader(m),
      RollDiceAction() => m.gm,
      JudgeAction() => canJudge(m),
      BuzzAction(:final team) ||
      ChooseAction(:final team) ||
      PauseAction(:final team) =>
        m.team == team,
      ProposeTitleAction(:final team, :final text) =>
        m.team == team && text.length <= PartyRoomLimits.maxProposalLength,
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

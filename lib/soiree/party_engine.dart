import 'dart:async';
import 'dart:math' as math;

import 'party_actions.dart';
import 'party_config.dart';
import 'party_content.dart';
import 'party_rounds.dart';
import 'party_rules.dart';
import 'party_transport.dart';

/// Étapes d'une partie : configuration → manche 1 → manche 2 → manche 3 →
/// finale → fin.
enum PartyStage { setup, round1, round2, round3, finale, end }

/// Le moteur du mode Soirée, en Dart pur (aucune dépendance à Flutter).
///
/// Il ne connaît que la couche transport : l'interface appelle [buzz],
/// [judge]… qui envoient des actions horodatées ; le moteur n'applique que
/// les actions qui lui reviennent du transport, dans l'ordre. Sur un seul
/// téléphone, elles reviennent aussitôt ; en phase 2, elles reviendront du
/// salon Firestore, dans le même ordre pour tout le monde.
class PartyEngine {
  PartyEngine({required this.config, required this.plan, required this.transport})
      : scores = List.filled(config.teamCount, 0),
        roundPoints = List.generate(4, (_) => List.filled(config.teamCount, 0)) {
    final teams = config.teamCount;
    rounds = [
      PitchRound(teams, plan.pitches),
      ChoiceRound(teams, plan.choices, dedicatedGm: config.hasDedicatedGm),
      PingPongRound(teams, plan.themes, announce: config.link == PartyLink.connected),
      if (config.finale == FinaleKind.dice && plan.finals.isNotEmpty)
        DiceFinal(teams,
            answer: plan.finals.first.answer,
            clue: plan.finals.first.text,
            seed: config.seed,
            scores: () => List.unmodifiable(scores))
      else
        TwistFinal(teams, plan.finals),
    ];
    _subscription = transport.actions.listen(_apply);
  }

  factory PartyEngine.fromContent(SoireeContent content, PartyConfig config, PartyTransport transport) =>
      PartyEngine(config: config, plan: PartyPlan.build(content, config), transport: transport);

  final PartyConfig config;
  final PartyPlan plan;
  final PartyTransport transport;
  late final List<PartyRound> rounds;
  late final StreamSubscription<PartyAction> _subscription;

  final List<int> scores;

  /// Points marqués par manche : [manche 0..3][équipe].
  final List<List<int>> roundPoints;

  int _roundIndex = -1;

  /// Carton d'annonce de la manche en cours (règles et scores), avant sa
  /// première question.
  bool intro = false;

  int? partyStartMs;
  int? partyEndMs;

  /// Fin de chaque manche : numéro (1 à 3, 4 = finale) et durée en secondes.
  void Function(int round, int seconds)? onRoundEnd;

  /// Fin de la partie : durée totale en secondes.
  void Function(int seconds)? onPartyEnd;

  final List<void Function()> _listeners = [];
  void addListener(void Function() listener) => _listeners.add(listener);
  void removeListener(void Function() listener) => _listeners.remove(listener);

  PartyStage get stage => switch (_roundIndex) {
        -1 => PartyStage.setup,
        0 => PartyStage.round1,
        1 => PartyStage.round2,
        2 => PartyStage.round3,
        3 => PartyStage.finale,
        _ => PartyStage.end,
      };

  PartyRound? get round => _roundIndex >= 0 && _roundIndex < rounds.length ? rounds[_roundIndex] : null;

  PitchRound get pitchRound => rounds[0] as PitchRound;
  ChoiceRound get choiceRound => rounds[1] as ChoiceRound;
  PingPongRound get pingPongRound => rounds[2] as PingPongRound;
  PartyRound get finaleRound => rounds[3];

  int get now => transport.clock.nowMs();

  // ─── Actions envoyées par l'interface ───
  void startParty() => _send(StartPartyAction(now));
  void startRound() => _send(StartRoundAction(now));
  void next() => _send(NextAction(now));
  void buzz(int team) => _send(BuzzAction(now, team));
  void judge({required bool correct, bool bonus = false}) => _send(JudgeAction(now, correct: correct, bonus: bonus));
  void skip() => _send(SkipAction(now));
  void gmReady() => _send(GmReadyAction(now));
  void choose(int team, int choice) => _send(ChooseAction(now, team, choice));
  void timeout(int team) => _send(TurnTimeoutAction(now, team));
  /// Finale aux dés : UN seul lancer pour toute la table, par le MJ (ou
  /// l'hôte). Les valeurs voyagent dans l'action ; le champ `team` (obligatoire
  /// présent) vaut 0 : il ne désigne personne.
  void rollDice([math.Random? rng]) {
    final (d1, d2) = PartyRules.rollDice(rng ?? math.Random());
    _send(RollDiceAction(now, 0, d1, d2));
  }

  void proposeTitle(int team, String text) => _send(ProposeTitleAction(now, team, text));

  /// Finale aux dés : « PAUSE 10 s » de l'équipe [team].
  void pause(int team) => _send(PauseAction(now, team));

  void _send(PartyAction action) => transport.send(action);

  // ─── Application des actions reçues ───
  void _apply(PartyAction action) {
    var changed = false;
    if (action is StartPartyAction) {
      if (_roundIndex == -1) {
        _roundIndex = 0;
        intro = true;
        partyStartMs = action.atMs;
        changed = true;
      }
    } else if (action is StartRoundAction) {
      final r = round;
      if (r != null && intro) {
        intro = false;
        r.start(action.atMs);
        if (r.finished) _advance(action.atMs);
        changed = true;
      }
    } else {
      final r = round;
      if (r != null && !intro) {
        final index = _roundIndex;
        changed = r.apply(action, (team, points) {
          scores[team] += points;
          roundPoints[index][team] += points;
        });
        if (r.finished) _advance(action.atMs);
      }
    }
    if (changed) {
      for (final l in List.of(_listeners)) {
        l();
      }
    }
  }

  void _advance(int atMs) {
    final r = rounds[_roundIndex];
    onRoundEnd?.call(r.number, _seconds(r.startedAtMs ?? atMs, atMs));
    _roundIndex++;
    if (_roundIndex >= rounds.length) {
      intro = false;
      partyEndMs = atMs;
      onPartyEnd?.call(_seconds(partyStartMs ?? atMs, atMs));
    } else {
      intro = true;
    }
  }

  static int _seconds(int fromMs, int toMs) => math.max(0, toMs - fromMs) ~/ 1000;

  // ─── Classement ───
  /// Équipe gagnante de la finale aux dés (victoire directe), sinon null.
  int? get diceWinner {
    final f = finaleRound;
    return f is DiceFinal ? f.winner : null;
  }

  /// Rang de chaque équipe (1 = premier ; les égalités partagent le rang).
  /// La gagnante de la finale aux dés est première quel que soit son score.
  List<int> get ranks {
    final dice = diceWinner;
    return [
      for (var t = 0; t < scores.length; t++)
        t == dice
            ? 1
            : 1 + (dice != null ? 1 : 0) + [for (var o = 0; o < scores.length; o++) if (o != dice && scores[o] > scores[t]) o].length,
    ];
  }

  /// Équipes classées du premier au dernier.
  List<int> get standings {
    final r = ranks;
    return [for (var t = 0; t < scores.length; t++) t]..sort((a, b) => r[a] != r[b] ? r[a] - r[b] : a - b);
  }

  /// Équipes premières (plusieurs en cas d'égalité).
  List<int> get winners => [for (var t = 0; t < scores.length; t++) if (ranks[t] == 1) t];

  Future<void> dispose() async {
    _listeners.clear();
    await _subscription.cancel();
  }
}

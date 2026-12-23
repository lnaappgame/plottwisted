// Énigme du jour (2.2.0) : l'état du joueur, sauvegardé (clé cine_devinette_daily_v1, comprise dans la sauvegarde
// en ligne). La logique est dans lib/continent/logic/daily_riddle.dart ; ici, seulement la série du joueur, sa réponse
// au rappel, et l'horloge. Aucun écran, aucun texte : ils attendent les réponses de Damien aux questions de la maquette
// VwGSvgNpxDWbRh89GnV9Z3. La récompense d'une énigme trouvée est rendue à l'appelant (DailySolve), qui la crédite.
import 'package:flutter/foundation.dart';

import '../continent/logic/daily_config.dart';
import '../continent/logic/daily_riddle.dart';
import 'save_service.dart';

class DailyRiddleState extends ChangeNotifier {
  final SaveService saveService;
  final DateTime Function() clock;

  DailyRiddleState({required this.saveService, DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  DailyStreak streak = DailyStreak();

  /// Le joueur a répondu à la proposition de rappel (oui ou non) : on ne la refait pas.
  bool reminderAnswered = false;

  /// Rappel accepté, et son heure (0 à 23, heure du téléphone).
  bool reminderOn = false;
  int reminderHour = kDailyReminderDefaultHour;

  /// Le joueur a COUPÉ le rappel dans les Paramètres (après l'avoir allumé) : le rappel du Défi de 18 h ne revient
  /// pas. Faux tant qu'il n'a jamais répondu, et après un « Non merci » (comportement d'avant).
  bool reminderCut = false;

  /// L'invitation unique à l'énigme du jour (fenêtre après la 2e zone conquise) a déjà été montrée : jamais deux fois.
  bool inviteShown = false;

  /// Nombre d'énigmes du jour trouvées avant de proposer le rappel : dès la 1re (décision du 22/12/2026, pour que
  /// le rappel puisse agir dès le jour 1 ; la maquette validée disait « après la 2e »).
  static const int reminderOfferAfter = 1;

  bool _loaded = false;
  bool get loaded => _loaded;

  /// Le jour du téléphone, maintenant.
  int get today => DailyCalendar.dayNumber(clock());

  DailyPuzzleRef get todayPuzzle => DailyCalendar.puzzleFor(today);

  bool get solvedToday => streak.isSolved(today);

  /// L'horloge du téléphone est revenue plus d'un jour avant le dernier jour trouvé.
  bool get clockBehind {
    final last = streak.lastSolvedDay;
    return last != null && today < last - 1;
  }

  /// Le jour d'hier à rattraper (il garde la série en vie), ou null.
  int? get catchUpDay => streak.catchUpDay(today);

  int get currentStreak => streak.currentStreak(today);

  /// Proposer le rappel maintenant : dès la 1re énigme du jour trouvée, une seule fois.
  bool get shouldOfferReminder => !reminderAnswered && streak.totalSolved >= reminderOfferAfter;

  Future<void> load() async {
    final data = await saveService.loadDaily();
    streak = DailyStreak.fromJson(data?['streak']);
    reminderAnswered = data?['reminderAnswered'] == true;
    reminderOn = data?['reminderOn'] == true;
    reminderCut = data?['reminderCut'] == true;
    inviteShown = data?['inviteShown'] == true; // absent d'une sauvegarde plus ancienne : pas encore montrée
    final h = data?['reminderHour'];
    reminderHour = h is int && h >= 0 && h <= 23 ? h : kDailyReminderDefaultHour;
    _loaded = true;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'streak': streak.toJson(),
        'reminderAnswered': reminderAnswered,
        'reminderOn': reminderOn,
        'reminderCut': reminderCut,
        'reminderHour': reminderHour,
        'inviteShown': inviteShown,
      };

  Future<void> _save() => saveService.saveDaily(toJson());

  /// Le joueur trouve l'énigme du jour [day] (aujourd'hui, ou hier en rattrapage). Null si ce jour ne se joue pas.
  Future<DailySolve?> solve(int day, {DailyRewards rewards = kDailyRewards}) async {
    // Horloge du téléphone reculée de plus d'un jour : rejouer des énigmes déjà gagnées rapporterait des jokers à
    // volonté. Un jour de retard reste permis (rattrapage de la veille, voyage d'un fuseau à l'autre).
    if (clockBehind) return null;
    final r = streak.solve(day, today, rewards: rewards);
    if (r == null) return null;
    notifyListeners();
    await _save();
    return r;
  }

  /// L'invitation unique à l'énigme du jour vient d'être montrée : elle ne revient plus.
  Future<void> markInviteShown() async {
    if (inviteShown) return;
    inviteShown = true;
    notifyListeners();
    await _save();
  }

  /// Réponse à la proposition de rappel ; [hour] seulement si le joueur l'accepte.
  Future<void> answerReminder({required bool accepted, int? hour}) async {
    reminderAnswered = true;
    reminderOn = accepted;
    if (accepted) reminderCut = false;
    if (accepted && hour != null && hour >= 0 && hour <= 23) reminderHour = hour;
    notifyListeners();
    await _save();
  }

  /// Le réglage : couper ou rallumer le rappel, changer son heure. [byPlayer] faux : le rappel est éteint parce que
  /// le téléphone refuse les notifications (le joueur n'a rien coupé : le Défi de 18 h peut revenir).
  Future<void> setReminder({required bool on, int? hour, bool byPlayer = true}) async {
    reminderAnswered = true;
    reminderOn = on;
    if (on) {
      reminderCut = false;
    } else if (byPlayer) {
      reminderCut = true;
    }
    if (hour != null && hour >= 0 && hour <= 23) reminderHour = hour;
    notifyListeners();
    await _save();
  }
}

// Énigme du jour (2.2.0) : l'état du joueur, sauvegardé (clé cine_devinette_daily_v1, comprise dans la sauvegarde
// en ligne). La logique est dans lib/continent/logic/daily_riddle.dart ; ici, seulement la série du joueur, sa réponse
// au rappel, et l'horloge. Aucun écran, aucun texte : ils attendent les réponses de Damien aux questions de la maquette
// VwGSvgNpxDWbRh89GnV9Z3. La récompense d'une énigme trouvée est rendue à l'appelant (DailySolve), qui la crédite.
import 'package:flutter/foundation.dart';

import '../continent/logic/daily_riddle.dart';
import 'save_service.dart';

/// Heure proposée d'abord pour le rappel (question 5 de la maquette : 19 h, en attente de Damien).
const int kDailyReminderDefaultHour = 19;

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

  /// Nombre d'énigmes du jour trouvées avant de proposer le rappel : jamais au premier lancement, après la 2e.
  static const int reminderOfferAfter = 2;

  bool _loaded = false;
  bool get loaded => _loaded;

  /// Le jour du téléphone, maintenant.
  int get today => DailyCalendar.dayNumber(clock());

  DailyPuzzleRef get todayPuzzle => DailyCalendar.puzzleFor(today);

  bool get solvedToday => streak.isSolved(today);

  /// Le jour d'hier à rattraper (il garde la série en vie), ou null.
  int? get catchUpDay => streak.catchUpDay(today);

  int get currentStreak => streak.currentStreak(today);

  /// Proposer le rappel maintenant : après la 2e énigme du jour trouvée, une seule fois.
  bool get shouldOfferReminder => !reminderAnswered && streak.totalSolved >= reminderOfferAfter;

  Future<void> load() async {
    final data = await saveService.loadDaily();
    streak = DailyStreak.fromJson(data?['streak']);
    reminderAnswered = data?['reminderAnswered'] == true;
    reminderOn = data?['reminderOn'] == true;
    final h = data?['reminderHour'];
    reminderHour = h is int && h >= 0 && h <= 23 ? h : kDailyReminderDefaultHour;
    _loaded = true;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'streak': streak.toJson(),
        'reminderAnswered': reminderAnswered,
        'reminderOn': reminderOn,
        'reminderHour': reminderHour,
      };

  Future<void> _save() => saveService.saveDaily(toJson());

  /// Le joueur trouve l'énigme du jour [day] (aujourd'hui, ou hier en rattrapage). Null si ce jour ne se joue pas.
  Future<DailySolve?> solve(int day, {DailyRewards rewards = const DailyRewards()}) async {
    final r = streak.solve(day, today, rewards: rewards);
    if (r == null) return null;
    notifyListeners();
    await _save();
    return r;
  }

  /// Réponse à la proposition de rappel ; [hour] seulement si le joueur l'accepte.
  Future<void> answerReminder({required bool accepted, int? hour}) async {
    reminderAnswered = true;
    reminderOn = accepted;
    if (accepted && hour != null && hour >= 0 && hour <= 23) reminderHour = hour;
    notifyListeners();
    await _save();
  }

  /// Le réglage : couper ou rallumer le rappel, changer son heure.
  Future<void> setReminder({required bool on, int? hour}) async {
    reminderAnswered = true;
    reminderOn = on;
    if (hour != null && hour >= 0 && hour <= 23) reminderHour = hour;
    notifyListeners();
    await _save();
  }
}

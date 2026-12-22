// Énigme du jour (2.2.0) : la logique seule, sans écran ni texte.
//
// Maquette https://claude.ai/artifact/VwGSvgNpxDWbRh89GnV9Z3 (21/12/2026). Ce fichier ne code que ce qui ne dépend
// pas des cinq questions encore posées à Damien (format, source, place, récompense, heure du rappel) :
// - le calendrier : le même que la page web /plottwisted/jouer/ (docs/jouer/enigmes.json). Le jour est la date
//   locale du téléphone, comptée depuis [kDailyEpoch] ; on change d'énigme à minuit chez soi, comme sur la page ;
// - la série qui pardonne un oubli : un jour manqué se rattrape le lendemain et la série continue ; après deux
//   jours manqués, elle repart à 1 ; la meilleure série reste ;
// - la récompense, réglable ([DailyRewards]) : la proposition de la maquette par défaut.
// Fonctions pures, testées dans test/daily_riddle_test.dart.
import 'dart:math' as math;

import 'daily_calendar_data.dart';
import 'daily_config.dart';

/// Une énigme du jeu : le numéro de monde de kWorlds et le niveau (à partir de 1).
class DailyPuzzleRef {
  final int world;
  final int level;
  const DailyPuzzleRef(this.world, this.level);

  static DailyPuzzleRef parse(String id) {
    final m = RegExp(r'^w(\d+)-(\d+)$').firstMatch(id);
    if (m == null) throw FormatException('identifiant d\'énigme du jour illisible', id);
    return DailyPuzzleRef(int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  @override
  bool operator ==(Object other) => other is DailyPuzzleRef && other.world == world && other.level == level;

  @override
  int get hashCode => Object.hash(world, level);

  @override
  String toString() => 'w$world-$level';
}

class DailyCalendar {
  DailyCalendar._();

  static final DateTime _epoch = DateTime.parse('${kDailyEpoch}T00:00:00Z');

  /// Numéro du jour (0 = [kDailyEpoch]) pour l'heure locale [local] : sa date seule compte, pas l'heure. Avant le
  /// premier jour, 0, comme la page web.
  static int dayNumber(DateTime local) {
    final date = DateTime.utc(local.year, local.month, local.day);
    return math.max(0, date.difference(_epoch).inDays);
  }

  /// L'énigme du jour [day] : celle de la page web, ou (énigme propre à l'appli) celle de la page
  /// [kDailyAppOnlyOffset] jours plus tard.
  static DailyPuzzleRef puzzleFor(int day, {DailySource source = kDailySource}) {
    final n = source == DailySource.webCalendar ? day : day + kDailyAppOnlyOffset;
    return DailyPuzzleRef.parse(kDailyIds[kDailyOrder[n % kDailyOrder.length]]);
  }

  /// Le numéro affiché (« n° 71 ») : le jour + 1, comme sur la page web.
  static int numberFor(int day) => day + 1;

  /// La date (locale) du jour [day], pour « jeudi 14 janvier ».
  static DateTime dateOf(int day) => DateTime(_epoch.year, _epoch.month, _epoch.day + day);

  /// Le prochain changement d'énigme : minuit, heure du téléphone (pour « la suivante dans 15 h 48 »).
  static DateTime nextChange(DateTime local) => DateTime(local.year, local.month, local.day + 1);
}

/// Ce que rapporte une énigme du jour trouvée. Valeurs de la maquette par défaut : 1 joker par énigme, rattrapage
/// compris ; tous les 7 jours d'affilée, 3 jokers et 1 joker rouge de plus.
class DailyRewards {
  final int jokersPerRiddle;
  final int weeklyEvery;
  final int weeklyJokers;
  final int weeklyRedJokers;

  const DailyRewards({this.jokersPerRiddle = 1, this.weeklyEvery = 7, this.weeklyJokers = 3, this.weeklyRedJokers = 1});
}

/// Le résultat d'une énigme du jour trouvée.
class DailySolve {
  /// Le jour trouvé, et s'il s'agissait du rattrapage de la veille.
  final int day;
  final bool catchUp;

  /// La série telle qu'on la voit aujourd'hui, juste après.
  final int streak;

  /// Récompense à créditer : jokers ordinaires, jokers rouges, et le nombre de bonus de la semaine compris dedans.
  final int jokers;
  final int redJokers;
  final int weeklyBonuses;

  /// La série vient de dépasser la meilleure.
  final bool newBest;

  const DailySolve({
    required this.day,
    required this.catchUp,
    required this.streak,
    required this.jokers,
    required this.redJokers,
    required this.weeklyBonuses,
    required this.newBest,
  });
}

/// Les jours trouvés et la série. Les jours trouvés sont gardés en suites de jours consécutifs ([début, fin]) ;
/// seules les suites récentes servent (la série en cours et le rattrapage), les autres sont oubliées.
class DailyStreak {
  final List<List<int>> _runs; // suites [début, fin] triées, disjointes, jamais adjacentes
  int best;
  int totalSolved;

  DailyStreak._(this._runs, this.best, this.totalSolved);

  DailyStreak() : this._([], 0, 0);

  /// Au-delà de ce nombre de jours avant aujourd'hui, une suite terminée ne sert plus à rien.
  static const int _keepDays = 7;

  bool isSolved(int day) => _runs.any((r) => r[0] <= day && day <= r[1]);

  /// Le dernier jour trouvé (le plus récent des suites gardées), ou null s'il n'y en a aucun.
  int? get lastSolvedDay => _runs.isEmpty ? null : _runs.last[1];

  int _runEndingAt(int day) {
    for (final r in _runs) {
      if (r[0] <= day && day <= r[1]) return day - r[0] + 1;
    }
    return 0;
  }

  int _runStartingAt(int day) {
    for (final r in _runs) {
      if (r[0] <= day && day <= r[1]) return r[1] - day + 1;
    }
    return 0;
  }

  /// Le jour d'hier à rattraper, quand le faire garde une série en vie : hier n'est pas trouvé, avant-hier l'est.
  int? catchUpDay(int today) {
    final y = today - 1;
    if (y < 0 || isSolved(y) || !isSolved(y - 1)) return null;
    return y;
  }

  /// Le jour [day] peut être joué aujourd'hui : celui d'aujourd'hui, ou le rattrapage d'hier.
  bool canPlay(int day, int today) {
    if (day < 0 || isSolved(day)) return false;
    return day == today || day == catchUpDay(today);
  }

  /// La série vue aujourd'hui : la suite qui finit aujourd'hui ou hier. Quand seul hier manque, la suite d'avant-hier
  /// compte encore : elle attend son rattrapage (voir [catchUpDay]). Sinon, 0.
  int currentStreak(int today) {
    if (isSolved(today)) {
      final run = _runEndingAt(today);
      // aujourd'hui trouvé, hier manqué mais rattrapable : la série d'avant-hier n'est pas perdue
      if (run == 1 && catchUpDay(today) != null) return math.max(run, _runEndingAt(today - 2));
      return run;
    }
    if (isSolved(today - 1)) return _runEndingAt(today - 1);
    if (catchUpDay(today) != null) return _runEndingAt(today - 2);
    return 0;
  }

  /// La série qu'on aurait en rattrapant hier ; null s'il n'y a rien à rattraper.
  int? streakIfCaughtUp(int today) {
    final y = catchUpDay(today);
    if (y == null) return null;
    return _runEndingAt(y - 1) + 1 + _runStartingAt(y + 1);
  }

  /// Le joueur trouve l'énigme du jour [day] ([today] = le jour du téléphone). Null si ce jour ne se joue pas
  /// aujourd'hui (déjà trouvé, trop ancien, futur).
  DailySolve? solve(int day, int today, {DailyRewards rewards = const DailyRewards()}) {
    if (!canPlay(day, today)) return null;
    final left = _runEndingAt(day - 1);
    final right = _runStartingAt(day + 1);
    final after = left + 1 + right;
    _runs.removeWhere((r) => r[1] == day - 1 || r[0] == day + 1);
    _runs.add([day - left, day + right]);
    _runs.sort((a, b) => a[0].compareTo(b[0]));
    _runs.removeWhere((r) => r[1] < today - _keepDays);
    // un bonus pour chaque multiple de la semaine que la suite franchit (les deux morceaux réunis par un rattrapage
    // gardent ceux qu'ils avaient déjà donnés)
    final every = math.max(1, rewards.weeklyEvery);
    final weekly = after ~/ every - left ~/ every - right ~/ every;
    final newBest = after > best;
    if (newBest) best = after;
    totalSolved++;
    return DailySolve(
      day: day,
      catchUp: day != today,
      streak: currentStreak(today),
      jokers: rewards.jokersPerRiddle + weekly * rewards.weeklyJokers,
      redJokers: weekly * rewards.weeklyRedJokers,
      weeklyBonuses: weekly,
      newBest: newBest,
    );
  }

  /// Les suites sont écrites à plat, `[début1, fin1, début2, fin2, …]` : Firestore refuse une liste placée
  /// directement dans une liste, et la forme d'avant (`[[début, fin], …]`) faisait échouer toute la copie de secours en
  /// ligne dès la première énigme du jour trouvée (relecture 2.2.0, constat 1).
  Map<String, dynamic> toJson() => {
        'runs': [for (final r in _runs) ...[r[0], r[1]]],
        'best': best,
        'total': totalSolved,
      };

  /// Une sauvegarde illisible donne une série vide, jamais une erreur. Les deux formes de `runs` sont lues : à plat
  /// (voir [toJson]) et en couples `[[début, fin], …]`, écrite par les premières versions de test de la 2.2.0.
  static DailyStreak fromJson(Object? json) {
    if (json is! Map) return DailyStreak();
    final runs = <List<int>>[];
    void add(Object? start, Object? end) {
      if (start is int && end is int && start <= end) runs.add([start, end]);
    }

    final raw = json['runs'];
    if (raw is List) {
      for (var i = 0; i < raw.length; i++) {
        final e = raw[i];
        if (e is List) {
          if (e.length == 2) add(e[0], e[1]); // ancienne forme : un couple
        } else if (i + 1 < raw.length && raw[i + 1] is! List) {
          add(e, raw[++i]); // à plat : le début, puis la fin
        }
      }
    }
    runs.sort((a, b) => a[0].compareTo(b[0]));
    // des suites qui se chevauchent ou se touchent (sauvegarde abîmée) sont réunies
    final merged = <List<int>>[];
    for (final r in runs) {
      if (merged.isNotEmpty && r[0] <= merged.last[1] + 1) {
        merged.last[1] = math.max(merged.last[1], r[1]);
      } else {
        merged.add([r[0], r[1]]);
      }
    }
    final best = json['best'] is int ? json['best'] as int : 0;
    final total = json['total'] is int ? json['total'] as int : 0;
    return DailyStreak._(merged, best, total);
  }
}

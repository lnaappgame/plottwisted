// Énigme du jour (2.2.0) : l'énigme d'un jour et ses titres au choix.
//
// Les pièges viennent du même monde que l'énigme (Thrillers, Comédies…), jamais de la même saga que le bon titre ni
// entre eux (RedNameBonus.sameFranchise). Le tirage dépend seulement du jour : la même énigme donne les mêmes choix,
// dans le même ordre, en français et en anglais, à chaque ouverture.
import 'dart:math' as math;

import '../../data/puzzles_data.dart';
import '../../models/puzzle.dart';
import 'daily_config.dart';
import 'daily_riddle.dart';
import 'red_name_bonus.dart';

class DailyQcm {
  final int day;
  final DailyPuzzleRef ref;
  final GameWorld world;
  final Puzzle puzzle;

  /// Les titres proposés, bon titre compris, dans l'ordre d'affichage.
  final List<Puzzle> choices;

  /// Place du bon titre dans [choices].
  final int answer;

  const DailyQcm._(this.day, this.ref, this.world, this.puzzle, this.choices, this.answer);

  List<String> titles(String locale) => [for (final p in choices) p.titleFor(locale)];

  /// Même film ou même saga, au sens large : univers partagés compris (tout Marvel est une saga).
  static bool _same(Puzzle a, Puzzle b) =>
      RedNameBonus.sameFranchise(a.title, b.title) || RedNameBonus.sameFranchise(a.titleUs, b.titleUs);

  /// Même film ou suite du même film (« Top Gun » et « Top Gun : Maverick »), univers partagés exclus : la règle de
  /// secours d'un monde où la règle large ne laisse pas assez de titres (Super-héros : Deadpool contre les Avengers).
  static bool _sequel(Puzzle a, Puzzle b) {
    for (final (x, y) in [(a.title, b.title), (a.titleUs, b.titleUs)]) {
      if (RedNameBonus.titleKey(x) == RedNameBonus.titleKey(y)) return true;
      final sx = RedNameBonus.sagaOf(x);
      if (sx != null && sx.startsWith('base:') && sx == RedNameBonus.sagaOf(y)) return true;
    }
    return false;
  }

  static DailyQcm forDay(int day, {DailySource source = kDailySource, int count = kDailyChoices}) {
    final ref = DailyCalendar.puzzleFor(day, source: source);
    final world = kWorlds.firstWhere((w) => w.number == ref.world);
    final puzzle = world.puzzles[ref.level - 1];
    final rnd = math.Random(day * 7919 + ref.world * 131 + ref.level);
    final traps = <Puzzle>[];
    void pick(Iterable<Puzzle> pool, bool Function(Puzzle, Puzzle) same) {
      final list = [...pool]..shuffle(rnd);
      for (final p in list) {
        if (traps.length >= count - 1) return;
        if (identical(p, puzzle) || traps.contains(p) || same(p, puzzle) || traps.any((t) => same(t, p))) continue;
        traps.add(p);
      }
    }

    pick(world.puzzles, _same);
    // Monde où une saga au sens large prend presque tout (Super-héros) : les autres films du même monde, sauf les suites.
    if (traps.length < count - 1) pick(world.puzzles, _sequel);
    // Filet (aucun monde n'en a besoin aujourd'hui, voir test/daily_qcm_test.dart) : d'autres mondes complètent.
    if (traps.length < count - 1) pick(kWorlds.where((w) => w.number != world.number).expand((w) => w.puzzles), _same);
    final at = rnd.nextInt(traps.length + 1);
    return DailyQcm._(day, ref, world, puzzle, [...traps]..insert(at, puzzle), at);
  }
}

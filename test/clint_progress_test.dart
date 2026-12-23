import 'package:cine_devinette/clint/clint_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final ids = ['a', 'b', 'c', 'd'];

  test('départ à zéro, puis résultats, score et reprise', () async {
    final p = ClintProgress(total: 4)..bindOrder(ids);
    await p.load();
    expect(p.started, isFalse);
    expect(p.current, 0);
    await p.record('a', ClintResult.first);
    await p.record('b', ClintResult.missed);
    expect(p.score, 1);
    expect(p.answered, 2);
    expect(p.current, 2);
    expect(p.finished, isFalse);

    // Nouvelle session : on reprend à la question 3.
    final q = ClintProgress(total: 4)..bindOrder(ids);
    await q.load();
    expect(q.resultOf('a'), ClintResult.first);
    expect(q.resultOf('b'), ClintResult.missed);
    expect(q.current, 2);
    expect(q.started, isTrue);
  });

  test('fin, score sur le total, 2e essai compté, remise à zéro', () async {
    final p = ClintProgress(total: 4)..bindOrder(ids);
    await p.record('a', ClintResult.first);
    await p.record('b', ClintResult.second);
    await p.record('c', ClintResult.missed);
    await p.record('d', ClintResult.first);
    expect(p.finished, isTrue);
    expect(p.score, 3);
    expect(p.firstTry, 2);
    expect(p.current, 4);
    // Une réponse déjà enregistrée n'est pas écrasée.
    await p.record('c', ClintResult.first);
    expect(p.resultOf('c'), ClintResult.missed);
    await p.reset();
    expect(p.started, isFalse);
    final q = ClintProgress(total: 4)..bindOrder(ids);
    await q.load();
    expect(q.started, isFalse);
  });

  test('sauvegarde illisible : on repart de zéro sans planter', () async {
    SharedPreferences.setMockInitialValues({ClintProgress.prefsKey: '{pas du json'});
    final p = ClintProgress(total: 4)..bindOrder(ids);
    await p.load();
    expect(p.started, isFalse);
  });
}

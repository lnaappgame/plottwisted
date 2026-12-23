import 'dart:async';
import 'dart:io';

import 'package:cine_devinette/clint/clint_data.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/clint/clint_island_screen.dart';
import 'package:cine_devinette/clint/clint_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _HangingHttpClient();
}

class _HangingHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('Url') || name.contains('open') || name.contains('get') || name.contains('post')) {
      return Completer<HttpClientRequest>().future;
    }
    return null;
  }
}

final _island = ClintIsland.parse(File(kClintAsset).readAsStringSync());

Widget _app(ClintProgress p, {String locale = 'fr', VoidCallback? onPop}) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(locale),
      home: Navigator(
        pages: [
          const MaterialPage(child: SizedBox()),
          MaterialPage(child: ClintIslandScreen(island: _island, progress: p)),
        ],
        onPopPage: (route, result) => route.didPop(result),
      ),
    );

Finder _k(String k) => find.byKey(ValueKey(k));

int _good(int q) => _island.questions[q].choicesFor('fr').answer;
int _bad(int q) => [0, 1, 2, 3].firstWhere((i) => i != _good(q));
int _bad2(int q) => [0, 1, 2, 3].firstWhere((i) => i != _good(q) && i != _bad(q));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final previous = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previous);
  });

  ClintProgress fresh() => ClintProgress(total: 40);

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
  }

  testWidgets('hommage, 1re erreur, 2e erreur, révélation, suivante', (tester) async {
    bigScreen(tester);
    final p = fresh();
    await tester.pumpWidget(_app(p));
    await tester.pumpAndSettle();
    expect(_k('clint-title'), findsOneWidget);
    expect(find.text('Commencer'), findsOneWidget);
    await tester.tap(_k('clint-start'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1/40'), findsOneWidget);
    expect(_k('clint-retry'), findsNothing);

    await tester.tap(_k('clint-choice-${_bad(0)}'));
    await tester.pump();
    expect(_k('clint-retry'), findsOneWidget);
    expect(find.text('Encore un essai'), findsOneWidget);
    expect(_k('clint-reveal'), findsNothing);

    await tester.tap(_k('clint-choice-${_bad2(0)}'));
    await tester.pump();
    expect(_k('clint-reveal'), findsOneWidget);
    expect(_k('clint-next'), findsOneWidget);
    expect(p.resultOf(_island.questions[0].id), ClintResult.missed);

    await tester.tap(_k('clint-next'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2/40'), findsOneWidget);
    expect(_k('clint-reveal'), findsNothing);
  });

  testWidgets('la révélation montre la question jouée, pas la suivante (relecture de Prime, 23/12)', (tester) async {
    bigScreen(tester);
    final p = fresh()..bindOrder([for (final q in _island.questions) q.id]);
    await tester.pumpWidget(_app(p));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-start'));
    await tester.pumpAndSettle();
    final q0 = _island.questions[0], q1 = _island.questions[1];
    expect(find.text('Question 1/40'), findsOneWidget);
    await tester.tap(_k('clint-choice-${_good(0)}'));
    await tester.pump();
    expect(p.current, 1, reason: 'la progression est déjà passée à la question 2');
    expect(find.text('Question 1/40'), findsOneWidget, reason: 'mais l\'écran montre toujours la 1re');
    expect(find.text('Question 2/40'), findsNothing);
    expect(find.text(q0.explanationFor('fr')), findsOneWidget, reason: 'explication de la 1re question');
    if (q1.explanationFor('fr') != q0.explanationFor('fr')) {
      expect(find.text(q1.explanationFor('fr')), findsNothing);
    }
    await tester.tap(_k('clint-next'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2/40'), findsOneWidget);
  });

  testWidgets('« Recommencer » demande une confirmation avant d\'effacer le score', (tester) async {
    bigScreen(tester);
    final p = fresh()..bindOrder([for (final q in _island.questions) q.id]);
    for (final q in _island.questions) {
      await p.record(q.id, ClintResult.first);
    }
    expect(p.finished, isTrue);
    await tester.pumpWidget(_app(p));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-review'));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-start')); // « Recommencer »
    await tester.pumpAndSettle();
    expect(_k('clint-restart-confirm'), findsOneWidget);
    await tester.tap(_k('clint-restart-cancel'));
    await tester.pumpAndSettle();
    expect(p.finished, isTrue, reason: 'Annuler garde le score');
    await tester.tap(_k('clint-start'));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-restart-confirm'));
    await tester.pumpAndSettle();
    expect(p.started, isFalse, reason: 'confirmé : le score est effacé');
  });

  test('le total suit le nombre réel de questions', () {
    final p = ClintProgress(total: 40)..bindOrder(['a', 'b', 'c']);
    expect(p.total, 3);
    p.record('a', ClintResult.first);
    p.record('b', ClintResult.missed);
    expect(p.finished, isFalse);
    p.record('c', ClintResult.second);
    expect(p.finished, isTrue);
    expect(p.score, 2);
  });

  testWidgets('bonne réponse du 1er coup ; au 2e coup après une erreur', (tester) async {
    bigScreen(tester);
    final p = fresh();
    await tester.pumpWidget(_app(p));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-start'));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-choice-${_good(0)}'));
    await tester.pump();
    expect(find.text('Bonne réponse !'), findsOneWidget);
    expect(p.resultOf(_island.questions[0].id), ClintResult.first);
    await tester.tap(_k('clint-next'));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-choice-${_bad(1)}'));
    await tester.pump();
    await tester.tap(_k('clint-choice-${_good(1)}'));
    await tester.pump();
    expect(p.resultOf(_island.questions[1].id), ClintResult.second);
    expect(p.score, 2);
  });

  testWidgets('reprise : « Reprendre (n/40) » ouvre la bonne question', (tester) async {
    bigScreen(tester);
    final p = fresh()..bindOrder([for (final q in _island.questions) q.id]);
    await p.record(_island.questions[0].id, ClintResult.first);
    await p.record(_island.questions[1].id, ClintResult.missed);
    await tester.pumpWidget(_app(p));
    await tester.pumpAndSettle();
    expect(find.text('Reprendre (2/40)'), findsOneWidget);
    await tester.tap(_k('clint-start'));
    await tester.pumpAndSettle();
    expect(find.text('Question 3/40'), findsOneWidget);
  });

  testWidgets('écran de fin : score, revoir l\'hommage, recommencer', (tester) async {
    bigScreen(tester);
    final p = fresh()..bindOrder([for (final q in _island.questions) q.id]);
    for (var i = 0; i < 40; i++) {
      await p.record(_island.questions[i].id, i < 30 ? ClintResult.first : ClintResult.missed);
    }
    await tester.pumpWidget(_app(p));
    await tester.pumpAndSettle();
    expect(find.text('Score : 30/40'), findsOneWidget);
    expect(_k('clint-back-map'), findsOneWidget);
    await tester.tap(_k('clint-review'));
    await tester.pumpAndSettle();
    expect(_k('clint-title'), findsOneWidget);
    expect(find.text('Recommencer'), findsOneWidget);
    await tester.tap(_k('clint-start'));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-restart-confirm')); // confirmation demandée par Prime (23/12)
    await tester.pumpAndSettle();
    expect(p.started, isFalse);
    expect(find.text('Commencer'), findsOneWidget);
  });

  testWidgets('fin de parcours : la dernière « Terminer » mène au score', (tester) async {
    bigScreen(tester);
    final p = fresh()..bindOrder([for (final q in _island.questions) q.id]);
    for (var i = 0; i < 39; i++) {
      await p.record(_island.questions[i].id, ClintResult.first);
    }
    await tester.pumpWidget(_app(p));
    await tester.pumpAndSettle();
    await tester.tap(_k('clint-start'));
    await tester.pumpAndSettle();
    expect(find.text('Question 40/40'), findsOneWidget);
    await tester.tap(_k('clint-choice-${_good(39)}'));
    await tester.pump();
    expect(find.text('Terminer'), findsOneWidget);
    await tester.tap(_k('clint-next'));
    await tester.pumpAndSettle();
    expect(find.text('Score : 40/40'), findsOneWidget);
  });

  testWidgets('chaque style se dessine (français et anglais), image absente = cadre neutre', (tester) async {
    bigScreen(tester);
    for (final loc in ['fr', 'en']) {
      final seen = <ClintStyle>{};
      for (var i = 0; i < 40; i++) {
        final q = _island.questions[i];
        if (!seen.add(q.style)) continue;
        final p = fresh()..bindOrder([q.id]);
        // Une progression à une seule question pour tomber sur chaque style.
        final solo = ClintIsland(tribute: _island.tribute, questions: [q]);
        await tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(loc),
          home: ClintIslandScreen(key: UniqueKey(), island: solo, progress: ClintProgress(total: 1)),
        ));
        await tester.pumpAndSettle();
        await tester.tap(_k('clint-start'));
        await tester.pumpAndSettle();
        final key = switch (q.style) {
          ClintStyle.enigme => 'clint-pitch',
          ClintStyle.storyboard => 'clint-storyboard', // les 12 images sont dans assets/ile_clint/ (721eebf)
          ClintStyle.cv => 'clint-cv',
          ClintStyle.annonce => 'clint-annonce',
          ClintStyle.casting => 'clint-casting',
          ClintStyle.chiffres => 'clint-chiffres',
        };
        expect(_k(key), findsOneWidget, reason: '${q.id} $loc');
        expect(tester.takeException(), isNull, reason: '${q.id} $loc');
        expect(p.started, isFalse);
      }
      expect(seen.length, 6);
    }
  });
}

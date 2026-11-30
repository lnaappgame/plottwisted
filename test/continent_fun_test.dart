// Mini-zones fun du Continent (Projet 1B, étape D) : questions, répartition
// entre les zones, rotation après une question ratée, écran du quiz.
import 'dart:convert';
import 'dart:io';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/fun_quiz.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/fun_view.dart';
import 'package:cine_devinette/data/puzzles_data.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Toutes les questions livrées, comme l'appli les lit (assets/fun/index.json).
FunQuiz _quiz() {
  final index = jsonDecode(File('assets/fun/index.json').readAsStringSync()) as Map<String, dynamic>;
  return FunQuiz.parse([for (final f in index['fichiers'] as List) File('assets/fun/$f').readAsStringSync()]);
}

ContinentData _data() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
      fun: _quiz(),
    );

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r"[^a-z0-9àâäéèêëîïôöùûüç]"), '');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('questions', () {
    test('les 60 questions du Choix absurde : 4 réponses, une seule juste, une révélation', () {
      final q = _quiz().of('absurde');
      expect(q, hasLength(60));
      expect(q.map((e) => e.id).toSet(), hasLength(60));
      for (final f in q) {
        expect(f.hasLang('fr'), isTrue, reason: f.id);
        expect(f.choices.toSet(), hasLength(4), reason: f.id);
        expect(f.reveal, isNotEmpty, reason: f.id);
        final qcm = f.qcmFor('fr');
        expect(qcm.choices[qcm.answer], f.choices[f.answer], reason: f.id);
        expect(f.qcmFor('fr').choices, qcm.choices, reason: 'ordre stable');
      }
      // La bonne réponse n'est pas toujours à la même place une fois mélangée.
      expect(q.map((f) => f.qcmFor('fr').answer).toSet().length, greaterThan(2));
    });

    test('aucune réponse n\'est le titre d\'une énigme de la v1 (le quiz ne souffle jamais une énigme)', () {
      final titles = {
        for (final w in kWorlds)
          for (final p in w.puzzles) ...[_norm(p.titleFor('fr')), _norm(p.titleFor('en'))]
      };
      final quiz = _quiz();
      for (final f in quiz.byKind.values.expand((l) => l)) {
        for (final c in [...f.choices, ...f.choicesEn]) {
          expect(titles.contains(_norm(c)), isFalse, reason: '${f.id} : « $c »');
        }
      }
    });

    test('lot Bêtisier de Cowork : 30 questions en français et en anglais, bien formées', () {
      final q = _quiz().of('betisier');
      expect(q, hasLength(30));
      for (final f in q) {
        expect(f.hasLang('fr'), isTrue, reason: f.id);
        expect(f.hasLang('en'), isTrue, reason: f.id);
        expect(f.choices.toSet(), hasLength(4), reason: f.id);
        expect(f.choicesEn.toSet(), hasLength(4), reason: f.id);
        expect(f.reveal, isNotEmpty, reason: f.id);
        expect(f.revealEn, isNotEmpty, reason: f.id);
        // Même place pour la bonne réponse en français et en anglais.
        expect(f.qcmFor('fr').answer, f.qcmFor('en').answer, reason: f.id);
      }
    });
  });

  group('répartition sur la carte', () {
    late ContinentData data;
    setUpAll(() => data = _data());

    test('Titres absurdes et Bêtisier : 5 cases par zone, réserves distinctes ; les Anecdotes restent « Bientôt »', () {
      final vues = <String>{};
      for (final (kind, perZone) in [('absurde', 15), ('betisier', 7)]) {
        final zones = data.map.zones.where((z) => z.funKind == kind).toList();
        expect(zones, hasLength(kind == 'absurde' ? 4 : 4), reason: kind);
        for (final z in zones) {
          final pool = data.funPools[z.id]!;
          expect(pool.length, greaterThanOrEqualTo(perZone), reason: z.nom);
          for (final q in pool) {
            expect(vues.add(q.id), isTrue, reason: 'question ${q.id} dans deux zones');
          }
          expect(data.riddleKeys[z.id], [for (var i = 0; i < 5; i++) 'fun:${z.id}:$i']);
          expect(data.isComingSoon(z), isFalse);
        }
      }
      for (final z in data.map.zones.where((z) => z.funKind == 'anecdotes')) {
        expect(data.isComingSoon(z), isTrue, reason: z.nom);
      }
      // 350 énigmes écrites + 140 Storyboards + 8 mini-zones fun × 5 questions.
      final rules = ContinentRules(map: data.map, riddleKeys: data.riddleKeys, statusOf: (_) => RiddleStatus.todo);
      expect(rules.totalStars, 350 + 140 + 40);
    });

    test('une question ratée cède sa place à la suivante de la réserve, et c\'est sauvegardé', () async {
      final z = data.map.zones.firstWhere((z) => z.funKind == 'absurde');
      final r = data.riddlesOf(z.id).first as FunZoneRiddle;
      final p = MapProgress();
      final first = r.questionAt(p.funTurnOf(r.key));
      p.setStatus(r.key, RiddleStatus.failed);
      p.advanceFunTurn(r.key);
      final second = r.questionAt(p.funTurnOf(r.key));
      expect(second.id, isNot(first.id));
      await p.flushSave();
      final q = MapProgress();
      await q.restore();
      expect(q.funTurnOf(r.key), 1);
      // Trouvée ensuite : la case compte son étoile.
      q.setStatus(r.key, RiddleStatus.found);
      expect(q.statusOf(r.key), RiddleStatus.found);
    });

    test('la conquête d\'une mini-zone fun ouvre ses voisines comme un Storyboard', () {
      final z = data.map.zones.firstWhere((z) => z.funKind == 'absurde' && z.regionId == 0);
      final rules = ContinentRules(
          map: data.map,
          riddleKeys: data.riddleKeys,
          statusOf: (k) => k.startsWith('fun:${z.id}:') ? RiddleStatus.found : RiddleStatus.todo,
          liftStartOrder: true);
      expect(rules.conquered, contains(z.id));
      expect(rules.starsIn(z.id), 5);
    });
  });

  group('écran du quiz', () {
    Future<void> pump(WidgetTester tester, FunRiddleView view) async {
      final save = SaveService();
      final settings = AppSettings(saveService: save)
        ..sfxOn = false
        ..vibrationsOn = false;
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(create: (_) => StreakState(saveService: save)),
          Provider(create: (_) => SoundService()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: view,
        ),
      ));
      await tester.pump();
    }

    FunRiddleView view(FunZoneRiddle r, FunQuestion q, List<(int, int)> results) => FunRiddleView(
          riddle: r,
          question: q,
          kind: 'absurde',
          count: 5,
          zoneName: 'Titres absurdes',
          onResult: (s, a) => results.add((s, a)),
          nextLabel: () => 'QUESTION SUIVANTE',
          onNext: () {},
          onBack: () {},
        );

    testWidgets('bonne réponse : 1 ★, la révélation et son anecdote', (tester) async {
      final data = _data();
      final z = data.map.zones.firstWhere((z) => z.funKind == 'absurde');
      final r = data.riddlesOf(z.id).first as FunZoneRiddle;
      final q = r.questionAt(0);
      final results = <(int, int)>[];
      await pump(tester, view(r, q, results));
      expect(find.text(q.question), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('funChoice:${q.qcmFor('fr').answer}')));
      await tester.pump();
      expect(results, [(RiddleStatus.found, 1)]);
      expect(find.byKey(const ValueKey('funReveal')), findsOneWidget);
      expect(find.textContaining('Le saviez-vous ?'), findsOneWidget);
      expect(find.text('QUESTION SUIVANTE'), findsOneWidget);
    });

    testWidgets('deux mauvaises réponses : ratée, la bonne réponse montrée', (tester) async {
      final data = _data();
      final z = data.map.zones.firstWhere((z) => z.funKind == 'absurde');
      final r = data.riddlesOf(z.id)[1] as FunZoneRiddle;
      final q = r.questionAt(0);
      final answer = q.qcmFor('fr').answer;
      final wrong = [for (var i = 0; i < 4; i++) if (i != answer) i];
      final results = <(int, int)>[];
      await pump(tester, view(r, q, results));
      await tester.tap(find.byKey(ValueKey('funChoice:${wrong[0]}')));
      await tester.pump();
      expect(find.byKey(const ValueKey('funFeedback')), findsOneWidget);
      expect(results, isEmpty);
      await tester.tap(find.byKey(ValueKey('funChoice:${wrong[1]}')));
      await tester.pump();
      expect(results, [(RiddleStatus.failed, 2)]);
      expect(find.text('Raté… la bonne réponse :'), findsOneWidget);
    });
  });
}

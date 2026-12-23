import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/answer_matching.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/logic/red_name_bonus.dart';
import 'package:cine_devinette/continent/ui/picto_view.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';

/// Les Storyboards sont un QCM : le bon titre + 3 pièges de pieges.json.
List<PictoRiddle> _pictos() => PictoRiddle.attachTraps(
      PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
      File('assets/pictos/pieges.json').readAsStringSync(),
    );

/// Les polices Google Fonts sont téléchargées à l'exécution : en test, la
/// requête reste en attente (au lieu d'échouer).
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

void main() {
  group('pieges.json', () {
    final pictos = PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync());
    final traps = (jsonDecode(File('assets/pictos/pieges.json').readAsStringSync()) as Map).cast<String, dynamic>();

    test('description des cases en anglais pour chaque Storyboard (indice et révélation en anglais)', () {
      for (final p in pictos) {
        expect(p.texteUs.trim(), isNotEmpty, reason: p.film);
        expect('→'.allMatches(p.texteUs).length, '→'.allMatches(p.texte).length, reason: p.film);
        expect(p.texteFor('en'), p.texteUs, reason: p.film);
        expect(p.texteFor('fr'), p.texte, reason: p.film);
        expect(p.texte.contains('(tu l'), isFalse, reason: '${p.film} : reste de relecture');
      }
    });

    test('141 Storyboards, chacun avec 3 pièges en français et 3 en anglais', () {
      expect(pictos, hasLength(141));
      expect(traps, hasLength(141));
      expect(traps.keys.toSet(), pictos.map((p) => p.film).toSet());
      for (final p in pictos) {
        final entry = (traps[p.film] as Map).cast<String, dynamic>();
        for (final lang in ['fr', 'en']) {
          final list = entry[lang] as List;
          expect(list, hasLength(kPictoTraps), reason: '${p.film} $lang');
          for (final t in list) {
            expect(t, isA<String>(), reason: '${p.film} $lang');
            expect((t as String).trim(), isNotEmpty, reason: '${p.film} $lang');
          }
        }
      }
    });

    test('aucun piège n\'est la réponse (sans accents ni casse), ni un doublon, ni la même saga', () {
      for (final p in pictos) {
        final entry = (traps[p.film] as Map).cast<String, dynamic>();
        final answers = {normalizeAnswer(p.titre), normalizeAnswer(p.titreUs)}..remove('');
        for (final lang in ['fr', 'en']) {
          final list = [for (final t in entry[lang] as List) t as String];
          final seen = <String>{};
          for (final t in list) {
            final key = normalizeAnswer(t);
            expect(answers.contains(key), isFalse, reason: '${p.film} $lang : « $t » est la réponse');
            expect(seen.add(key), isTrue, reason: '${p.film} $lang : « $t » en double');
            for (final a in [p.titre, p.titreUs]) {
              expect(RedNameBonus.sameFranchise(t, a), isFalse, reason: '${p.film} $lang : « $t » même saga que « $a »');
            }
          }
        }
      }
    });

    test('les pièges varient d\'un Storyboard à l\'autre (un piège sert à 2 Storyboards au plus)', () {
      for (final lang in ['fr', 'en']) {
        final uses = <String, List<String>>{};
        traps.forEach((film, entry) {
          for (final t in (entry as Map)[lang] as List) {
            uses.putIfAbsent(normalizeAnswer(t as String), () => []).add(film);
          }
        });
        final overused = uses.entries.where((e) => e.value.length > 2).map((e) => '${e.key} ${e.value}');
        expect(overused, isEmpty, reason: lang);
      }
    });
  });

  group('QCM', () {
    test('4 réponses, ordre mélangé mais stable, même place en français et en anglais', () {
      final pictos = _pictos();
      final slots = List<int>.filled(4, 0);
      for (final p in pictos) {
        final fr = p.qcmFor('fr');
        final en = p.qcmFor('en');
        expect(fr.choices, hasLength(4), reason: p.film);
        expect(en.choices, hasLength(4), reason: p.film);
        expect(fr.choices[fr.answer], p.titre, reason: p.film);
        expect(en.choices[en.answer], p.titleFor('en'), reason: p.film);
        expect(en.answer, fr.answer, reason: p.film);
        expect(p.qcmFor('fr').choices, fr.choices, reason: '${p.film} : même ordre à chaque ouverture');
        expect(fr.choices.toSet(), hasLength(4), reason: p.film);
        slots[fr.answer]++;
      }
      // La bonne réponse n'est pas toujours au même endroit.
      for (final n in slots) {
        expect(n, greaterThan(15), reason: '$slots');
      }
    });

    test('un film sans pièges dans le fichier reçoit 3 titres d\'autres Storyboards', () {
      final base = PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync());
      final list = PictoRiddle.attachTraps(base, '{}');
      final alien = list.firstWhere((p) => p.film == 'alien');
      expect(alien.traps, hasLength(3));
      expect(alien.trapsUs, hasLength(3));
      expect(alien.traps, isNot(contains('Alien')));
      expect(PictoRiddle.attachTraps(base, '{}').firstWhere((p) => p.film == 'alien').traps, alien.traps);
    });

    test('MapProgress garde un Storyboard commencé, et l\'oublie une fois fini', () {
      final progress = MapProgress();
      const key = 'picto:alien';
      progress.setQcm(key, const PictoQcmState(hit: [2], hint: true));
      final restored = MapProgress()..applyJson(jsonDecode(jsonEncode(progress.toJson())) as Map<String, dynamic>);
      expect(restored.qcmOf(key).hit, [2]);
      expect(restored.qcmOf(key).hint, isTrue);
      restored.setStatus(key, RiddleStatus.failed, attempts: 2);
      expect(restored.qcmOf(key).isEmpty, isTrue);
      progress.dispose();
      restored.dispose();
    });
  });

  group('Écran du Storyboard', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<({GameState game, List<(int, int)> results, List<PictoQcmState> states, PictoRiddle picto})> pump(
        WidgetTester tester,
        {String locale = 'fr'}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final previous = HttpOverrides.current;
      HttpOverrides.global = _NoNetwork();
      addTearDown(() => HttpOverrides.global = previous);
      final save = SaveService();
      final settings = AppSettings(saveService: save)
        ..sfxOn = false
        ..vibrationsOn = false;
      final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
      final picto = _pictos().firstWhere((p) => p.film == 'oiseaux');
      final results = <(int, int)>[];
      final states = <PictoQcmState>[];
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider(create: (_) => StreakState(saveService: save)),
          Provider(create: (_) => SoundService()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(locale),
          home: PictoRiddleView(
            riddle: PictoZoneRiddle(0, picto),
            count: 5,
            zoneName: 'Storyboard · 1',
            onResult: (s, a) => results.add((s, a)),
            onStateChanged: states.add,
            nextLabel: () => 'SUITE',
            onNext: () {},
            onBack: () {},
          ),
        ),
      ));
      await tester.pump();
      return (game: game, results: results, states: states, picto: picto);
    }

    Future<void> tapChoice(WidgetTester tester, int i) async {
      final f = find.byKey(ValueKey('pictoChoice:$i'));
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pump();
    }

    testWidgets('4 réponses à toucher, plus de clavier ; piège barré puis bonne réponse = trouvée en 2 essais',
        (tester) async {
      final s = await pump(tester);
      final qcm = s.picto.qcmFor('fr');
      expect(find.byType(TextField), findsNothing);
      for (final c in qcm.choices) {
        expect(find.text(c.toUpperCase()), findsOneWidget);
      }
      final trap = qcm.answer == 0 ? 1 : 0;
      await tapChoice(tester, trap);
      expect(find.byKey(const ValueKey('pictoTrapTag')), findsOneWidget);
      expect(find.text('PIÈGE !'), findsOneWidget);
      expect(find.text('Piège ! Plus qu\'un essai.'), findsOneWidget);
      expect(s.states.last.hit, [trap]);
      await tapChoice(tester, qcm.answer);
      expect(s.results, [(RiddleStatus.found, 2)]);
      expect(find.text('Bien rattrapé ! +1 ★'), findsOneWidget);
    });

    testWidgets('la consigne annonce les 2 essais avant le premier piège (FR et EN)', (tester) async {
      await pump(tester);
      expect(find.text('Quel film racontent ces images ? 2 essais.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, locale: 'en');
      expect(find.text('Which movie do these pictures tell? 2 tries.'), findsOneWidget);
    });

    testWidgets('après un premier piège, la consigne dit « Encore un essai » (FR et EN)', (tester) async {
      for (final locale in ['fr', 'en']) {
        await tester.pumpWidget(const SizedBox());
        final s = await pump(tester, locale: locale);
        final qcm = s.picto.qcmFor(locale);
        await tapChoice(tester, qcm.answer == 0 ? 1 : 0);
        final expected = locale == 'fr'
            ? 'Quel film racontent ces images ? Encore un essai.'
            : 'Which movie do these pictures tell? One more try.';
        expect(find.text(expected), findsOneWidget);
        expect(find.textContaining('2 essais'), findsNothing);
        expect(find.textContaining('2 tries'), findsNothing);
      }
    });

    testWidgets('deux pièges : le Storyboard est raté, la bonne réponse est montrée', (tester) async {
      final s = await pump(tester);
      final qcm = s.picto.qcmFor('fr');
      final wrong = [for (var i = 0; i < 4; i++) if (i != qcm.answer) i];
      await tapChoice(tester, wrong[0]);
      await tapChoice(tester, wrong[1]);
      expect(s.results, [(RiddleStatus.failed, 2)]);
      expect(find.text('Raté… c\'était :'), findsOneWidget);
      expect(find.byKey(const ValueKey('pictoReveal')), findsOneWidget);
    });

    testWidgets('joker « Retirer 2 pièges » : il ne reste que 2 réponses, la bonne en fait partie', (tester) async {
      final s = await pump(tester, locale: 'en');
      s.game.grantJokers(eliminate: 1);
      await tester.pump();
      final before = s.game.eliminateCount;
      final joker = find.byKey(const ValueKey('pictoJoker:eliminate'));
      await tester.ensureVisible(joker);
      await tester.tap(joker);
      await tester.pump();
      await tester.pump();
      expect(s.game.eliminateCount, before - 1);
      final cut = s.states.last.cut;
      expect(cut, hasLength(2));
      expect(cut, isNot(contains(s.picto.qcmFor('en').answer)));
      await tapChoice(tester, s.picto.qcmFor('en').answer);
      expect(s.results, [(RiddleStatus.found, 1)]);
      expect(find.text('First try! +1 ★'), findsOneWidget);
      // Sauvegarde différée de GameState (600 ms).
      await tester.pump(const Duration(seconds: 1));
    });
  });
}

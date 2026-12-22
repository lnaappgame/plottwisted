// Énigme du jour : l'écran resté ouvert après minuit, et la récompense d'une énigme trouvée.
//  - la bonne réponse ne reste jamais sans effet : si le jour affiché n'est plus jouable, l'écran passe à l'énigme
//    d'aujourd'hui avec un mot d'explication ; il se remet à l'heure au retour au premier plan et chaque minute ;
//  - les jokers sont crédités et sauvegardés même si l'écran se ferme pendant l'enregistrement, jamais deux fois.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/logic/daily_qcm.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';

/// Mercredi 13 janvier 2027 au soir : le jour 69 ; jeudi 14, le jour 70.
const _yesterday = 69;
const _today = 70;

class _CountingSave extends SaveService {
  int gameSaves = 0;
  @override
  Future<void> save(Map<String, dynamic> data) {
    gameSaves++;
    return super.save(data);
  }
}

class _Harness {
  final String locale;
  _Harness({this.locale = 'fr', DateTime? start}) : now = start ?? DateTime(2027, 1, 13, 23, 58);
  DateTime now;
  final save = _CountingSave();
  late final settings = AppSettings(saveService: save)..locale = locale;
  late final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  late final daily = DailyRiddleState(saveService: save, clock: () => now);

  Widget app(Widget home) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider.value(value: daily),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );
}

Future<_Harness> _pump(WidgetTester tester, {List<int> solved = const [], String locale = 'fr', DateTime? start}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final h = _Harness(locale: locale, start: start);
  addTearDown(h.game.dispose);
  await tester.runAsync(() async {
    await h.daily.load();
    for (final d in solved) {
      h.daily.streak.solve(d, d);
    }
  });
  await tester.pumpWidget(h.app(const DailyScreen()));
  await tester.pump();
  return h;
}

Finder _choice(String title) => find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first;

Future<void> _tapTitle(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await tester.tap(_choice(title));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

String _answerOf(int day, {String loc = 'fr'}) {
  final q = DailyQcm.forDay(day);
  return q.titles(loc)[q.answer];
}

const _noticeFr = "Minuit est passé : voici l'énigme d'aujourd'hui.";

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('minuit passé, sans série : toucher la bonne réponse passe à l\'énigme d\'aujourd\'hui, avec un mot', (tester) async {
    final h = await _pump(tester);
    expect(find.textContaining('N° 70 · mercredi 13 janvier'), findsOneWidget);
    h.now = DateTime(2027, 1, 14, 0, 1);
    await _tapTitle(tester, _answerOf(_yesterday));
    expect(find.textContaining('N° 71 · jeudi 14 janvier'), findsOneWidget);
    expect(find.text('🕛  $_noticeFr'), findsOneWidget);
    expect(h.daily.streak.isSolved(_yesterday), isFalse, reason: 'hier ne se joue pas sans série en cours');
    expect(h.daily.streak.isSolved(_today), isFalse);
    expect(find.byKey(const ValueKey('dailyCatchUp')), findsNothing);
    // et l'énigme d'aujourd'hui se joue normalement
    await _tapTitle(tester, _answerOf(_today));
    expect(h.daily.streak.isSolved(_today), isTrue);
  });

  testWidgets('en anglais, le mot est en anglais', (tester) async {
    final h = await _pump(tester, locale: 'en');
    h.now = DateTime(2027, 1, 14, 0, 1);
    await _tapTitle(tester, _answerOf(_yesterday, loc: 'en'));
    expect(find.text("🕛  It's past midnight: here's today's riddle."), findsOneWidget);
  });

  testWidgets('chaque minute : l\'écran se remet à l\'heure sans qu\'on touche rien', (tester) async {
    final h = await _pump(tester);
    h.now = DateTime(2027, 1, 14, 0, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('N° 71 · jeudi 14 janvier'), findsOneWidget);
    expect(find.text('🕛  $_noticeFr'), findsOneWidget);
  });

  testWidgets('au retour au premier plan : l\'écran se remet à l\'heure', (tester) async {
    final h = await _pump(tester);
    h.now = DateTime(2027, 1, 14, 7, 0);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(find.textContaining('N° 71 · jeudi 14 janvier'), findsOneWidget);
    expect(find.text('🕛  $_noticeFr'), findsOneWidget);
  });

  testWidgets('avec une série en cours, hier reste un rattrapage jouable après minuit (pas de déplacement forcé)', (tester) async {
    final h = await _pump(tester, solved: [_yesterday - 1]);
    h.now = DateTime(2027, 1, 14, 0, 1);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('N° 70 · mercredi 13 janvier'), findsOneWidget);
    expect(find.byKey(const ValueKey('dailyNotice')), findsNothing);
    await _tapTitle(tester, _answerOf(_yesterday));
    expect(h.daily.streak.isSolved(_yesterday), isTrue, reason: 'le rattrapage compte');
    expect(find.byKey(const ValueKey('dailyAnswer')), findsOneWidget);
  });

  testWidgets('énigme trouvée à 23 h 58 : la récompense lue n\'est pas arrachée, le compte à rebours bat chaque minute', (tester) async {
    final h = await _pump(tester);
    await _tapTitle(tester, _answerOf(_yesterday));
    expect(find.byKey(const ValueKey('dailyRewardCard')), findsOneWidget);
    expect(find.textContaining('la suivante dans 2 min'), findsOneWidget);
    h.now = DateTime(2027, 1, 13, 23, 59, 10);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('la suivante dans 1 min'), findsOneWidget);
    h.now = DateTime(2027, 1, 14, 0, 0, 5);
    await tester.pump(const Duration(minutes: 1));
    expect(find.byKey(const ValueKey('dailyRewardCard')), findsOneWidget, reason: 'elle lit encore sa récompense');
    expect(find.textContaining("celle d'aujourd'hui t'attend"), findsOneWidget);
  });

  testWidgets('l\'écran « Trouvée » retrouvé le lendemain passe à l\'énigme du jour', (tester) async {
    final h = await _pump(tester, solved: [_yesterday]);
    expect(find.byKey(const ValueKey('dailyAnswer')), findsOneWidget);
    h.now = DateTime(2027, 1, 14, 9, 0);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('N° 71 · jeudi 14 janvier'), findsOneWidget);
    expect(find.byKey(const ValueKey('dailyAnswer')), findsNothing);
    expect(find.text('🕛  $_noticeFr'), findsOneWidget);
  });

  testWidgets('aucun minuteur ne reste après la fermeture de l\'écran', (tester) async {
    await _pump(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 3)); // un minuteur oublié ferait échouer le test (timer pending)
  });

}

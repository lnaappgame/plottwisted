import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:cine_devinette/data/soiree_data.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/soiree_party_screen.dart';
import 'package:cine_devinette/screens/soiree_setup_screen.dart';
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/soiree/party_clock.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/theme/app_theme.dart';

import 'support/app_fonts.dart';

/// Petit téléphone (360 × 640) et texte agrandi : rien ne doit déborder.
Future<void> _pump(WidgetTester tester, Widget home, {String locale = 'fr'}) async {
  await tester.binding.setSurfaceSize(const Size(360, 640));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final saveService = SaveService();
  final settings = AppSettings(saveService: saveService)
    ..locale = locale
    ..sfxOn = false
    ..vibrationsOn = false;
  final game = GameState(adService: AdService(), saveService: saveService, settings: settings);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: game),
        Provider(create: (_) => SoundService()),
      ],
      child: MaterialApp(
        theme: buildAppTheme(isLight: false),
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  expect(finder, findsOneWidget, reason: key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 50));
  expect(tester.takeException(), isNull, reason: 'après $key');
}

PartyConfig _config(
        {required int teams,
        PartyMode mode = PartyMode.family,
        GmMode gm = GmMode.rotating,
        String locale = 'fr',
        int seed = 2024}) =>
    PartyConfig(
      mode: mode,
      players: teams * 2 + (gm == GmMode.dedicated ? 1 : 0),
      teams: [
        for (var t = 0; t < teams; t++) PartyTeam(['Les Rouges', 'Les Bleus', 'Les Verts', 'Les Jaunes'][t], t),
      ],
      gm: gm,
      seed: seed,
      locale: locale,
    );

void main() {
  // Polices embarquées chargées d'avance (pt2-fusion) : voir support/app_fonts.dart.
  setUpAll(preloadAppFonts);

  testWidgets('configuration : un seul téléphone : le MJ tient le téléphone, 3 joueurs minimum, puis lancement', (tester) async {
    await _pump(tester, const SoireeSetupScreen());
    expect(find.text('POUR QUI ?'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyRulesJudging')), findsOneWidget, reason: 'règle de validation annoncée');
    // Par défaut : chacun son téléphone (joueurs et MJ décidés dans le salon).
    expect(find.byKey(const ValueKey('partyCreate')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyPlayersPlus')), findsNothing);
    await _tap(tester, 'partyLink:single');
    expect(find.byKey(const ValueKey('partyGm:dedicated')), findsNothing, reason: 'plus de choix de MJ');
    expect(find.byKey(const ValueKey('partyGm:rotating')), findsNothing, reason: 'plus de MJ tournant');
    expect(find.byKey(const ValueKey('partyGmAlways')), findsOneWidget, reason: 'le MJ tient le téléphone');
    expect(find.byKey(const ValueKey('partyMin3Rule')), findsOneWidget, reason: '3 joueurs minimum, dont un MJ');
    await _tap(tester, 'partyTeams:4');
    await _tap(tester, 'partyPlayersPlus'); // 4 équipes : 5 joueurs au minimum (MJ compris)
    await _tap(tester, 'partyMode:friends');
    await _tap(tester, 'partyStart');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('partyRoundName')), findsOneWidget);
    expect(find.text('LE PITCH'), findsOneWidget);
    expect(find.textContaining('Bonus : +1'), findsOneWidget, reason: 'mode Amis : règle du bonus annoncée');
    expect(tester.takeException(), isNull);
  });

  testWidgets('une soirée complète à 2 équipes sur un seul téléphone, puis revanche', (tester) async {
    final config = _config(teams: 2);
    final plan = PartyPlan.build(kSoireeEssai, config);
    await _pump(tester, SoireePartyScreen(config: config, clock: ManualPartyClock(0)));

    // Manche 1 : Le Pitch.
    await _tap(tester, 'partyGo');
    expect(find.byKey(const ValueKey('partyBuzzer0')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyBuzzer1')), findsOneWidget);
    await _tap(tester, 'partyBuzzer0');
    expect(find.text('🔔 À Les Rouges de répondre !'), findsOneWidget);
    expect(find.text('En cas de doute, le maître du jeu tranche.'), findsOneWidget);
    // La réponse n'apparaît que tant que le MJ garde le doigt appuyé.
    final answer = '${plan.pitches.first.answer} (${plan.pitches.first.year})';
    expect(find.text(answer), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('partyHold')));
    await tester.pump();
    final hold = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('partyHold'))));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text(answer), findsOneWidget);
    await hold.up();
    await tester.pump();
    expect(find.text(answer), findsNothing);
    await _tap(tester, 'partyRight');
    expect(find.text('Les Rouges · 3'), findsOneWidget, reason: 'buzz au premier mot : 3 points');
    await _tap(tester, 'partyNext');
    for (var i = 1; i < plan.pitches.length; i++) {
      await _tap(tester, 'partySkip');
      await _tap(tester, 'partyNext');
    }

    // Manche 2 : Choix absurde.
    expect(find.text('CHOIX ABSURDE'), findsOneWidget);
    await _tap(tester, 'partyGo');
    for (var i = 0; i < plan.choices.length; i++) {
      await _tap(tester, 'partyIAmReader');
      expect(find.text('Question d\'essai'), findsOneWidget);
      await _tap(tester, 'partyShowKeys');
      await _tap(tester, 'partyChoice${plan.choices[i].correct}');
      expect(find.textContaining('Bonne réponse !'), findsOneWidget);
      await _tap(tester, 'partyNext');
    }

    // Manche 3 : Ping-pong.
    expect(find.text('PING-PONG'), findsOneWidget);
    await _tap(tester, 'partyGo');
    expect(find.byKey(const ValueKey('partyCountdown')), findsOneWidget);
    await _tap(tester, 'partyRight'); // Les Rouges citent un film
    await _tap(tester, 'partyWrong'); // Les Bleus sèchent
    expect(find.text('Point pour Les Rouges ! +3'), findsOneWidget);
    expect(find.text('LISTE DE RÉFÉRENCE'), findsOneWidget);
    expect(find.text('Liste indicative : c\'est le maître du jeu (ou l\'équipe adverse) qui tranche.'), findsOneWidget);
    await _tap(tester, 'partyNext');
    for (var i = 1; i < plan.themes.length; i++) {
      await _tap(tester, 'partyStopTheme');
      await _tap(tester, 'partyNext');
    }

    // Finale « Double twist ».
    expect(find.text('DOUBLE TWIST'), findsOneWidget);
    await _tap(tester, 'partyGo');
    await _tap(tester, 'partyBuzzer1');
    expect(find.text('En cas de doute, le maître du jeu tranche.'), findsOneWidget);
    await _tap(tester, 'partyRight');
    expect(find.textContaining('Qui se cache derrière'), findsOneWidget);
    await _tap(tester, 'partyRight');
    await _tap(tester, 'partyNext');
    for (var i = 1; i < plan.finals.length; i++) {
      await _tap(tester, 'partySkip');
      await _tap(tester, 'partyNext');
    }

    // Fin : Les Rouges 3 + 4 + 3 = 10, Les Bleus 4 + 5 + 5 = 14.
    expect(find.text('FIN DE LA SOIRÉE'), findsOneWidget);
    expect(find.text('🏆 Victoire : Les Bleus !'), findsOneWidget);
    await _tap(tester, 'partyRematch');
    expect(find.text('LE PITCH'), findsOneWidget);
  });

  testWidgets('4 équipes en anglais avec un MJ dédié : buzzers dans les coins, lecteur = MJ', (tester) async {
    // Une graine dont le premier pitch affiche un nom rouge (bonus possible).
    PartyConfig config(int seed) =>
        _config(teams: 4, gm: GmMode.dedicated, mode: PartyMode.friends, locale: 'en', seed: seed);
    final seed = [for (var s = 1; s < 100; s++) s]
        .firstWhere((s) => PartyPlan.build(kSoireeEssai, config(s)).pitches.first.hasBonus);
    final plan = PartyPlan.build(kSoireeEssai, config(seed));
    await _pump(tester, SoireePartyScreen(config: config(seed), clock: ManualPartyClock(0)), locale: 'en');
    expect(find.text('THE PITCH'), findsOneWidget);
    await _tap(tester, 'partyGo');
    for (var t = 0; t < 4; t++) {
      expect(find.byKey(ValueKey('partyBuzzer$t')), findsOneWidget);
    }
    await _tap(tester, 'partyBuzzer2');
    expect(find.text('The game master judges.'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyBonus')), findsOneWidget, reason: 'mode Amis : bonus du nom rouge');
    await _tap(tester, 'partyBonus');
    await _tap(tester, 'partyRight');
    expect(find.text('Les Verts · 4'), findsOneWidget, reason: '3 points + 1 de bonus');
    await _tap(tester, 'partyNext');
    for (var i = 1; i < plan.pitches.length; i++) {
      await _tap(tester, 'partySkip');
      await _tap(tester, 'partyNext');
    }
    expect(find.text('ABSURD CHOICE'), findsOneWidget);
    await _tap(tester, 'partyGo');
    expect(find.text('The game master takes the phone.'), findsOneWidget);
    // Quitter en cours de partie demande confirmation.
    await _tap(tester, 'partyQuit');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Leave the party?'), findsOneWidget);
  });
}

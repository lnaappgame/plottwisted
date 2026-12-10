import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:cine_devinette/data/soiree_data.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/soiree_join_screen.dart';
import 'package:cine_devinette/screens/soiree_room_screen.dart';
import 'package:cine_devinette/screens/soiree_setup_screen.dart';
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_connected_transport.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_room.dart';
import 'package:cine_devinette/soiree/party_room_session.dart';
import 'package:cine_devinette/soiree/party_rounds.dart';
import 'package:cine_devinette/soiree/party_rules.dart';
import 'package:cine_devinette/theme/app_theme.dart';
import 'package:cine_devinette/widgets/party_dice.dart';

import 'support/app_fonts.dart';
import 'support/memory_room_backend.dart';

/// Garde les évènements de mesure du mode Soirée.
class _Analytics extends AnalyticsService {
  final List<String> events = [];

  @override
  Future<void> logPartyStart({required String mode, required int teams, required int players, required bool family}) async =>
      events.add('party_start mode=$mode teams=$teams players=$players');

  @override
  Future<void> logPartyJoin({required String via}) async => events.add('party_join via=$via');
}

/// Petit téléphone (360 × 640) et texte agrandi : rien ne doit déborder.
Future<void> _pump(WidgetTester tester, Widget home, {AnalyticsService? analytics}) async {
  await tester.binding.setSurfaceSize(const Size(360, 640));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final saveService = SaveService();
  final settings = AppSettings(saveService: saveService)
    ..locale = 'fr'
    ..sfxOn = false
    ..vibrationsOn = false;
  final game = GameState(adService: AdService(), saveService: saveService, settings: settings, analytics: analytics);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: game),
        Provider(create: (_) => SoundService()),
      ],
      child: MaterialApp(
        theme: buildAppTheme(isLight: false),
        locale: const Locale('fr'),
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

/// Laisse passer le « réseau » (notifications et transactions en mémoire).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(Duration.zero);
  }
}

/// Attend une future du salon en mémoire en faisant avancer le test (dans
/// un testWidgets, on ne l'attend jamais directement).
Future<T> _drive<T>(WidgetTester tester, Future<T> future) async {
  var done = false;
  late T value;
  Object? error;
  future.then((v) {
    value = v;
    done = true;
  }, onError: (Object e) {
    error = e;
    done = true;
  });
  for (var i = 0; i < 60 && !done; i++) {
    await tester.pump(Duration.zero);
  }
  if (!done) throw StateError('opération du salon jamais terminée');
  if (error != null) throw error!;
  return value;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  expect(finder, findsOneWidget, reason: key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
  expect(tester.takeException(), isNull, reason: 'après $key');
}

/// Laisse finir un changement d'écran (animation de la route).
Future<void> _nav(WidgetTester tester) async {
  await _settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  await _settle(tester);
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.enterText(finder, text);
  await _settle(tester);
}

/// Un téléphone piloté par le test (hors écran).
class _Phone {
  _Phone(this.backend, this.session);
  final MemoryRoomBackend backend;
  final PartyRoomSession session;
  PartyEngine? engine;
  ConnectedPartyTransport? transport;

  PartyEngine get e => engine!;

  void open() {
    transport = session.openGame();
    engine = PartyEngine.fromContent(kSoireeEssai, session.room.config, transport!,
        teamSizes: [for (var t = 0; t < session.room.config.teamCount; t++) session.membersOfTeam(t).length]);
    transport!.attach(engine!);
  }

  /// Tout s'arrête tout de suite (minuteries et abonnements). On n'attend
  /// pas la fin des abonnements : dans un testWidgets, elle ne vient jamais.
  void dispose() {
    unawaited(engine?.dispose());
    unawaited(transport?.close());
    unawaited(session.dispose());
  }
}

/// Le salon : un hôte piloté par le test, des invités, et le téléphone
/// affiché à l'écran. Tous partagent l'horloge du serveur en mémoire.
class _Table {
  _Table(this.server);
  final MemoryRoomServer server;
  final List<_Phone> phones = [];

  _Phone get host => phones.first;

  static Future<_Table> create(WidgetTester tester, {PartyMode mode = PartyMode.friends}) async {
    final table = _Table(MemoryRoomServer());
    final b = table.server.phone('host');
    final s = await _drive(
      tester,
      PartyRoomSession.create(
        backend: b,
        hostName: 'Damien',
        mode: mode,
        teams: const [PartyTeam('Les Rouges', 0), PartyTeam('Les Bleus', 1)],
        locale: 'fr',
        localNowMs: b.localNowMs,
      ),
    );
    table.phones.add(_Phone(b, s));
    return table;
  }

  String get code => host.session.code;

  Future<PartyRoomSession> join(WidgetTester tester, String uid, String name) async {
    final b = server.phone(uid);
    final r = await _drive(tester, PartyRoomSession.join(backend: b, code: code, name: name, localNowMs: b.localNowMs));
    expect(r.error, isNull);
    return r.session!;
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    for (final p in phones) {
      p.dispose();
    }
    await _settle(tester);
  }
}

void main() {
  // Polices embarquées chargées d'avance (pt2-fusion) : voir support/app_fonts.dart.
  setUpAll(preloadAppFonts);

  testWidgets('créer une soirée : le code en grand, les joueurs qui arrivent, puis le buzzer', (tester) async {
    final server = MemoryRoomServer();
    final hostBackend = server.phone('host');
    final analytics = _Analytics();
    await _pump(tester, SoireeSetupScreen(connect: () async => hostBackend), analytics: analytics);
    expect(find.byKey(const ValueKey('partyCreate')), findsOneWidget);
    await _type(tester, 'partyHostName', 'Damien');
    await _tap(tester, 'partyMode:friends');
    await _tap(tester, 'partyCreate');
    await _nav(tester);
    final code = server.rooms.keys.single;
    expect(PartyRoomCode.isValid(code), isTrue);
    expect(find.text(code), findsOneWidget);
    expect(find.text('Damien (toi)'), findsOneWidget);
    expect(find.text('1 joueur'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyRulesJudging')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyRoomQr')), findsOneWidget, reason: 'QR code du salon');

    // Deux joueurs arrivent avec le code.
    final table = _Table(server);
    for (final (uid, name) in [('g1', 'Lina'), ('g2', 'Paul')]) {
      final b = server.phone(uid);
      final r = await _drive(tester, PartyRoomSession.join(backend: b, code: code.toLowerCase(), name: name));
      table.phones.add(_Phone(b, r.session!));
    }
    await _settle(tester);
    expect(find.text('Lina'), findsOneWidget);
    expect(find.text('Paul'), findsOneWidget);
    expect(find.text('3 joueurs'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyRoomGm')), findsOneWidget, reason: 'qui est le maître du jeu ?');

    // Lancement : le carton de la manche 1 (règles en puces), puis le pitch.
    await _tap(tester, 'partyRoomStart');
    expect(find.text('LE PITCH'), findsOneWidget);
    expect(analytics.events, ['party_start mode=connected teams=2 players=3']);
    for (final p in table.phones) {
      p.open();
    }
    await _settle(tester);
    await _tap(tester, 'partyGo');
    expect(find.byKey(const ValueKey('partyPitch')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyCommandBar')), findsOneWidget, reason: 'le MJ a sa barre de commandes');
    expect(table.phones.first.e.stage, PartyStage.round1);
    // Lina (Les Rouges) buzze sur son téléphone : le MJ valide sur le sien.
    table.phones.first.e.buzz(0);
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyRight')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyJudgeCall')), findsOneWidget);
    await _tap(tester, 'partyRight');
    expect(find.textContaining('Les Rouges : +'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyNext')), findsOneWidget, reason: 'le MJ mène la partie');
    expect(tester.takeException(), isNull);

    await table.dispose(tester);
    expect(server.rooms[code]?['status'], 'ended', reason: 'l\'hôte parti, la soirée est close');
  });

  testWidgets('rejoindre : code inconnu, puis le bon code et le choix de l\'équipe', (tester) async {
    final table = await _Table.create(tester);
    final guest = table.server.phone('g1');
    final analytics = _Analytics();
    await _pump(tester, SoireeJoinScreen(connect: () async => guest), analytics: analytics);
    await _type(tester, 'partyJoinName', 'Lina');
    await _type(tester, 'partyJoinCode', 'zzzz');
    await _settle(tester);
    expect(find.text('ZZZZ'), findsOneWidget, reason: 'majuscules');
    await _tap(tester, 'partyJoinGo');
    expect(find.text('Aucune soirée avec ce code.'), findsOneWidget);
    await _type(tester, 'partyJoinCode', table.code.toLowerCase());
    await _settle(tester);
    await _tap(tester, 'partyJoinGo');
    await _nav(tester);
    expect(find.text(table.code), findsOneWidget);
    expect(find.text('Lina (toi)'), findsOneWidget);
    expect(find.text('En attente du lancement par Damien…'), findsOneWidget);
    expect(analytics.events, ['party_join via=code']);
    // Lina arrive chez Les Rouges (l'équipe la moins remplie, le MJ n'en a pas), puis change.
    expect(table.server.players[table.code]!['g1']!['team'], 0);
    await _tap(tester, 'partyRoomTeam1');
    expect(table.server.players[table.code]!['g1']!['team'], 1);
    await table.dispose(tester);
  });

  testWidgets('choix de la soirée : Noël verrouillé avant le 18 décembre, l\'id de la soirée dans le salon', (tester) async {
    final server = MemoryRoomServer();
    final hostBackend = server.phone('host');
    await _pump(tester, SoireeSetupScreen(connect: () async => hostBackend, now: () => DateTime(2026, 11, 21)));
    for (final id in ['soiree-1', 'soiree-2', 'soiree-3', 'noel']) {
      expect(find.byKey(ValueKey('partyContent:$id')), findsOneWidget, reason: id);
    }
    // Noël reste visible, avec sa date, mais ne se choisit pas.
    expect(find.text('Disponible le 18 décembre'), findsOneWidget);
    await _tap(tester, 'partyContent:noel');
    await _type(tester, 'partyHostName', 'Damien');
    await _tap(tester, 'partyContent:soiree-2');
    await _tap(tester, 'partyCreate');
    await _nav(tester);
    expect(server.rooms.values.single['content'], 'soiree-2');
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('choix de la soirée : Noël se joue à partir du 18 décembre (date locale)', (tester) async {
    final server = MemoryRoomServer();
    final hostBackend = server.phone('host');
    await _pump(tester, SoireeSetupScreen(connect: () async => hostBackend, now: () => DateTime(2026, 12, 18)));
    expect(find.text('Disponible le 18 décembre'), findsNothing);
    await _type(tester, 'partyHostName', 'Damien');
    await _tap(tester, 'partyContent:noel');
    await _tap(tester, 'partyCreate');
    await _nav(tester);
    expect(server.rooms.values.single['content'], 'noel');
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('lancer de dés : deux dés animés 1,5 s au plus, puis les valeurs du journal', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: PartyDice(d1: null, d2: null, color: Colors.red))),
    ));
    expect(find.text('?'), findsNWidgets(2));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: PartyDice(d1: 3, d2: 6, color: Colors.red))),
    ));
    // En cours de lancer : l'animation tourne, et elle finit en 1,5 s au plus.
    await tester.pump(const Duration(milliseconds: 300));
    expect(PartyDice.rollDuration.inMilliseconds, lessThanOrEqualTo(1500));
    await tester.pump(PartyDice.rollDuration);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('rejoindre par le QR code : la caméra seulement au toucher, puis le salon', (tester) async {
    final table = await _Table.create(tester);
    final guest = table.server.phone('g1');
    final analytics = _Analytics();
    var scans = 0;
    await _pump(
      tester,
      SoireeJoinScreen(
        connect: () async => guest,
        scan: (_) async {
          scans++;
          return PartyRoomCode.fromScan('https://lnaappgame.github.io/plottwisted/go/?s=p-soiree&salon=${table.code}');
        },
      ),
      analytics: analytics,
    );
    expect(scans, 0, reason: 'pas de caméra avant le toucher');
    await _type(tester, 'partyJoinName', 'Lina');
    await _tap(tester, 'partyJoinScan');
    await _nav(tester);
    expect(scans, 1);
    expect(find.text(table.code), findsOneWidget);
    expect(find.text('Lina (toi)'), findsOneWidget);
    expect(analytics.events, ['party_join via=qr']);
    await table.dispose(tester);
  });

  testWidgets('manche 2 sur le téléphone d\'un joueur : pavé A B C D tout de suite, confirmation avant d\'envoyer', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina'); // Les Rouges, interrogés en premier
    final paul = await table.join(tester, 'g2', 'Paul'); // Les Bleus
    table.phones.add(_Phone(table.server.phone('g2'), paul));
    await _drive(tester, table.host.session.startGame());
    table.host.open();
    table.phones.last.open();
    final host = table.host.e;
    host.startParty();
    await _pump(tester, SoireeRoomScreen(session: lina));
    await _settle(tester);
    expect(find.text('LE PITCH'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyWaitPilot')), findsOneWidget, reason: 'seul le MJ lance la manche');
    expect(find.byKey(const ValueKey('partyRoundBullets')), findsOneWidget, reason: 'règles en puces');
    expect(find.byKey(const ValueKey('partyMe')), findsOneWidget);

    // Le MJ passe les pitchs, puis les écrans de transition.
    host.startRound();
    for (var i = 0; i < host.pitchRound.length; i++) {
      host.skip();
      host.next();
    }
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyRoundEnd')), findsOneWidget, reason: 'écran « Fin de la manche 1 »');
    expect(find.text('FIN DE LA MANCHE 1'), findsOneWidget);
    host.next();
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyRecap')), findsOneWidget, reason: 'récapitulatif des scores');
    host.next();
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyJokeAdTv')), findsOneWidget, reason: 'page de pub pour rire');
    host.next();
    await _settle(tester);
    expect(find.text('CHOIX ABSURDE'), findsOneWidget, reason: 'annonce de la manche suivante');
    host.startRound();
    await _settle(tester);
    expect(host.stage, PartyStage.round2);
    final r = host.choiceRound;
    final q = r.current;

    // Question 1 : pour Les Rouges (Lina) : le pavé en grand, tout de suite.
    expect(r.targetTeam, 0);
    expect(find.byKey(const ValueKey('partyChoice0')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyChoice3')), findsOneWidget);
    await _tap(tester, 'partyChoice${q.correct}');
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyConfirmText')), findsOneWidget);
    expect(find.text('Valider ${'ABCD'[q.correct]} ?'), findsOneWidget);
    expect(r.step, ChoiceStep.reading, reason: 'rien n\'est envoyé avant la confirmation');
    // « Changer » : retour au pavé, toujours rien d'envoyé.
    await _tap(tester, 'partyConfirmChange');
    expect(find.byKey(const ValueKey('partyChoice0')), findsOneWidget);
    expect(r.step, ChoiceStep.reading);
    await _tap(tester, 'partyChoice${q.correct}');
    await _settle(tester);
    await _tap(tester, 'partyConfirmYes');
    expect(r.step, ChoiceStep.revealed);
    expect(find.text('Bonne réponse ! +2'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyNext')), findsNothing);
    expect(tester.takeException(), isNull);
    await table.dispose(tester);
  });

  testWidgets('écran du MJ : barre de commandes, pitch en entier, Reprendre, pause, scores, règles, fin de manche', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina');
    final paul = await table.join(tester, 'g2', 'Paul');
    final linaPhone = _Phone(table.server.phone('g1'), lina);
    final paulPhone = _Phone(table.server.phone('g2'), paul);
    table.phones.addAll([linaPhone, paulPhone]);
    await _pump(tester, SoireeRoomScreen(session: table.host.session));
    await _settle(tester);
    expect(table.host.session.me?.gm, isTrue, reason: 'l\'hôte est le MJ par défaut');
    await _tap(tester, 'partyRoomStart');
    linaPhone.open();
    paulPhone.open();
    await _settle(tester);
    // Barre de commandes toujours affichée, avec les 5 boutons.
    for (final k in ['partyBarHold', 'partyBarSkip', 'partyBarScore', 'partyBarEnd', 'partyBarRules']) {
      expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
    }
    await _tap(tester, 'partyGo');
    // Le MJ voit le pitch en entier, le titre et la réponse du bonus.
    expect(find.byKey(const ValueKey('partyGmAnswer')), findsOneWidget);
    // Un buzz : plus de chrono, c'est le MJ qui dit Juste ou Faux.
    linaPhone.e.buzz(0);
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyAnswerTimer')), findsNothing, reason: 'plus de chrono de 10 s');
    table.server.clock.advance(30000);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyRight')), findsOneWidget);
    await _tap(tester, 'partyWrong');
    // Faux : le pitch reste arrêté jusqu'à « Reprendre ».
    expect(find.byKey(const ValueKey('partyResume')), findsOneWidget);
    await _tap(tester, 'partyResume');
    expect(find.byKey(const ValueKey('partyResume')), findsNothing);

    // Pause générale, partout, puis reprise.
    await _tap(tester, 'partyBarHold');
    expect(find.byKey(const ValueKey('partyHeldBanner')), findsOneWidget);
    expect(find.text('Reprendre'), findsOneWidget);
    await _tap(tester, 'partyBarHold');
    expect(find.byKey(const ValueKey('partyHeldBanner')), findsNothing);

    // Corriger un score : plusieurs appuis sans refermer le panneau.
    await _tap(tester, 'partyBarScore');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('partyScoreSheet')), findsOneWidget);
    await _tap(tester, 'partyAdjust0Plus');
    await _settle(tester);
    await _tap(tester, 'partyAdjust0Plus');
    await _settle(tester);
    expect(tester.widget<Text>(find.byKey(const ValueKey('partyAdjustScore0'))).data, '2');
    await _tap(tester, 'partyScoreSheetClose');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Correction du MJ : Les Rouges +1'), findsOneWidget, reason: 'visible chez tous');
    expect(table.phones.last.e.scores[0], 2, reason: 'identique sur tous les téléphones');

    // Les règles, par-dessus le jeu, sans pause.
    await _tap(tester, 'partyBarRules');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('partyRulesSheet')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('partyRulesSheet')))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byKey(const ValueKey('partyRulesSheet')), findsNothing);
    expect(find.byKey(const ValueKey('partyHeldBanner')), findsNothing, reason: 'les règles ne mettent pas en pause');

    // Fin de manche immédiate : « Fin de la manche 1 », puis les scores, puis l'annonce.
    await _tap(tester, 'partyBarEnd');
    await _tap(tester, 'partyEndRoundConfirm');
    expect(find.byKey(const ValueKey('partyRoundEnd')), findsOneWidget);
    await _tap(tester, 'partyNext');
    expect(find.byKey(const ValueKey('partyRecap')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    expect(tester.widget<Text>(find.byKey(const ValueKey('partyRecapScore0'))).data, '2', reason: 'compteur animé jusqu\'au score');
    // Sur le récapitulatif, le MJ corrige aussi les scores (± de chaque équipe).
    await _tap(tester, 'partyRecapAdjust1Plus');
    await tester.pump(const Duration(milliseconds: 2000));
    expect(tester.widget<Text>(find.byKey(const ValueKey('partyRecapScore1'))).data, '1');
    await _tap(tester, 'partyNext');
    // Page de pub pour rire : le MJ la passe avec « Fin de la page de pub ».
    expect(find.byKey(const ValueKey('partyJokeAdTv')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyJokeAdBanner')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyJokeAdEnd')), findsOneWidget);
    await _tap(tester, 'partyJokeAdEnd');
    expect(find.byKey(const ValueKey('partyRoundBullets')), findsOneWidget);
    expect(find.text('CHOIX ABSURDE'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await table.dispose(tester);
  });

  testWidgets('finale aux dés sur le téléphone d\'un joueur : un seul lancer, « On a trouvé ! », pause figée ou page drôle', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina'); // Les Rouges
    final paul = await table.join(tester, 'g2', 'Paul'); // Les Bleus
    table.phones.add(_Phone(table.server.phone('g2'), paul));
    await _drive(tester, table.host.session.startGame());
    table.host.open();
    table.phones.last.open();
    final host = table.host.e;
    host.startParty();
    // Le MJ passe les trois manches (avec leurs transitions).
    for (final length in [host.pitchRound.length, host.choiceRound.length, host.pingPongRound.length]) {
      host.startRound();

      for (var i = 0; i < length; i++) {
        if (host.stage == PartyStage.round3) host.gmReady(); // « Commencer » chaque thème
        host.skip();
        host.next();
      }
      host.next();
      host.next();
      host.next(); // page de pub pour rire
    }
    expect(host.stage, PartyStage.finale);
    host.startRound();
    await _pump(tester, SoireeRoomScreen(session: lina));
    await _settle(tester);
    final f = host.finaleRound as DiceFinal;
    expect(find.text('FINALE · FINALE AUX DÉS'), findsOneWidget);

    // Avant le lancer, le MJ choisit le film : Lina attend (animation).
    expect(f.step, DiceStep.picking);
    expect(find.byKey(const ValueKey('partyDiceWaitPick')), findsOneWidget);
    expect(find.text('Le maître du jeu choisit le film…'), findsOneWidget);
    host.choose(0, 1);
    await _settle(tester);
    expect(f.picked, 1);
    expect(f.step, DiceStep.rolling);
    expect(f.answer, host.plan.finals[1].answer);
    // Un seul lancer pour la table : Lina ne le fait pas, le MJ lance.
    expect(find.byKey(const ValueKey('partyRoll')), findsNothing, reason: 'un joueur d\'équipe ne lance pas');
    expect(f.roll, isNull);
    host.rollDice();
    await _settle(tester);
    expect(f.step, DiceStep.racing);
    expect(find.byKey(const ValueKey('partyDiceCountdown')), findsOneWidget);

    // Après le compte à rebours : le pitch, le titre en « _ », plus de saisie.
    table.server.clock.advance(PartyRules.diceCountdownMs + 500);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyDiceMask')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyDicePitch')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyProposal')), findsNothing, reason: 'la réponse se donne à voix haute');
    expect(find.byKey(const ValueKey('partyFoundIt')), findsOneWidget);

    // Les Bleus mettent PAUSE : chez Lina, seulement la page drôle en plein écran.
    host.pause(1);
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyPausePage')), findsOneWidget);
    expect(find.text('⏸ Les Bleus : pause ! Texte caché 10 s'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyPauseMessage')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyDicePitch')), findsNothing, reason: 'plus rien d\'autre à l\'écran');
    expect(find.byKey(const ValueKey('partyFoundIt')), findsNothing);
    // 10 s plus tard, Lina met pause à son tour : son écran reste FIGÉ tel quel.
    table.server.clock.advance(PartyRules.dicePauseMs + 100);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyPausePage')), findsNothing);
    await _tap(tester, 'partyPause');
    await tester.pump(const Duration(milliseconds: 150));
    expect(f.pauses.map((p) => p.team), [1, 0]);
    final frozen = tester.widget<Text>(find.byKey(const ValueKey('partyDicePitch'))).data;
    final frozenMask = tester.widget<Text>(find.byKey(const ValueKey('partyDiceMask'))).data;
    expect(find.byKey(const ValueKey('partyPausePage')), findsNothing, reason: 'aucun changement d\'affichage');
    table.server.clock.advance(6000);
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.widget<Text>(find.byKey(const ValueKey('partyDicePitch'))).data, frozen);
    expect(tester.widget<Text>(find.byKey(const ValueKey('partyDiceMask'))).data, frozenMask);

    // Après la pause : « On a trouvé ! », le MJ dit Faux, chacun son tour.
    table.server.clock.advance(PartyRules.dicePauseMs);
    await tester.pump(const Duration(milliseconds: 150));
    await _tap(tester, 'partyFoundIt');
    expect(f.buzzTeam, 0);
    expect(find.byKey(const ValueKey('partyDiceAnswering')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyRight')), findsNothing, reason: 'seul le MJ valide');
    host.judge(correct: false);
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyDiceTurnWait')), findsOneWidget, reason: 'chacun son tour');
    expect(tester.takeException(), isNull);
    await table.dispose(tester);
  });

  testWidgets('manche 2 : pub pour les équipes non interrogées, le MJ attend qu\'elles aient fini', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina'); // Les Rouges
    final paul = await table.join(tester, 'g2', 'Paul'); // Les Bleus
    final linaPhone = _Phone(table.server.phone('g1'), lina);
    table.phones.add(linaPhone);
    await _drive(tester, table.host.session.startGame());
    table.host.open();
    linaPhone.open();
    final host = table.host.e;
    host.startParty();
    host.startRound();
    host.endRound();
    host.next();
    host.next();
    host.next(); // page de pub pour rire
    final runs = <Completer<String>>[];
    await _pump(
      tester,
      SoireeRoomScreen(
        session: paul,
        adRunner: (context) {
          final c = Completer<String>();
          runs.add(c);
          return c.future;
        },
      ),
    );
    await _settle(tester);
    expect(runs, isEmpty, reason: 'pas de pub avant la manche 2');
    host.startRound();
    await _settle(tester);
    final r = host.choiceRound;
    expect(r.adsEnabled, isTrue);
    // Question 1 : pour Les Rouges (Lina). Paul (Bleus) voit une pub ; le MJ attend.
    expect(r.targetTeam, 0);
    expect(runs, hasLength(1));
    expect(r.adPending, 1);
    expect(r.adBlocking(host.now), isTrue);
    // Paul ferme la pub : il signale « pub terminée », le MJ est libéré.
    runs.single.complete('closed');
    await _settle(tester);
    expect(r.adPending, 0);
    expect(r.adBlocking(host.now), isFalse);
    // Question 2 : pour Les Bleus (Paul) : pas de pub pour lui, mais pour Lina.
    host.skip();
    host.next();
    await _settle(tester);
    expect(r.targetTeam, 1);
    expect(runs, hasLength(1), reason: 'l\'équipe interrogée ne voit pas de pub');
    expect(r.adPending, 1);
    expect(r.adBlocking(host.now), isTrue, reason: 'Lina n\'a pas fini');
    linaPhone.e.adDone(0);
    await _settle(tester);
    expect(r.adBlocking(host.now), isFalse);
    expect(tester.takeException(), isNull);
    await table.dispose(tester);
  });

  testWidgets('écran du MJ en manche 2 : « Pub en cours chez N joueurs… » tant qu\'il reste une pub', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina');
    final paul = await table.join(tester, 'g2', 'Paul');
    final linaPhone = _Phone(table.server.phone('g1'), lina);
    final paulPhone = _Phone(table.server.phone('g2'), paul);
    table.phones.addAll([linaPhone, paulPhone]);
    await _pump(tester, SoireeRoomScreen(session: table.host.session));
    await _settle(tester);
    await _tap(tester, 'partyRoomStart');
    linaPhone.open();
    paulPhone.open();
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyAdSorry')), findsOneWidget, reason: 'excuse avant la manche 1');
    await _tap(tester, 'partyGo');
    await _tap(tester, 'partyBarEnd');
    await _tap(tester, 'partyEndRoundConfirm');
    await _tap(tester, 'partyNext');
    await _tap(tester, 'partyNext');
    await _tap(tester, 'partyJokeAdEnd');
    await _tap(tester, 'partyGo');
    // Question 1 (Rouges) : Paul (Bleus) regarde une pub ; le MJ ne lit pas encore.
    expect(find.byKey(const ValueKey('partyAdWaiting')), findsOneWidget);
    expect(find.text('Pub en cours chez 1 joueur…'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyReaderPanel')), findsNothing, reason: 'question cachée au MJ');
    paulPhone.e.adDone(1);
    await _settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('partyAdWaiting')), findsNothing);
    expect(find.byKey(const ValueKey('partyReaderPanel')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await table.dispose(tester);
  });

  testWidgets('l\'hôte quitte : message sur le téléphone du joueur, retour à l\'accueil', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina');
    await _pump(tester, const Scaffold(body: Text('ACCUEIL TEST')));
    unawaited(tester.state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => SoireeRoomScreen(session: lina))));
    await _nav(tester);
    expect(find.text(table.code), findsOneWidget);
    unawaited(table.host.session.leave());
    await _settle(tester);
    expect(find.text('L\'hôte a quitté la soirée.'), findsOneWidget);
    await _tap(tester, 'partyHome');
    await _nav(tester);
    expect(find.text('ACCUEIL TEST'), findsOneWidget);
    await table.dispose(tester);
  });
}

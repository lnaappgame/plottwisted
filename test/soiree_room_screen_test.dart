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
    engine = PartyEngine.fromContent(kSoireeEssai, session.room.config, transport!);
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
    expect(find.byKey(const ValueKey('partyRoomGm')), findsOneWidget, reason: 'impair : MJ proposé');

    // Lancement : le carton de la manche 1, puis le pitch et le buzzer.
    await _tap(tester, 'partyRoomStart');
    expect(find.text('LE PITCH'), findsOneWidget);
    expect(analytics.events, ['party_start mode=connected teams=2 players=3']);
    for (final p in table.phones) {
      p.open();
    }
    await _settle(tester);
    await _tap(tester, 'partyGo');
    expect(find.byKey(const ValueKey('partyPitch')), findsOneWidget);
    expect(table.phones.first.e.stage, PartyStage.round1);
    await _tap(tester, 'partyMyBuzzer');
    expect(find.byKey(const ValueKey('partyYourTurn')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyJudgeCall')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyRight')), findsNothing, reason: 'on ne se valide pas soi-même');
    // Lina (Les Bleus) valide sur son téléphone.
    table.phones.first.e.judge(correct: true);
    await _settle(tester);
    expect(find.textContaining('Les Rouges : +'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyNext')), findsOneWidget, reason: 'l\'hôte mène la partie');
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
    // Lina arrive chez Les Bleus (l'équipe la moins remplie), puis change.
    expect(table.server.players[table.code]!['g1']!['team'], 1);
    await _tap(tester, 'partyRoomTeam0');
    expect(table.server.players[table.code]!['g1']!['team'], 0);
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

  testWidgets('manche 2 sur le téléphone d\'un joueur : lecteur, puis équipe interrogée', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina'); // Les Bleus
    final paul = await table.join(tester, 'g2', 'Paul'); // Les Rouges
    table.phones.add(_Phone(table.server.phone('g2'), paul));
    await _drive(tester, table.host.session.startGame());
    table.host.open();
    table.phones.last.open();
    table.host.e.startParty();
    await _pump(tester, SoireeRoomScreen(session: lina));
    await _settle(tester);
    expect(find.text('LE PITCH'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyWaitPilot')), findsOneWidget, reason: 'seul le meneur lance la manche');
    expect(find.byKey(const ValueKey('partyMe')), findsOneWidget);

    // L'hôte passe les pitchs.
    final host = table.host.e;
    host.startRound();
    for (var i = 0; i < host.pitchRound.length; i++) {
      host.skip();
      host.next();
    }
    host.startRound();
    await _settle(tester);
    expect(host.stage, PartyStage.round2);
    final r = host.choiceRound;
    final q = r.current;

    // Question 1 : pour Les Rouges, lue par Les Bleus (Lina).
    expect(r.targetTeam, 0);
    expect(find.byKey(const ValueKey('partyReaderPanel')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyReaderCorrect')), findsNothing);
    expect(find.textContaining('✓'), findsNothing, reason: 'la bonne réponse ne s\'affiche pas avant le choix');
    expect(find.byKey(const ValueKey('partyReadingTip')), findsOneWidget);
    expect(find.textContaining('Suggestion : lis-la'), findsOneWidget);
    expect(find.text(q.question), findsOneWidget);
    await _tap(tester, 'partyShowKeys');
    expect(r.step, ChoiceStep.answering);
    expect(find.text('Les Rouges : réponse en cours…'), findsOneWidget);
    // La question et les 4 propositions restent affichées pour le lecteur.
    expect(find.byKey(const ValueKey('partyReaderPanel')), findsOneWidget);
    expect(find.textContaining('A. '), findsOneWidget);
    expect(find.textContaining('D. '), findsOneWidget);
    expect(find.textContaining('✓'), findsNothing, reason: 'toujours masquée tant que l\'équipe n\'a pas répondu');
    host.choose(0, q.correct);
    await _settle(tester);
    expect(find.text('Bonne réponse ! +2'), findsOneWidget);
    expect(find.textContaining('✓'), findsOneWidget, reason: 'mise en évidence une fois la réponse donnée');
    expect(find.byKey(const ValueKey('partyNext')), findsNothing);
    host.next();
    await _settle(tester);

    // Question 2 : pour Les Bleus. Lina n'entend que la question, puis A B C D.
    expect(r.targetTeam, 1);
    expect(find.byKey(const ValueKey('partyListen')), findsOneWidget);
    expect(find.text(r.current.question), findsNothing, reason: 'l\'équipe interrogée ne voit pas la question');
    host.gmReady();
    await _settle(tester);
    await _tap(tester, 'partyChoice${r.current.correct}');
    expect(host.scores, [2, 2]);
    expect(find.text('Bonne réponse ! +2'), findsOneWidget);
    await table.dispose(tester);
  });

  testWidgets('finale aux dés sur le téléphone d\'un joueur : dés, lettres, proposition', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina'); // Les Bleus
    await _drive(tester, table.host.session.startGame());
    table.host.open();
    final host = table.host.e;
    host.startParty();
    // L'hôte passe les trois manches.
    host.startRound();
    for (var i = 0; i < host.pitchRound.length; i++) {
      host.skip();
      host.next();
    }
    host.startRound();
    for (var i = 0; i < host.choiceRound.length; i++) {
      host.skip();
      host.next();
    }
    host.startRound();
    for (var i = 0; i < host.pingPongRound.length; i++) {
      host.gmReady(); // « Commencer » le thème
      host.skip();
      host.next();
    }
    expect(host.stage, PartyStage.finale);
    host.startRound();
    await _pump(tester, SoireeRoomScreen(session: lina));
    await _settle(tester);
    final f = host.finaleRound as DiceFinal;
    expect(find.text('FINALE · FINALE AUX DÉS'), findsOneWidget);

    // Un seul lancer pour la table : Lina ne le voit pas, l'hôte lance.
    expect(find.byKey(const ValueKey('partyRoll')), findsNothing, reason: 'un joueur d équipe ne lance pas');
    expect(f.roll, isNull);
    host.rollDice();
    await _settle(tester);
    expect(f.step, DiceStep.racing);
    expect(find.byKey(const ValueKey('partyDiceCountdown')), findsOneWidget);

    // Après le compte à rebours : le titre masqué, puis une proposition.
    table.server.clock.advance(PartyRules.diceCountdownMs + 500);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyDiceMask')), findsOneWidget);

    // Les Rouges mettent PAUSE : chez Lina, lettres cachées, compte à
    // rebours, message pour rire, et son bouton de pause grisé.
    host.pause(0);
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyPauseBanner')), findsOneWidget);
    expect(find.text('⏸ Les Rouges : pause ! Texte caché 10 s'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyPauseMessage')), findsOneWidget);
    final hidden = tester.widget<Text>(find.byKey(const ValueKey('partyDiceMask'))).data!;
    expect(hidden, PartyRules.hiddenMask(f.answer));
    expect(find.byKey(const ValueKey('partyDicePitch')), findsNothing, reason: 'le pitch est caché chez les autres');
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('partyPause'))).onPressed, isNull);
    // 10 s plus tard, Lina met pause à son tour.
    table.server.clock.advance(PartyRules.dicePauseMs + 100);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyPauseBanner')), findsNothing);
    await _tap(tester, 'partyPause');
    await tester.pump(const Duration(milliseconds: 150));
    expect(f.pauses.map((p) => p.team), [0, 1]);
    expect(find.textContaining('Votre pause'), findsOneWidget);
    expect(find.text('⏸ Pause utilisée'), findsOneWidget);

    // Pendant sa pause, Lina propose : raté, bloquée 3 s, puis le bon titre.
    await _type(tester, 'partyProposal', 'Le Roi Scorpion');
    await _tap(tester, 'partyPropose');
    expect(find.byKey(const ValueKey('partyBlocked')), findsOneWidget);
    table.server.clock.advance(PartyRules.wrongGuessBlockMs + 100);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('partyBlocked')), findsNothing);
    await _type(tester, 'partyProposal', f.answer.toLowerCase());
    await _tap(tester, 'partyPropose');
    expect(f.winner, 1);
    expect(find.byKey(const ValueKey('partyDiceWinner')), findsOneWidget);
    host.next();
    await _settle(tester);
    expect(find.text('🏆 Victoire : Les Bleus !'), findsOneWidget);
    expect(find.byKey(const ValueKey('partyRematchWait')), findsOneWidget, reason: 'seul l\'hôte relance');
    await table.dispose(tester);
  });

  testWidgets('MJ dédié : pitch en entier et réponse tout de suite en manche 1, chrono de 10 s, annonce du ping-pong', (tester) async {
    final table = await _Table.create(tester);
    final lina = await table.join(tester, 'g1', 'Lina');
    final gm = await table.join(tester, 'g2', 'Max');
    await _drive(tester, table.host.session.chooseTeam(0));
    await _drive(tester, lina.chooseTeam(1));
    expect(gm.gmOffered, isTrue, reason: '3 joueurs : un MJ dédié est possible');
    await _drive(tester, gm.chooseGm());
    await _drive(tester, table.host.session.startGame());
    table.host.open();
    final host = table.host.e;
    expect(host.config.hasDedicatedGm, isTrue);
    host.startParty();
    host.startRound();
    await _pump(tester, SoireeRoomScreen(session: gm));
    await _settle(tester);
    final q = host.pitchRound.current;
    // Le MJ voit tout de suite le titre et la réponse du bonus, avant tout buzz.
    expect(find.byKey(const ValueKey('partyGmAnswer')), findsOneWidget);
    expect(find.textContaining(q.answer), findsWidgets);
    if (q.redFilm != null) expect(find.textContaining(q.redFilm!), findsWidgets);
    // Un buzz : le chrono de 10 s s'affiche pour tous.
    host.buzz(0);
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyAnswerTimer')), findsOneWidget);
    expect(find.text('10 s pour répondre'), findsOneWidget);
    // Les 10 s écoulées : la main passe (comme une mauvaise réponse).
    table.server.clock.advance(PartyRules.pitchAnswerMs + 100);
    host.timeout(0);
    await _settle(tester);
    expect(host.pitchRound.buzzTeam, isNull);
    expect(host.pitchRound.locked, {0});
    // Manche 3 : écran d'annonce, rien ne démarre avant « Commencer ».
    for (var i = 0; i < host.pitchRound.length; i++) {
      host.skip();
      host.next();
    }
    host.startRound();
    for (var i = 0; i < host.choiceRound.length; i++) {
      host.skip();
      host.next();
    }
    host.startRound();
    await _settle(tester);
    final r = host.pingPongRound;
    expect(r.awaitingStart, isTrue);
    expect(find.byKey(const ValueKey('partyPingIntro')), findsOneWidget);
    expect(find.byKey(const ValueKey('partyCountdown')), findsNothing);
    table.server.clock.advance(30000);
    host.timeout(r.currentTeam);
    host.judge(correct: true);
    expect(r.awaitingStart, isTrue, reason: 'ni chrono ni validation avant Commencer');
    expect(r.answers, 0);
    await _tap(tester, 'partyPingStart');
    expect(r.awaitingStart, isFalse);
    await _settle(tester);
    expect(find.byKey(const ValueKey('partyCountdown')), findsOneWidget);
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

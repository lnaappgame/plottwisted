// Banc de captures du mode Soirée (2.1.0, en français seulement), pour les fiches store de fin d'année et les posts
// du 19/12 : le salon vu par l'hôte, puis le téléphone d'une joueuse pendant la partie (buzzer, scores, choix absurde,
// finale aux dés). Le vrai code de la 2.1.0, un salon en mémoire (test/support/memory_room_backend.dart) et la
// première soirée du jeu (« Avant-première »). Nuit du 13 au 14/12 (1B).
//
//   flutter test test/store/vitrine_soiree_test.dart --dart-define=CAPTURE=true [--dart-define=OUT=<dossier>]

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:cine_devinette/data/soirees_data.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/soiree_room_screen.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_connected_transport.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_room_session.dart';
import 'package:cine_devinette/soiree/party_rounds.dart';
import 'package:cine_devinette/soiree/party_rules.dart';
import 'package:cine_devinette/theme/app_theme.dart';

import '../support/memory_room_backend.dart';
import 'vitrine_support.dart';

const _out = String.fromEnvironment('OUT', defaultValue: 'build/vitrine-2.1.0');

/// La soirée jouée : la première du jeu.
final _content = kSoirees.first;

/// Laisse passer le « réseau » (notifications et transactions en mémoire).
Future<void> _net(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(Duration.zero);
  }
}

/// Attend une future du salon en mémoire en faisant avancer le test.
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

/// Un téléphone du salon piloté par le test (hors écran).
class _Phone {
  _Phone(this.session);
  final PartyRoomSession session;
  PartyEngine? engine;
  ConnectedPartyTransport? transport;
  PartyEngine get e => engine!;

  void open() {
    transport = session.openGame();
    engine = PartyEngine.fromContent(soireeForRoom(_content.id), session.room.config, transport!,
        teamSizes: [for (var t = 0; t < session.room.config.teamCount; t++) session.membersOfTeam(t).length]);
    transport!.attach(engine!);
  }

  void dispose() {
    unawaited(engine?.dispose());
    unawaited(transport?.close());
    unawaited(session.dispose());
  }
}

/// Le salon : l'hôte (Camille, maître du jeu) et ses invités.
class _Table {
  _Table(this.server);
  final MemoryRoomServer server;
  final List<_Phone> phones = [];
  final List<PartyRoomSession> guests = [];
  _Phone get host => phones.first;

  static Future<_Table> create(WidgetTester tester, List<String> guests) async {
    final table = _Table(MemoryRoomServer());
    final b = table.server.phone('host');
    final s = await _drive(
      tester,
      PartyRoomSession.create(
        backend: b,
        hostName: 'Camille',
        mode: PartyMode.friends,
        teams: const [PartyTeam('Les Rouges', 0), PartyTeam('Les Bleus', 1)],
        locale: 'fr',
        content: _content.id,
        localNowMs: b.localNowMs,
      ),
    );
    table.phones.add(_Phone(s));
    for (final (i, name) in guests.indexed) {
      final gb = table.server.phone('g$i');
      final r = await _drive(tester, PartyRoomSession.join(backend: gb, code: s.code, name: name, localNowMs: gb.localNowMs));
      expect(r.error, isNull);
      table.guests.add(r.session!);
    }
    return table;
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    for (final p in phones) {
      p.dispose();
    }
    for (final g in guests) {
      unawaited(g.dispose());
    }
    await _net(tester);
  }
}

/// Le jeu tel que CineDevinetteApp le monte (habillage compris), sans Firebase ni pubs, sur l'écran [home].
Future<GlobalKey> _show(WidgetTester tester, Widget home) async {
  final shotKey = GlobalKey();
  final save = SaveService();
  final settings = AppSettings(saveService: save)
    ..locale = 'fr'
    ..sfxOn = false
    ..vibrationsOn = false;
  final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: game),
      Provider(create: (_) => SoundService()),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: withVitrineFallback(buildAppTheme(isLight: false)),
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => vitrineFrame(shotKey: shotKey, settings: settings, context: context, child: child!),
      home: home,
    ),
  ));
  await _net(tester);
  return shotKey;
}

/// Touche le bouton [key] de l'écran affiché, comme le joueur.
Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  expect(finder, findsOneWidget, reason: key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _net(tester);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  await _net(tester);
  expect(tester.takeException(), isNull, reason: 'après $key');
}

void main() {
  setUpAll(loadVitrineFonts);

  for (final d in [ipad13, iphone69, playPhone]) {
    Future<void> shot(WidgetTester tester, GlobalKey key, String name) =>
        vitrineShot(tester, shotKey: key, d: d, out: '$_out/${d.name}/fr/$name', label: '${d.name} $name');

    testWidgets('soirée : le salon vu par l\'hôte (${d.name})', (tester) async {
      useDevice(tester, d);
      final table = await _Table.create(tester, ['Lina', 'Paul', 'Hugo']);
      final key = await _show(tester, SoireeRoomScreen(session: table.host.session));
      await _net(tester);
      expect(find.byKey(const ValueKey('partyRoomQr')), findsOneWidget, reason: 'QR code du salon');
      expect(find.text('4 joueurs'), findsOneWidget);
      await shot(tester, key, '08_soiree_salon');
      await table.dispose(tester);
    });

    testWidgets('soirée : le choix absurde vu par le maître du jeu (${d.name})', (tester) async {
      useDevice(tester, d);
      final table = await _Table.create(tester, ['Lina', 'Paul']);
      final key = await _show(tester, SoireeRoomScreen(session: table.host.session));
      await _tap(tester, 'partyRoomStart');
      // Les téléphones des invités, hors écran (ils disposent eux-mêmes de leur session).
      for (final g in table.guests) {
        table.phones.add(_Phone(g)..open());
      }
      table.guests.clear();
      await _net(tester);
      // Le MJ passe la manche 1 (fin de manche, scores, pub pour rire), puis lance la manche 2.
      await _tap(tester, 'partyGo');
      await _tap(tester, 'partyBarEnd');
      await _tap(tester, 'partyEndRoundConfirm');
      await _tap(tester, 'partyNext');
      await tester.pump(const Duration(milliseconds: 2000));
      await _tap(tester, 'partyNext');
      await _tap(tester, 'partyJokeAdEnd');
      expect(find.text('CHOIX ABSURDE'), findsOneWidget, reason: 'annonce de la manche 2');
      await _tap(tester, 'partyGo');
      // Paul (Les Bleus, non interrogés) ferme sa pub : le MJ voit la question et ses réponses.
      table.phones.last.e.adDone(1);
      await _net(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await _net(tester);
      expect(find.textContaining('Pub en cours'), findsNothing, reason: 'plus de pub en attente');
      await shot(tester, key, '11_soiree_choix_absurde');
      await table.dispose(tester);
    });

    testWidgets('soirée : la partie sur le téléphone de Lina (${d.name})', (tester) async {
      useDevice(tester, d);
      final table = await _Table.create(tester, ['Lina', 'Paul']);
      final lina = table.guests.first; // Les Rouges
      table.phones.add(_Phone(table.guests.last)); // Paul, Les Bleus, hors écran
      await _drive(tester, table.host.session.startGame());
      table.host.open();
      table.phones.last.open();
      final host = table.host.e;
      host.startParty();
      final key = await _show(tester, SoireeRoomScreen(session: lina));
      await _net(tester);

      // Manche 1, le pitch se dévoile mot à mot : le buzzer de Lina.
      host.startRound();
      await _net(tester);
      table.server.clock.advance(2500); // les premiers mots : 3 points en jeu
      await tester.pump(const Duration(milliseconds: 150));
      await _net(tester);
      expect(host.stage, PartyStage.round1);
      await shot(tester, key, '09_soiree_buzzer');

      // Deux pitchs trouvés, les autres passés : des scores à l'écran. Le MJ (l'hôte) ne buzze pas : Lina buzze sur
      // son écran (Les Rouges), Paul sur son téléphone (Les Bleus), le MJ juge.
      await tester.tap(find.byKey(const ValueKey('partyMyBuzzer')));
      await _net(tester);
      host.judge(correct: true);
      await _net(tester);
      host.next();
      await _net(tester);
      table.server.clock.advance(5000);
      await tester.pump(const Duration(milliseconds: 150));
      table.phones.last.e.buzz(1);
      await _net(tester);
      host.judge(correct: true);
      await _net(tester);
      host.next();
      await _net(tester);
      expect(host.scores.where((s) => s > 0).length, 2, reason: 'les deux équipes ont marqué');
      for (var i = 2; i < host.pitchRound.length; i++) {
        host.skip();
        host.next();
      }
      await _net(tester);
      expect(find.byKey(const ValueKey('partyRoundEnd')), findsOneWidget, reason: 'fin de la manche 1');
      host.next();
      await _net(tester);
      expect(find.byKey(const ValueKey('partyRecap')), findsOneWidget, reason: 'récapitulatif des scores');
      await tester.pump(const Duration(milliseconds: 2500)); // compteurs animés jusqu'aux scores
      await shot(tester, key, '10_soiree_scores');

      // Manche 2 (le pavé A B C D de Lina, sans la question : c'est le MJ qui la lit, voir le test du MJ).
      host.next(); // page de pub pour rire
      host.next(); // annonce de la manche 2
      host.startRound();
      await _net(tester);
      expect(host.stage, PartyStage.round2);
      expect(find.byKey(const ValueKey('partyChoice0')), findsOneWidget, reason: 'pavé A B C D');

      // Manches 2 et 3 passées, puis la finale aux dés : le pitch se dévoile, le titre en lettres masquées.
      host.skip();
      host.next();
      for (var i = 1; i < host.choiceRound.length; i++) {
        host.skip();
        host.next();
      }
      host.next();
      host.next();
      host.next();
      host.startRound();
      for (var i = 0; i < host.pingPongRound.length; i++) {
        host.gmReady();
        host.skip();
        host.next();
      }
      host.next();
      host.next();
      host.next();
      expect(host.stage, PartyStage.finale);
      host.startRound();
      host.choose(0, 1);
      host.rollDice();
      await _net(tester);
      table.server.clock.advance(PartyRules.diceCountdownMs + 9000);
      await tester.pump(const Duration(milliseconds: 150));
      await _net(tester);
      expect(find.byKey(const ValueKey('partyDicePitch')), findsOneWidget, reason: 'pitch de la finale');
      expect((host.finaleRound as DiceFinal).step, DiceStep.racing);
      await shot(tester, key, '12_soiree_finale');

      await table.dispose(tester);
    });
  }
}

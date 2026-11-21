import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/soiree/party_actions.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_connected_transport.dart';
import 'package:cine_devinette/soiree/party_content.dart';
import 'package:cine_devinette/soiree/party_engine.dart';
import 'package:cine_devinette/soiree/party_referee.dart';
import 'package:cine_devinette/soiree/party_room.dart';
import 'package:cine_devinette/soiree/party_room_session.dart';
import 'package:cine_devinette/soiree/party_rounds.dart';
import 'package:cine_devinette/soiree/party_rules.dart';

import 'support/memory_room_backend.dart';

// ─── Outils : un salon en mémoire et 3 téléphones ───

Future<void> settle() => MemoryRoomServer.settle();

PitchQuestion _pitch(int words, {String answer = 'TITANIC'}) => PitchQuestion(
      id: 'p$words$answer',
      tokens: [for (var i = 0; i < words; i++) PitchToken('mot$i')],
      answer: answer,
      year: '2000',
      family: false,
    );

ChoiceItem _choice(int correct) =>
    ChoiceItem(id: 'c$correct', question: 'Q', answers: const ['a', 'b', 'c', 'd'], correct: correct, family: false, aRemplacer: true);

ThemeItem _theme() => const ThemeItem(id: 't', title: 'Thème', reference: ['Film (2000)'], family: false, aCompleter: false);

/// Une partie courte : 2 pitchs, 2 questions, 1 thème, finale aux dés.
PartyPlan _plan({int pitches = 2, int choices = 2, int themes = 1}) => PartyPlan(
      pitches: [for (var i = 0; i < pitches; i++) _pitch(9)],
      choices: [for (var i = 0; i < choices; i++) _choice(i % 4)],
      themes: [for (var i = 0; i < themes; i++) _theme()],
      finals: [_pitch(12, answer: 'LE ROI LION')],
    );

const _teams = [PartyTeam('Les Rouges', 0), PartyTeam('Les Bleus', 1)];

class _Phone {
  _Phone(this.name, this.backend);

  final String name;
  final MemoryRoomBackend backend;
  late PartyRoomSession session;
  PartyEngine? engine;
  ConnectedPartyTransport? transport;

  PartyEngine get e => engine!;
  ConnectedPartyTransport get t => transport!;
  PartyMember get me => session.me!;
  int get team => me.team!;

  /// Ouvre la partie en cours du salon, comme l'écran le fait.
  void open(PartyPlan plan) {
    transport = session.openGame();
    engine = PartyEngine(config: session.room.config, plan: plan, transport: transport!);
    transport!.attach(engine!);
  }

  Future<void> closeGame() async {
    await engine?.dispose();
    await transport?.close();
    engine = null;
    transport = null;
  }

  Future<void> dispose() async {
    await closeGame();
    await session.dispose();
  }
}

class _Room {
  _Room(this.server);

  final MemoryRoomServer server;
  late _Phone host;
  final List<_Phone> guests = [];

  List<_Phone> get phones => [host, ...guests];
  String get code => host.session.code;

  /// L'hôte crée le salon, puis [guests] joueurs le rejoignent. Chaque
  /// téléphone a sa propre avance d'horloge et sa propre latence.
  static Future<_Room> create({
    int guests = 2,
    List<PartyTeam> teams = _teams,
    List<int> skews = const [5000, -3000, 250, 800],
    List<(int, int)> latencies = const [(40, 40), (25, 95), (60, 60), (30, 30)],
  }) async {
    final room = _Room(MemoryRoomServer());
    final hostBackend = room.server.phone('host', skewMs: skews[0], upMs: latencies[0].$1, downMs: latencies[0].$2);
    room.host = _Phone('Damien', hostBackend)
      ..session = await PartyRoomSession.create(
        backend: hostBackend,
        hostName: 'Damien',
        mode: PartyMode.friends,
        teams: teams,
        locale: 'fr',
        localNowMs: hostBackend.localNowMs,
        rng: math.Random(1),
      );
    for (var i = 1; i <= guests; i++) {
      final b = room.server.phone('g$i', skewMs: skews[i], upMs: latencies[i].$1, downMs: latencies[i].$2);
      final joined = await PartyRoomSession.join(backend: b, code: room.code, name: 'Joueur $i', localNowMs: b.localNowMs);
      expect(joined.error, isNull);
      room.guests.add(_Phone('Joueur $i', b)..session = joined.session!);
    }
    await settle();
    return room;
  }

  /// L'hôte lance la partie ; chaque téléphone l'ouvre.
  Future<void> start(PartyPlan plan) async {
    await host.session.startGame(rng: math.Random(7));
    await settle();
    for (final p in phones) {
      expect(p.session.room.status, RoomStatus.playing, reason: p.name);
      p.open(plan);
    }
    host.e.startParty();
    await settle();
  }

  /// Le MJ passe « Fin de la manche », puis les scores, jusqu'à l'annonce.
  Future<void> transition() async {
    host.e.next();
    await settle();
    host.e.next();
    await settle();
  }

  /// Le MJ (l'hôte) ouvre la manche en cours.
  Future<void> go() async {
    host.e.startRound();
    await settle();
  }

  void wait(int ms) => server.clock.advance(ms);

  /// Tous les téléphones ont appliqué les mêmes actions, dans le même ordre.
  void expectSameState() {
    final ref = host.t.applied.map((a) => a.toJson().toString()).toList();
    for (final p in guests) {
      expect(p.t.applied.map((a) => a.toJson().toString()).toList(), ref, reason: p.name);
      expect(p.e.scores, host.e.scores, reason: p.name);
      expect(p.e.stage, host.e.stage, reason: p.name);
      expect(p.e.intro, host.e.intro, reason: p.name);
      expect(p.e.round?.index, host.e.round?.index, reason: p.name);
    }
  }

  Future<void> dispose() async {
    for (final p in phones) {
      await p.dispose();
    }
  }
}

void main() {
  group('Codes de salon', () {
    test('4 lettres, sans caractères ambigus', () {
      for (final c in ['I', 'L', 'O', 'Q', '0', '1']) {
        expect(PartyRoomCode.alphabet.contains(c), isFalse, reason: c);
      }
      final rng = math.Random(5);
      for (var i = 0; i < 300; i++) {
        final code = PartyRoomCode.generate(rng);
        expect(PartyRoomCode.isValid(code), isTrue, reason: code);
      }
      expect(PartyRoomCode.normalize(' kx-t r9z '), 'KXTR');
      expect(PartyRoomCode.isValid('KQT'), isFalse);
      expect(PartyRoomCode.isValid('KOTR'), isFalse);
    });

    test('QR code : le lien porte le code ; le scan le retrouve', () {
      const link = 'https://lnaappgame.github.io/plottwisted/go/?s=p-soiree';
      final payload = PartyRoomCode.qrPayload('KXTR', storeLink: link);
      expect(payload, '$link&salon=KXTR');
      expect(PartyRoomCode.fromScan(payload), 'KXTR');
      expect(PartyRoomCode.fromScan(' kxtr '), 'KXTR');
      expect(PartyRoomCode.fromScan('https://example.com/?salon=KOTR'), isNull, reason: 'O exclu');
      expect(PartyRoomCode.fromScan('https://example.com/menu'), isNull);
      expect(PartyRoomCode.fromScan('Bonjour'), isNull);
    });

    test('les règles Firestore acceptent exactement ces codes', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(rules, contains('match /soiree_rooms/{code}'));
      expect(rules, contains("code.matches('^[${PartyRoomCode.alphabet}]{4}\$')"));
      for (final sub in ['players', 'intents', 'log', 'buzzer']) {
        expect(rules, contains('match /$sub/'), reason: sub);
      }
    });
  });

  group('Salon d\'attente', () {
    test('3 téléphones : l\'hôte est MJ par défaut, équipes équilibrées, lancement', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      for (final p in room.phones) {
        expect(p.session.members.length, 3, reason: p.name);
      }
      // L'hôte est le maître du jeu par défaut (hors équipe) ; les joueurs
      // vont dans l'équipe la moins remplie.
      expect(room.host.me.gm, isTrue);
      expect(room.host.session.gm?.uid, 'host');
      expect(room.guests[0].team, 0);
      expect(room.guests[1].team, 1);
      expect(room.guests[0].session.isNewMember, isTrue);
      expect(room.host.session.startProblem, isNull);
      await room.start(_plan());
      final config = room.host.session.room.config;
      expect(config.link, PartyLink.connected);
      expect(config.gm, GmMode.dedicated);
      expect(config.players, 3);
      expect(config.finale, FinaleKind.dice);
      room.expectSameState();
      expect(room.host.e.stage, PartyStage.round1);
      expect(room.guests[0].e.config.seed, config.seed);
    });

    test('lancement impossible sous 3 joueurs : « Encore 1 joueur »', () async {
      final room = await _Room.create(guests: 1);
      addTearDown(room.dispose);
      final problem = room.host.session.startProblem;
      expect(problem?.problem, PartyStartProblem.tooFewPlayers);
      expect(problem?.team, 1, reason: 'il manque 1 joueur');
      expect(await room.host.session.startGame(), isNull);
      final alone = await _Room.create(guests: 0);
      addTearDown(alone.dispose);
      expect(alone.host.session.startProblem?.team, 2);
    });

    test('lancement impossible sans MJ, ou tant qu\'une équipe est vide', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      // Le MJ (l\'hôte) rejoint une équipe : plus de MJ.
      await room.host.session.chooseTeam(0);
      await settle();
      expect(room.host.session.startProblem?.problem, PartyStartProblem.noGm);
      expect(await room.host.session.startGame(), isNull);
      // L\'hôte désigne Joueur 2 maître du jeu : l\'équipe 1 se vide.
      await room.host.session.makeGm('g2');
      await settle();
      expect(room.host.session.gm?.uid, 'g2');
      expect(room.guests[1].me.gm, isTrue);
      final problem = room.host.session.startProblem;
      expect(problem?.problem, PartyStartProblem.emptyTeam);
      expect(problem?.team, 1);
      // Un joueur ne peut pas désigner le MJ à la place de l\'hôte.
      await room.guests[0].session.makeGm('g1');
      expect(room.host.session.gm?.uid, 'g2');
    });
  });

  group('Horloge commune', () {
    test('chaque téléphone estime l\'heure du serveur ; pitch et chrono avancent pareil partout', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      for (final p in room.phones) {
        final s = p.session;
        final error = (s.clock.nowMs() - room.server.clock.nowMs()).abs();
        expect(error, lessThanOrEqualTo(s.estimator.precisionMs!), reason: '${p.name} : écart local ${p.backend.skewMs} ms');
        expect(error, lessThan(100), reason: p.name);
      }
      await room.start(_plan(pitches: 1, choices: 0));
      await room.go();
      // Au milieu du 4e mot (0,7 s par mot) : le même pitch sur tous les écrans.
      room.wait(3 * PartyRules.pitchWordMs + 350);
      for (final p in room.phones) {
        expect(p.e.pitchRound.wordsShownAt(p.e.now), 4, reason: p.name);
      }
      // Ping-pong : les mêmes secondes restantes partout.
      room.host.e.skip();
      await settle();
      room.host.e.next(); // fin de la manche 1
      await settle();
      await room.transition(); // récapitulatif, annonce
      room.host.e.startRound(); // manche 2 vide
      await settle();
      await room.transition();
      expect(room.host.e.stage, PartyStage.round3);
      await room.go(); // carton de la manche 3
      room.host.e.gmReady(); // « Commencer » : le premier chrono part
      await settle();
      room.wait(4500);
      for (final p in room.phones) {
        expect((p.e.pingPongRound.remainingMs(p.e.now) / 1000).ceil(), 6, reason: p.name);
      }
      room.expectSameState();
    });
  });

  group('Buzz', () {
    test('deux téléphones buzzent en même temps : un seul gagnant, le même partout', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      await room.go();
      room.wait(1000);
      final red = room.guests[0]; // Les Rouges
      final blue = room.guests[1]; // Les Bleus
      expect(red.team, 0);
      expect(blue.team, 1);
      // Les deux appuient dans la même milliseconde.
      blue.e.buzz(blue.team);
      red.e.buzz(red.team);
      await settle();
      expect({blue.t.lastBuzzWon, red.t.lastBuzzWon}, {true, false});
      final winner = blue.t.lastBuzzWon! ? blue : red;
      final buzzes = room.host.t.applied.whereType<BuzzAction>().toList();
      expect(buzzes, hasLength(1));
      expect(buzzes.single.team, winner.team);
      expect(buzzes.single.by, winner.backend.uid);
      for (final p in room.phones) {
        expect(p.e.pitchRound.buzzTeam, winner.team, reason: p.name);
      }
      room.expectSameState();
    });

    test('après un Faux du MJ, le pitch reste arrêté jusqu\'à « Reprendre » ; la main passe', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      await room.go();
      final red = room.guests[0];
      final blue = room.guests[1];
      room.wait(1000);
      red.e.buzz(red.team);
      await settle();
      expect(room.host.e.pitchRound.buzzTeam, 0);
      // Un joueur ne valide pas : seul le MJ.
      blue.e.judge(correct: true);
      await settle();
      expect(room.host.e.pitchRound.buzzTeam, 0);
      // Aucun chrono : 20 s plus tard, l'équipe répond toujours.
      room.wait(20000);
      expect(room.host.e.pitchRound.buzzTeam, 0);
      room.host.e.judge(correct: false);
      await settle();
      final words = room.host.e.pitchRound.wordsShownAt(room.host.e.now);
      for (final p in room.phones) {
        expect(p.e.pitchRound.locked, {0}, reason: p.name);
        expect(p.e.pitchRound.awaitingResume, isTrue, reason: p.name);
      }
      // Le pitch reste arrêté : plus de mot, plus de buzz.
      room.wait(5000);
      expect(room.host.e.pitchRound.wordsShownAt(room.host.e.now), words);
      blue.e.buzz(blue.team);
      await settle();
      expect(room.host.e.pitchRound.buzzTeam, isNull);
      // Un joueur ne reprend pas ; le MJ reprend.
      blue.e.gmReady();
      await settle();
      expect(room.host.e.pitchRound.awaitingResume, isTrue);
      room.host.e.gmReady();
      await settle();
      for (final p in room.phones) {
        expect(p.e.pitchRound.awaitingResume, isFalse, reason: p.name);
      }
      // L'équipe fautive est bloquée ; l'autre buzze.
      red.e.buzz(red.team);
      blue.e.buzz(blue.team);
      await settle();
      for (final p in room.phones) {
        expect(p.e.pitchRound.buzzTeam, 1, reason: p.name);
      }
      room.expectSameState();
    });

    test('un buzz de la question précédente ne vaut pas pour la suivante', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      await room.go();
      final blue = room.guests[1];
      // Le joueur buzze avec une vue en retard : la question a changé entre-temps.
      final staleKey = blue.t.referee!.buzzKey()!;
      room.host.e.skip();
      room.host.e.next();
      await settle();
      final took = await blue.backend.takeBuzzer(room.code,
          game: blue.t.game, key: staleKey, team: blue.team, atMs: blue.e.now);
      expect(took, isFalse);
      expect(room.host.e.pitchRound.index, 1);
      expect(room.host.e.pitchRound.buzzTeam, isNull);
    });
  });

  group('Actions des joueurs', () {
    test('seul le MJ valide ; deux ✓ simultanés ne comptent qu\'une fois', () async {
      // 3 équipes : MJ + un téléphone par équipe (4 téléphones).
      final room = await _Room.create(guests: 3, teams: const [..._teams, PartyTeam('Les Verts', 2)]);
      addTearDown(room.dispose);
      expect([for (final p in room.guests) p.team], [0, 1, 2]);
      await room.start(_plan(pitches: 0, choices: 0));
      await room.go(); // manche 1 vide
      await room.transition();
      await room.go(); // manche 2 vide
      await room.transition();
      await room.go(); // manche 3
      room.host.e.gmReady(); // « Commencer »
      await settle();
      expect(room.host.e.stage, PartyStage.round3);
      final r = room.host.e.pingPongRound;
      expect(r.currentTeam, 0);
      // Les Bleus et les Verts ne valident pas : refusé.
      room.guests[1].e.judge(correct: true);
      room.guests[2].e.judge(correct: true);
      await settle();
      expect(r.answers, 0);
      expect(room.host.t.rejectedIntents, 2);
      // Le MJ valide deux fois d'affilée avec la même vue : une seule compte.
      room.host.e.judge(correct: true);
      await settle();
      expect(r.answers, 1);
      expect(r.currentTeam, 1);
      room.expectSameState();
    });

    test('l\'hôte refuse ce qui ne revient pas à son auteur', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan(pitches: 0));
      await room.go(); // manche 1 vide
      await room.transition();
      await room.go(); // manche 2
      final r = room.host.e.choiceRound;
      expect(r.targetTeam, 0);
      final red = room.guests[0];
      final blue = room.guests[1];
      // Le MJ est le lecteur.
      expect(room.host.t.referee!.isReader(room.host.me), isTrue);
      expect(red.t.referee!.isReader(red.me), isFalse);
      // Les Bleus tentent de répondre à la place des Rouges : refusé.
      blue.e.choose(0, r.current.correct);
      // Un faux joueur écrit au nom d'un autre : refusé.
      blue.backend.forgeIntent(room.code, blue.t.game, ChooseAction(blue.e.now, 0, 1, by: 'g1'), by: 'g2');
      // Un joueur qui n'est pas MJ ne mène pas la partie : refusé.
      blue.e.skip();
      await settle();
      expect(r.step, ChoiceStep.reading);
      expect(room.host.t.rejectedIntents, 3);
      // Les Rouges répondent eux-mêmes, sans attendre le MJ.
      red.e.choose(0, r.current.correct);
      await settle();
      expect(r.step, ChoiceStep.revealed);
      expect(room.host.e.scores, [PartyRules.choicePoints, 0]);
      room.expectSameState();
    });

    test('panneau du MJ : pause générale, correction de score, fin de manche ; les joueurs ne peuvent pas', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      await room.go();
      final red = room.guests[0];
      room.wait(1000);
      // Un joueur n'a pas accès au panneau.
      red.e.hold(true);
      red.e.adjustScore(0, 1);
      red.e.endRound();
      await settle();
      expect(room.host.e.held, isFalse);
      expect(room.host.e.scores, [0, 0]);
      expect(room.host.t.rejectedIntents, 3);
      // Le MJ met en pause : le pitch s'arrête pour tous.
      final words = room.host.e.pitchRound.wordsShownAt(room.host.e.now);
      room.host.e.hold(true);
      await settle();
      room.wait(10000);
      for (final p in room.phones) {
        expect(p.e.held, isTrue, reason: p.name);
        expect(p.e.pitchRound.wordsShownAt(p.e.now), words, reason: p.name);
      }
      red.e.buzz(red.team); // rien ne passe pendant la pause
      await settle();
      expect(room.host.e.pitchRound.buzzTeam, isNull);
      room.host.e.hold(false);
      await settle();
      room.wait(PartyRules.pitchWordMs);
      for (final p in room.phones) {
        expect(p.e.pitchRound.wordsShownAt(p.e.now), words + 1, reason: 'la pause n\'est pas décomptée: ${p.name}');
      }
      // Correction de score, visible partout.
      room.host.e.adjustScore(1, 1);
      room.host.e.adjustScore(0, -1); // jamais sous zéro
      await settle();
      for (final p in room.phones) {
        expect(p.e.scores, [0, 1], reason: p.name);
        expect(p.e.corrections.last.team, 0, reason: p.name);
      }
      // Fin de manche immédiate : transition « Fin de la manche 1 ».
      room.host.e.endRound();
      await settle();
      for (final p in room.phones) {
        expect(p.e.outro, 1, reason: p.name);
        expect(p.e.finishedRoundNumber, 1, reason: p.name);
      }
      room.expectSameState();
    });

    test('transition entre les manches : fin de manche, scores, annonce, puis la manche', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan(pitches: 0));
      await room.go(); // manche 1 vide : elle finit tout de suite
      for (final p in room.phones) {
        expect(p.e.outro, 1, reason: p.name);
        expect(p.e.intro, isFalse, reason: p.name);
      }
      room.guests[0].e.next(); // un joueur ne passe pas l'écran
      await settle();
      expect(room.host.e.outro, 1);
      room.host.e.next();
      await settle();
      expect(room.host.e.outro, 2);
      room.host.e.startRound(); // pas avant l'annonce
      await settle();
      expect(room.host.e.outro, 2);
      room.host.e.next();
      await settle();
      expect(room.host.e.outro, 0);
      expect(room.host.e.intro, isTrue);
      expect(room.host.e.stage, PartyStage.round2);
      room.expectSameState();
    });
  });

  group('Robustesse', () {
    test('un joueur perd le réseau et revient avec le même code', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      await room.go();
      final red = room.guests[0];
      final blue = room.guests[1];
      // Coupure : le téléphone des Rouges disparaît.
      await red.dispose();
      room.wait(1200);
      blue.e.buzz(blue.team);
      await settle();
      expect(room.host.e.pitchRound.buzzTeam, 1);
      room.host.e.skip(); // le MJ passe
      room.host.e.next();
      await settle();
      expect(room.host.e.pitchRound.index, 1);
      // Retour avec le code : même identifiant, même équipe, même état.
      final back = await PartyRoomSession.join(
          backend: red.backend, code: room.code.toLowerCase(), name: 'Joueur 1', localNowMs: red.backend.localNowMs);
      expect(back.error, isNull);
      red.session = back.session!;
      expect(red.session.isNewMember, isFalse);
      expect(red.team, 0);
      red.open(_plan());
      expect(red.t.replaying, isTrue);
      await settle();
      expect(red.t.replaying, isFalse);
      room.expectSameState();
      expect(red.e.pitchRound.index, 1);
      // Il rejoue normalement.
      red.e.buzz(red.team);
      await settle();
      expect(room.host.e.pitchRound.buzzTeam, 0);
      room.expectSameState();
    });

    test('l\'hôte quitte : la soirée se termine pour tous', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      await room.host.session.leave();
      await settle();
      for (final p in room.guests) {
        expect(p.session.ended, isTrue, reason: p.name);
        expect(p.session.endReason, PartyEndReason.hostLeft, reason: p.name);
      }
      // Le code ne mène plus à rien.
      final late = room.server.phone('g9');
      final joined = await PartyRoomSession.join(backend: late, code: room.code, name: 'Retard');
      expect(joined.error, PartyJoinError.ended);
    });

    test('l\'hôte ne répond plus : on l\'attend, puis la soirée se termine', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      final guest = room.guests[0].session;
      room.wait(50 * 1000);
      guest.checkHost();
      expect(guest.hostLate, isTrue);
      expect(guest.ended, isFalse);
      // L'hôte revient : son battement efface l'alerte.
      await room.host.backend.heartbeat(room.code);
      await settle();
      guest.checkHost();
      expect(guest.hostLate, isFalse);
      // Puis plus rien pendant plus de 3 minutes.
      room.wait(PartyRoomLimits.hostGoneAfter.inMilliseconds + 1000);
      guest.checkHost();
      expect(guest.ended, isFalse, reason: 'deux constats de suite');
      guest.checkHost();
      expect(guest.ended, isTrue);
      expect(guest.endReason, PartyEndReason.hostGone);
    });

    test('un salon de plus de 24 h est ignoré ; un code inconnu aussi', () async {
      final room = await _Room.create(guests: 0);
      addTearDown(room.dispose);
      room.wait(const Duration(hours: 24, minutes: 1).inMilliseconds);
      final b = room.server.phone('g7');
      final old = await PartyRoomSession.join(backend: b, code: room.code, name: 'Lina', localNowMs: b.localNowMs);
      expect(old.error, PartyJoinError.expired);
      final unknown = await PartyRoomSession.join(backend: b, code: 'ZZZZ', name: 'Lina', localNowMs: b.localNowMs);
      expect(unknown.error, PartyJoinError.notFound);
      final bad = await PartyRoomSession.join(backend: b, code: 'AB', name: 'Lina', localNowMs: b.localNowMs);
      expect(bad.error, PartyJoinError.notFound);
    });

    test('règles absentes : la création échoue proprement', () async {
      final server = MemoryRoomServer()..rejectWrites = true;
      final b = server.phone('host');
      await expectLater(
        PartyRoomSession.create(backend: b, hostName: 'Damien', mode: PartyMode.family, teams: _teams, locale: 'fr'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Finale aux dés en connecté', () {
    /// Amène le salon à la finale (manches vides), les Rouges (guests[0])
    /// ayant 3 points.
    Future<_Room> toFinale() async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan(pitches: 1, choices: 0, themes: 0));
      await room.go();
      // Manche 1 : les Rouges marquent 3 points, validés par le MJ.
      room.wait(300);
      room.guests[0].e.buzz(room.guests[0].team);
      await settle();
      room.host.e.judge(correct: true);
      await settle();
      expect(room.host.e.scores, [3, 0]);
      room.host.e.next();
      await settle();
      await room.transition();
      await room.go(); // manche 2 vide
      await room.transition();
      await room.go(); // manche 3 vide
      await room.transition();
      expect(room.host.e.stage, PartyStage.finale);
      expect(room.host.e.finaleRound, isA<DiceFinal>());
      await room.go(); // annonce de la finale
      return room;
    }

    test('un seul lancer par le MJ ; « On a trouvé ! », Juste ou Faux à voix haute, chacun son tour', () async {
      final room = await toFinale();
      final red = room.guests[0];
      final blue = room.guests[1];
      // Un joueur d'équipe ne lance pas les dés : refusé par l'hôte.
      red.e.rollDice(math.Random(3));
      await settle();
      expect((room.host.e.finaleRound as DiceFinal).step, DiceStep.rolling);
      room.host.e.rollDice(math.Random(4));
      await settle();
      room.host.e.rollDice(math.Random(5)); // déjà lancé : ignoré
      await settle();
      final f = room.host.e.finaleRound as DiceFinal;
      expect(f.step, DiceStep.racing);
      for (final p in room.phones) {
        expect((p.e.finaleRound as DiceFinal).roll, f.roll, reason: '${p.name} : mêmes dés partout');
      }
      expect(f.headStarts[0], PartyRules.headStartChars(score: 3, diceTotal: f.diceTotal, charCount: f.clueLength));
      expect(f.headStarts[1], 0);
      room.wait(PartyRules.diceCountdownMs + 2500);
      for (final p in room.phones) {
        final pf = p.e.finaleRound as DiceFinal;
        expect(pf.revealedFor(1, p.e.now), 2, reason: p.name);
        expect(pf.pitchFor(1, p.e.now), f.pitchFor(1, room.host.e.now), reason: p.name);
        expect(pf.titleMask(p.e.now), f.titleMask(room.host.e.now), reason: p.name);
      }
      // Les Rouges appuient sur « On a trouvé ! » : la révélation s'arrête pour tous.
      red.e.buzz(red.team);
      await settle();
      for (final p in room.phones) {
        expect((p.e.finaleRound as DiceFinal).buzzTeam, 0, reason: p.name);
      }
      final frozen = f.revealedFor(1, room.host.e.now);
      room.wait(5000);
      expect(f.revealedFor(1, room.host.e.now), frozen);
      // Un joueur ne dit pas Juste ou Faux : seul le MJ.
      blue.e.judge(correct: true);
      await settle();
      expect(f.step, DiceStep.racing);
      room.host.e.judge(correct: false);
      await settle();
      expect(f.lastWrongTeam, 0);
      // Chacun son tour : les Rouges ne rebuzzent pas, les Bleus oui.
      red.e.buzz(red.team);
      await settle();
      expect(f.buzzTeam, isNull);
      blue.e.buzz(blue.team);
      await settle();
      expect(f.buzzTeam, 1);
      room.host.e.judge(correct: true);
      await settle();
      for (final p in room.phones) {
        final pf = p.e.finaleRound as DiceFinal;
        expect(pf.winner, 1, reason: p.name);
        expect(p.e.diceWinner, 1, reason: p.name);
      }
      room.host.e.next();
      await settle();
      for (final p in room.phones) {
        expect(p.e.stage, PartyStage.end, reason: p.name);
        expect(p.e.ranks, [2, 1], reason: 'victoire directe des Bleus malgré le score');
      }
      room.expectSameState();
    });

    test('PAUSE 10 s en connecté : page drôle chez les autres, écran figé chez l\'équipe, une pause à la fois', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan(pitches: 0, choices: 0, themes: 0));
      await room.go();
      for (var i = 0; i < 3; i++) {
        await room.transition();
        await room.go(); // manches vides, puis la finale
      }
      final red = room.guests[0];
      final blue = room.guests[1];
      room.host.e.rollDice(math.Random(1));
      await settle();
      room.wait(PartyRules.diceCountdownMs + 1500);
      // Les Rouges et les Bleus appuient sur PAUSE presque ensemble : une
      // seule pause passe, celle qui arrive la première au journal.
      red.e.pause(red.team);
      blue.e.pause(blue.team);
      await settle();
      for (final p in room.phones) {
        final f = p.e.finaleRound as DiceFinal;
        expect(f.pauses.map((x) => x.team), [red.team], reason: p.name);
        expect(f.hiddenFor(blue.team, p.e.now), isTrue, reason: '${p.name} : page drôle');
        expect(f.hiddenFor(red.team, p.e.now), isFalse, reason: '${p.name} : écran figé');
        expect(f.canPause(blue.team, p.e.now), isFalse, reason: '${p.name} : bouton grisé');
      }
      // Pendant la pause, personne ne buzze.
      blue.e.buzz(blue.team);
      await settle();
      expect((room.host.e.finaleRound as DiceFinal).buzzTeam, isNull);
      // 10 s plus tard : la révélation reprend, et les Bleus peuvent mettre pause.
      room.wait(PartyRules.dicePauseMs + 200);
      final f = room.host.e.finaleRound as DiceFinal;
      expect(f.hiddenFor(blue.team, room.host.e.now), isFalse);
      expect(f.revealedFor(blue.team, room.host.e.now), 1, reason: '1,7 s de course hors pause');
      blue.e.pause(blue.team);
      await settle();
      expect(f.pauses.map((x) => x.team), [red.team, blue.team]);
      expect(f.hiddenFor(red.team, room.host.e.now), isTrue);
      room.expectSameState();
    });

    test('revanche : nouvelle partie dans le même salon, nouvelle graine', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      final firstSeed = room.host.session.room.config.seed;
      for (final p in room.phones) {
        await p.closeGame();
      }
      await room.host.session.startGame(rng: math.Random(99));
      await settle();
      for (final p in room.phones) {
        expect(p.session.room.game, 2, reason: p.name);
        p.open(_plan());
      }
      room.host.e.startParty();
      await settle();
      expect(room.host.session.room.config.seed, isNot(firstSeed));
      room.expectSameState();
      expect(room.guests[0].e.stage, PartyStage.round1);
    });
  });

  group('Arbitre', () {
    test('contexte : change quand la question ou le tour change, pas sinon', () async {
      final room = await _Room.create();
      addTearDown(room.dispose);
      await room.start(_plan());
      final referee = PartyReferee(room.host.e);
      final intro = referee.contextKey();
      await room.go();
      final q1 = referee.contextKey();
      expect(q1, isNot(intro));
      room.wait(5000);
      expect(referee.contextKey(), q1, reason: 'le temps qui passe ne change rien');
      expect(PartyReferee.needsContext(const BuzzAction(0, 0)), isFalse);
      expect(PartyReferee.needsContext(const JudgeAction(0, correct: true)), isTrue);
      expect(PartyReferee.canPilot(room.guests[0].me, isHost: false), isFalse);
      expect(PartyReferee.canPilot(room.host.me, isHost: true), isTrue);
    });
  });
}

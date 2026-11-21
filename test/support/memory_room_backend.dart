import 'dart:async';

import 'package:cine_devinette/soiree/party_actions.dart';
import 'package:cine_devinette/soiree/party_clock.dart';
import 'package:cine_devinette/soiree/party_config.dart';
import 'package:cine_devinette/soiree/party_room.dart';

/// Le serveur d'un salon en mémoire, pour les tests du mode connecté : il
/// tient le même rôle que Firestore (documents, flux d'écoute,
/// transactions, horodatage serveur), et chaque [MemoryRoomBackend]
/// simule un téléphone qui lui parle.
///
/// Le temps « vrai » est celui du serveur ([clock]) ; chaque téléphone a
/// sa propre heure locale, décalée de `skewMs`. Les notifications arrivent
/// en différé (comme un réseau), d'où [settle] dans les tests.
class MemoryRoomServer {
  MemoryRoomServer({int startMs = 1800000000000}) : clock = ManualPartyClock(startMs);

  final ManualPartyClock clock;

  final Map<String, Map<String, Object?>> rooms = {};
  final Map<String, Map<String, Map<String, Object?>>> players = {};
  final Map<String, Map<String, Map<String, Object?>>> log = {};
  final Map<String, Map<String, Map<String, Object?>>> intents = {};
  final Map<String, Map<String, Object?>> buzzer = {};
  final Map<String, int> buzzerVersion = {};
  int _intentIds = 0;

  /// Écritures refusées (pour simuler des règles Firestore non publiées).
  bool rejectWrites = false;

  final Set<void Function()> _watchers = {};

  MemoryRoomBackend phone(String uid, {int skewMs = 0, int upMs = 40, int downMs = 40}) =>
      MemoryRoomBackend(this, uid, skewMs: skewMs, upMs: upMs, downMs: downMs);

  void _changed() {
    for (final w in List.of(_watchers)) {
      w();
    }
  }

  void _checkWrite() {
    if (rejectWrites) throw StateError('permission-denied');
  }

  /// Laisse passer les notifications et les transactions en cours.
  static Future<void> settle([int rounds = 30]) async {
    for (var i = 0; i < rounds; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}

class MemoryRoomBackend implements PartyRoomBackend {
  MemoryRoomBackend(this.server, this.uid, {required this.skewMs, required this.upMs, required this.downMs});

  final MemoryRoomServer server;

  @override
  final String uid;

  /// Avance de l'horloge locale du téléphone sur celle du serveur.
  final int skewMs;

  /// Latence aller et retour d'une écriture (pour la mesure d'horloge).
  final int upMs;
  final int downMs;

  int localNowMs() => server.clock.nowMs() + skewMs;

  int get _serverNow => server.clock.nowMs();

  Future<void> _net() => Future<void>.delayed(Duration.zero);

  Stream<T> _watch<T>(T Function() read) {
    late final StreamController<T> controller;
    void push() {
      if (!controller.isClosed) controller.add(read());
    }

    controller = StreamController<T>(
      onListen: () {
        server._watchers.add(push);
        scheduleMicrotask(push);
      },
      onCancel: () => server._watchers.remove(push),
    );
    return controller.stream;
  }

  // ─── Salon ───

  PartyRoomInfo? _room(String code) {
    final data = server.rooms[code];
    if (data == null) return null;
    return PartyRoomInfo.fromJson(code, data,
        createdAtMs: (data['createdAt'] as num?)?.toInt(), hostSeenAtMs: (data['hostSeenAt'] as num?)?.toInt());
  }

  @override
  Future<PartyRoomInfo?> fetchRoom(String code) async {
    await _net();
    return _room(code);
  }

  @override
  Future<bool> createRoom(PartyRoomInfo room) async {
    await _net();
    server._checkWrite();
    if (server.rooms.containsKey(room.code)) return false;
    server.rooms[room.code] = {
      ...room.toJson(),
      'config': room.config.toJson(),
      'createdAt': _serverNow,
      'hostSeenAt': _serverNow,
    };
    server._changed();
    return true;
  }

  @override
  Future<void> updateRoom(String code, {RoomStatus? status, int? game, PartyConfig? config, String? endReason}) async {
    await _net();
    server._checkWrite();
    final data = server.rooms[code];
    if (data == null) throw StateError('not-found');
    if (data['hostUid'] != uid) throw StateError('permission-denied');
    if (status != null) data['status'] = status.name;
    if (game != null) data['game'] = game;
    if (config != null) data['config'] = config.toJson();
    if (endReason != null) data['endReason'] = endReason;
    data['hostSeenAt'] = _serverNow;
    server._changed();
  }

  @override
  Future<void> heartbeat(String code) async {
    await _net();
    server._checkWrite();
    final data = server.rooms[code];
    if (data == null || data['hostUid'] != uid) throw StateError('permission-denied');
    data['hostSeenAt'] = _serverNow;
    server._changed();
  }

  @override
  Stream<PartyRoomInfo?> watchRoom(String code) => _watch(() => _room(code));

  // ─── Joueurs ───

  List<PartyMember> _members(String code) => [
        for (final e in (server.players[code] ?? const <String, Map<String, Object?>>{}).entries)
          PartyMember.fromJson(e.key, e.value),
      ];

  @override
  Future<PartyMember?> fetchMember(String code, String uid) async {
    await _net();
    final data = server.players[code]?[uid];
    return data == null ? null : PartyMember.fromJson(uid, data);
  }

  @override
  Future<List<PartyMember>> fetchMembers(String code) async {
    await _net();
    return _members(code);
  }

  @override
  Future<void> joinMember(String code, PartyMember member) async {
    await _net();
    server._checkWrite();
    if (member.uid != uid) throw StateError('permission-denied');
    server.players.putIfAbsent(code, () => {})[uid] = {...member.toJson(), 'joinedAt': _serverNow};
    server._changed();
  }

  @override
  Future<void> updateMember(String code, PartyMember member) async {
    await _net();
    server._checkWrite();
    // Règles Firestore : soi-même, ou l'hôte (maître du jeu choisi par l'hôte).
    if (member.uid != uid && server.rooms[code]?['hostUid'] != uid) throw StateError('permission-denied');
    final data = server.players[code]?[member.uid];
    if (data == null) throw StateError('not-found');
    data.addAll(member.toJson());
    server._changed();
  }

  @override
  Stream<List<PartyMember>> watchMembers(String code) => _watch(() => _members(code));

  // ─── Horloge commune : la sonde traverse le réseau avec sa latence ───

  @override
  Future<void> writeServerTime(String code) async {
    server._checkWrite();
    final data = server.players[code]?[uid];
    if (data == null) throw StateError('not-found');
    server.clock.advance(upMs);
    data['probe'] = _serverNow;
    server.clock.advance(downMs);
    await _net();
  }

  @override
  Future<int?> readServerTime(String code) async {
    await _net();
    server.clock.advance(upMs + downMs);
    return (server.players[code]?[uid]?['probe'] as num?)?.toInt();
  }

  // ─── Journal (hôte) ───

  @override
  Future<void> appendLog(String code, int game, int seq, PartyAction action) async {
    await _net();
    server._checkWrite();
    if (server.rooms[code]?['hostUid'] != uid) throw StateError('permission-denied');
    server.log.putIfAbsent(code, () => {})['$game-$seq'] = {'game': game, 'seq': seq, 'action': action.toJson()};
    server._changed();
  }

  @override
  Stream<List<PartyLogEntry>> watchLog(String code, int game) => _watch(() => [
        for (final e in (server.log[code] ?? const <String, Map<String, Object?>>{}).values)
          if (e['game'] == game)
            PartyLogEntry(e['seq'] as int, PartyAction.fromJson((e['action'] as Map).cast<String, Object?>())),
      ]);

  // ─── Actions des joueurs ───

  @override
  Future<void> sendIntent(String code, int game, PartyAction action, String ctx) async {
    await _net();
    server._checkWrite();
    if (action.by != uid) throw StateError('permission-denied');
    server.intents.putIfAbsent(code, () => {})['i${++server._intentIds}'] = {
      'game': game,
      'by': uid,
      'action': action.toJson(),
      'ctx': ctx,
    };
    server._changed();
  }

  /// Faux joueur : écrit une action au nom de [by] (test des refus).
  void forgeIntent(String code, int game, PartyAction action, {required String by, String ctx = ''}) {
    server.intents.putIfAbsent(code, () => {})['i${++server._intentIds}'] = {
      'game': game,
      'by': by,
      'action': action.toJson(),
      'ctx': ctx,
    };
    server._changed();
  }

  @override
  Stream<List<PartyIntent>> watchIntents(String code, int game) => _watch(() => [
        for (final e in (server.intents[code] ?? const <String, Map<String, Object?>>{}).entries)
          if (e.value['game'] == game)
            PartyIntent(
              id: e.key,
              by: e.value['by'] as String,
              action: PartyAction.fromJson((e.value['action'] as Map).cast<String, Object?>()),
              ctx: e.value['ctx'] as String,
            ),
      ]);

  // ─── Buzzer ───

  @override
  Future<void> openBuzzer(String code, BuzzerState state) async {
    await _net();
    server._checkWrite();
    if (server.rooms[code]?['hostUid'] != uid) throw StateError('permission-denied');
    server.buzzer[code] = state.toJson();
    server.buzzerVersion[code] = (server.buzzerVersion[code] ?? 0) + 1;
    server._changed();
  }

  @override
  Stream<BuzzerState?> watchBuzzer(String code) => _watch(() {
        final data = server.buzzer[code];
        return data == null ? null : BuzzerState.fromJson(data);
      });

  /// Transaction optimiste, comme Firestore : lecture, puis écriture
  /// seulement si le document n'a pas bougé entre-temps ; sinon on
  /// recommence. Deux téléphones qui buzzent ensemble lisent tous les deux
  /// « ouvert », mais un seul peut écrire.
  @override
  Future<bool> takeBuzzer(String code, {required int game, required String key, required int team, required int atMs}) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      await _net();
      final version = server.buzzerVersion[code] ?? 0;
      final data = server.buzzer[code];
      // Le temps que la lecture revienne et que l'écriture parte.
      await _net();
      if (data == null || data['open'] != true || data['game'] != game || data['key'] != key) return false;
      if ((server.buzzerVersion[code] ?? 0) != version) continue;
      server._checkWrite();
      server.buzzer[code] = {...data, 'open': false, 'team': team, 'by': uid, 'at': atMs};
      server.buzzerVersion[code] = version + 1;
      server._changed();
      return true;
    }
    return false;
  }
}

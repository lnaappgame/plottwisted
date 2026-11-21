import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;

import 'party_actions.dart';
import 'party_config.dart';
import 'party_room.dart';

/// Le salon du mode Soirée dans Firestore : `soiree_rooms/{code}` et ses
/// sous-collections `players`, `intents`, `log` et `buzzer` (voir
/// party_room.dart et les règles dans firestore.rules).
///
/// Chaque document porte un champ `expireAt` (25 h) pour la règle TTL de
/// la console Firebase.
class FirestorePartyBackend implements PartyRoomBackend {
  FirestorePartyBackend(this._db, this.uid);

  final FirebaseFirestore _db;

  @override
  final String uid;

  static const String rooms = 'soiree_rooms';
  static const GetOptions _fromServer = GetOptions(source: Source.server);

  DocumentReference<Map<String, dynamic>> _room(String code) => _db.collection(rooms).doc(code);
  CollectionReference<Map<String, dynamic>> _players(String code) => _room(code).collection('players');
  CollectionReference<Map<String, dynamic>> _log(String code) => _room(code).collection('log');
  CollectionReference<Map<String, dynamic>> _intents(String code) => _room(code).collection('intents');
  DocumentReference<Map<String, dynamic>> _buzzer(String code) => _room(code).collection('buzzer').doc('state');

  static Timestamp _expiry() => Timestamp.fromDate(DateTime.now().add(PartyRoomLimits.keepFor));

  static int? _ms(Object? value) => switch (value) {
        Timestamp t => t.millisecondsSinceEpoch,
        num n => n.toInt(),
        _ => null,
      };

  static PartyRoomInfo? _roomFrom(String code, Map<String, dynamic>? data) {
    if (data == null) return null;
    try {
      return PartyRoomInfo.fromJson(code, data,
          createdAtMs: _ms(data['createdAt']), hostSeenAtMs: _ms(data['hostSeenAt']));
    } catch (_) {
      return null;
    }
  }

  // ─── Salon ───

  @override
  Future<PartyRoomInfo?> fetchRoom(String code) async {
    final snap = await _room(code).get(_fromServer);
    return snap.exists ? _roomFrom(code, snap.data()) : null;
  }

  @override
  Future<bool> createRoom(PartyRoomInfo room) => _db.runTransaction((tx) async {
        final ref = _room(room.code);
        final snap = await tx.get(ref);
        if (snap.exists) return false;
        tx.set(ref, {
          ...room.toJson(),
          'createdAt': FieldValue.serverTimestamp(),
          'hostSeenAt': FieldValue.serverTimestamp(),
          'expireAt': _expiry(),
        });
        return true;
      });

  @override
  Future<void> updateRoom(String code, {RoomStatus? status, int? game, PartyConfig? config, String? endReason}) =>
      _room(code).update({
        if (status != null) 'status': status.name,
        if (game != null) 'game': game,
        if (config != null) 'config': config.toJson(),
        if (endReason != null) 'endReason': endReason,
        'hostSeenAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> heartbeat(String code) => _room(code).update({'hostSeenAt': FieldValue.serverTimestamp()});

  @override
  Stream<PartyRoomInfo?> watchRoom(String code) =>
      _room(code).snapshots().map((s) => s.exists ? _roomFrom(code, s.data()) : null);

  // ─── Joueurs ───

  static List<PartyMember> _membersFrom(QuerySnapshot<Map<String, dynamic>> snap) => [
        for (final d in snap.docs) PartyMember.fromJson(d.id, d.data()),
      ];

  @override
  Future<PartyMember?> fetchMember(String code, String uid) async {
    final snap = await _players(code).doc(uid).get(_fromServer);
    final data = snap.data();
    return snap.exists && data != null ? PartyMember.fromJson(uid, data) : null;
  }

  @override
  Future<List<PartyMember>> fetchMembers(String code) async => _membersFrom(await _players(code).get(_fromServer));

  @override
  Future<void> joinMember(String code, PartyMember member) => _players(code).doc(member.uid).set({
        ...member.toJson(),
        'joinedAt': FieldValue.serverTimestamp(),
        'expireAt': _expiry(),
      });

  @override
  Future<void> updateMember(String code, PartyMember member) => _players(code).doc(member.uid).update(member.toJson());

  @override
  Stream<List<PartyMember>> watchMembers(String code) => _players(code).snapshots().map(_membersFrom);

  // ─── Horloge commune ───

  @override
  Future<void> writeServerTime(String code) => _players(code).doc(uid).update({'probe': FieldValue.serverTimestamp()});

  @override
  Future<int?> readServerTime(String code) async => _ms((await _players(code).doc(uid).get(_fromServer)).data()?['probe']);

  // ─── Journal de la partie (hôte) ───

  static String _logId(int game, int seq) => '$game-${seq.toString().padLeft(5, '0')}';

  @override
  Future<void> appendLog(String code, int game, int seq, PartyAction action) => _log(code).doc(_logId(game, seq)).set({
        'game': game,
        'seq': seq,
        'action': action.toJson(),
        'expireAt': _expiry(),
      });

  @override
  Stream<List<PartyLogEntry>> watchLog(String code, int game) =>
      _log(code).where('game', isEqualTo: game).snapshots().map((snap) => [
            for (final d in snap.docs)
              if (_action(d.data()['action']) case final action?) PartyLogEntry((d.data()['seq'] as num).toInt(), action),
          ]);

  static PartyAction? _action(Object? json) {
    if (json is! Map) return null;
    try {
      return PartyAction.fromJson(json.cast<String, Object?>());
    } catch (_) {
      return null;
    }
  }

  // ─── Actions des joueurs ───

  @override
  Future<void> sendIntent(String code, int game, PartyAction action, String ctx) => _intents(code).add({
        'game': game,
        'by': uid,
        'action': action.toJson(),
        'ctx': ctx,
        'expireAt': _expiry(),
      });

  @override
  Stream<List<PartyIntent>> watchIntents(String code, int game) =>
      _intents(code).where('game', isEqualTo: game).snapshots().map((snap) => [
            for (final d in snap.docs)
              if (_action(d.data()['action']) case final action?)
                PartyIntent(id: d.id, by: d.data()['by'] as String? ?? '', action: action, ctx: d.data()['ctx'] as String? ?? ''),
          ]);

  // ─── Buzzer ───

  @override
  Future<void> openBuzzer(String code, BuzzerState state) =>
      _buzzer(code).set({...state.toJson(), 'expireAt': _expiry()});

  @override
  Stream<BuzzerState?> watchBuzzer(String code) => _buzzer(code).snapshots().map((s) {
        final data = s.data();
        if (!s.exists || data == null) return null;
        try {
          return BuzzerState.fromJson(data);
        } catch (_) {
          return null;
        }
      });

  @override
  Future<bool> takeBuzzer(String code, {required int game, required String key, required int team, required int atMs}) =>
      _db.runTransaction((tx) async {
        final ref = _buzzer(code);
        final data = (await tx.get(ref)).data();
        if (data == null || data['open'] != true || data['game'] != game || data['key'] != key) return false;
        tx.update(ref, {'open': false, 'team': team, 'by': uid, 'at': atMs});
        return true;
      });
}

/// Configuration Firebase pour le web, passée à la construction :
/// `flutter build web --dart-define=PT_FIREBASE_WEB_API_KEY=… --dart-define=PT_FIREBASE_WEB_APP_ID=…`
/// (application web à déclarer dans la console Firebase). Sans elle, le
/// mode connecté reste indisponible dans le navigateur ; le mode « un seul
/// téléphone » marche toujours.
FirebaseOptions? _webOptions() {
  const apiKey = String.fromEnvironment('PT_FIREBASE_WEB_API_KEY');
  const appId = String.fromEnvironment('PT_FIREBASE_WEB_APP_ID');
  const projectId = String.fromEnvironment('PT_FIREBASE_PROJECT_ID', defaultValue: 'plot-twisted-dd42d');
  const senderId = String.fromEnvironment('PT_FIREBASE_SENDER_ID', defaultValue: '486275850711');
  if (apiKey.isEmpty || appId.isEmpty) return null;
  return const FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    projectId: projectId,
    messagingSenderId: senderId,
    authDomain: '$projectId.firebaseapp.com',
  );
}

/// Prépare Firebase et l'identifiant anonyme du joueur pour le mode
/// connecté. Null si ce n'est pas possible (pas de configuration sur cet
/// appareil, pas de réseau) : l'écran le dit, sans planter.
Future<PartyRoomBackend?> connectFirestorePartyBackend() async {
  try {
    if (Firebase.apps.isEmpty) {
      if (kIsWeb) {
        final options = _webOptions();
        if (options == null) return null;
        await Firebase.initializeApp(options: options);
      } else if (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS) {
        // main.dart l'initialise aussi en tâche de fond : un second appel
        // renvoie la même application.
        await Firebase.initializeApp();
      } else {
        return null;
      }
    }
  } catch (_) {
    if (Firebase.apps.isEmpty) return null;
  }
  try {
    final auth = FirebaseAuth.instance;
    // Sur le web, la session anonyme est restaurée de façon asynchrone :
    // on l'attend pour garder le même identifiant après un rechargement.
    final restored = await auth.authStateChanges().first.timeout(const Duration(seconds: 5), onTimeout: () => auth.currentUser);
    final user = restored ?? (await auth.signInAnonymously()).user;
    if (user == null) return null;
    return FirestorePartyBackend(FirebaseFirestore.instance, user.uid);
  } catch (_) {
    return null;
  }
}

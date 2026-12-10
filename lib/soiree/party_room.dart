/// Mode Soirée connecté (phase 2) : le salon en ligne, ses membres, son
/// buzzer et l'interface de stockage qui le porte.
///
/// Tout ce fichier est en Dart pur. Le stockage réel (Firestore) est dans
/// party_room_firestore.dart ; les tests utilisent une implémentation en
/// mémoire (test/support/memory_room_backend.dart) qui simule plusieurs
/// téléphones autour du même serveur.
///
/// Organisation d'un salon `soiree_rooms/{code}` :
/// - le document du salon, écrit par l'hôte seul : statut (lobby, playing,
///   ended), numéro de partie, configuration, heure de création et
///   battement de cœur de l'hôte ;
/// - `players/{uid}` : un document par joueur, écrit par ce joueur
///   (prénom, équipe, rôle) ;
/// - `intents/{auto}` : les actions envoyées par les joueurs (✓ ✗, A B C D,
///   dés, propositions de titre…) ;
/// - `log/{partie-numéro}` : le journal ordonné de la partie, écrit par
///   l'hôte seul. Chaque téléphone le rejoue dans l'ordre ;
/// - `buzzer/state` : le buzzer commun, pris par transaction (le premier
///   gagne).
library;

import 'dart:math' as math;

import 'party_actions.dart';
import 'party_clock.dart';
import 'party_config.dart';

/// Codes de salon : 4 lettres sans caractères ambigus. Ni I ni L (pris pour
/// un 1), ni O ni Q (pris pour un 0) ; pas de chiffres.
class PartyRoomCode {
  PartyRoomCode._();

  static const String alphabet = 'ABCDEFGHJKMNPRSTUVWXYZ';
  static const int length = 4;

  static String generate(math.Random rng) =>
      String.fromCharCodes([for (var i = 0; i < length; i++) alphabet.codeUnitAt(rng.nextInt(alphabet.length))]);

  static bool isValid(String code) => code.length == length && code.split('').every(alphabet.contains);

  /// Saisie d'un code : majuscules, sans accents ni espaces, lettres du code
  /// seulement, 4 au plus.
  static String normalize(String input) {
    final upper = input.toUpperCase();
    final kept = upper.split('').where(alphabet.contains).join();
    return kept.length > length ? kept.substring(0, length) : kept;
  }

  /// Contenu du QR code du salon : le lien de la page de téléchargement
  /// ([storeLink], qui ignore le paramètre en plus) avec le code en
  /// paramètre `salon`. Scanné depuis « Rejoindre une soirée », il donne le
  /// code ; scanné avec l'appareil photo par quelqu'un qui n'a pas le jeu,
  /// il mène au store.
  static String qrPayload(String code, {required String storeLink}) =>
      '$storeLink${storeLink.contains('?') ? '&' : '?'}salon=$code';

  /// Le code d'un QR scanné : le paramètre `salon` d'un lien, ou un code de
  /// 4 lettres tout seul. Null si ce n'est pas un QR de soirée.
  static String? fromScan(String raw) {
    final text = raw.trim();
    final uri = Uri.tryParse(text);
    final param = uri?.queryParameters['salon'];
    if (param != null) {
      final code = param.toUpperCase();
      return isValid(code) ? code : null;
    }
    final code = text.toUpperCase();
    return isValid(code) ? code : null;
  }
}

/// Durées et bornes du salon.
class PartyRoomLimits {
  PartyRoomLimits._();

  /// Un salon créé il y a plus de 24 h est ignoré.
  static const Duration maxAge = Duration(hours: 24);

  /// Durée de vie des documents (champ `expireAt`, règle TTL Firestore) :
  /// un peu plus que [maxAge].
  static const Duration keepFor = Duration(hours: 25);

  static const int maxNameLength = 20;
  static const int maxProposalLength = 60;

  /// Battement de cœur de l'hôte.
  static const Duration heartbeatEvery = Duration(seconds: 20);

  /// Sans battement depuis [hostLateAfter] : « l'hôte ne répond plus ».
  static const Duration hostLateAfter = Duration(seconds: 45);

  /// Sans battement depuis [hostGoneAfter] : la soirée se termine.
  static const Duration hostGoneAfter = Duration(minutes: 3);

  /// Vérification de l'hôte par les autres téléphones.
  static const Duration hostCheckEvery = Duration(seconds: 5);
}

enum RoomStatus { lobby, playing, ended }

/// Pourquoi une soirée s'est terminée pour ce téléphone.
enum PartyEndReason {
  /// L'hôte a quitté la soirée (ou l'a fermée en partant).
  hostLeft,

  /// L'hôte ne donne plus signe de vie depuis [PartyRoomLimits.hostGoneAfter].
  hostGone,

  /// Ce téléphone a quitté la soirée.
  left,
}

/// Un joueur du salon : prénom, équipe, ou maître du jeu (MJ) dédié.
class PartyMember {
  final String uid;
  final String name;

  /// Équipe (0 à 3), ou null pour le MJ dédié (hors équipe) ou un joueur
  /// qui n'a pas encore choisi.
  final int? team;
  final bool gm;

  const PartyMember({required this.uid, required this.name, this.team, this.gm = false});

  PartyMember copyWith({String? name, int? team, bool? gm, bool clearTeam = false}) => PartyMember(
        uid: uid,
        name: name ?? this.name,
        team: clearTeam ? null : team ?? this.team,
        gm: gm ?? this.gm,
      );

  /// Champs du document `players/{uid}` (sans les dates, écrites par le
  /// stockage). Équipe -1 = aucune.
  Map<String, Object?> toJson() => {'name': name, 'team': team ?? -1, 'role': gm ? 'gm' : 'player'};

  factory PartyMember.fromJson(String uid, Map<String, Object?> json) {
    final team = (json['team'] as num?)?.toInt() ?? -1;
    return PartyMember(
      uid: uid,
      name: json['name'] as String? ?? '',
      team: team < 0 ? null : team,
      gm: json['role'] == 'gm',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PartyMember && other.uid == uid && other.name == name && other.team == team && other.gm == gm;

  @override
  int get hashCode => Object.hash(uid, name, team, gm);
}

/// Le document du salon.
class PartyRoomInfo {
  final String code;
  final String hostUid;
  final String hostName;
  final RoomStatus status;

  /// Numéro de la partie en cours : 0 dans le salon d'attente, puis 1, 2…
  /// (une revanche ouvre une nouvelle partie dans le même salon).
  final int game;

  /// Configuration de la partie (Famille ou Amis, équipes, MJ, graine,
  /// langue). Dans le salon d'attente : équipes et public seulement.
  final PartyConfig config;

  /// Soirée choisie (contenu) : pour l'instant la soirée d'essai.
  final String content;

  /// Heure du serveur (ms) : création du salon, dernier battement de l'hôte.
  final int? createdAtMs;
  final int? hostSeenAtMs;
  final String? endReason;

  const PartyRoomInfo({
    required this.code,
    required this.hostUid,
    required this.hostName,
    required this.status,
    required this.game,
    required this.config,
    this.content = 'essai',
    this.createdAtMs,
    this.hostSeenAtMs,
    this.endReason,
  });

  bool get ended => status == RoomStatus.ended;

  /// Salon créé il y a plus de 24 h (heure du serveur [nowMs]).
  bool isExpired(int nowMs) => createdAtMs != null && nowMs - createdAtMs! > PartyRoomLimits.maxAge.inMilliseconds;

  PartyRoomInfo copyWith({RoomStatus? status, int? game, PartyConfig? config, String? endReason}) => PartyRoomInfo(
        code: code,
        hostUid: hostUid,
        hostName: hostName,
        status: status ?? this.status,
        game: game ?? this.game,
        config: config ?? this.config,
        content: content,
        createdAtMs: createdAtMs,
        hostSeenAtMs: hostSeenAtMs,
        endReason: endReason ?? this.endReason,
      );

  /// Champs écrits par l'hôte (les dates sont ajoutées par le stockage).
  Map<String, Object?> toJson() => {
        'hostUid': hostUid,
        'hostName': hostName,
        'status': status.name,
        'game': game,
        'config': config.toJson(),
        'content': content,
        if (endReason != null) 'endReason': endReason,
      };

  factory PartyRoomInfo.fromJson(String code, Map<String, Object?> json, {int? createdAtMs, int? hostSeenAtMs}) =>
      PartyRoomInfo(
        code: code,
        hostUid: json['hostUid'] as String,
        hostName: json['hostName'] as String? ?? '',
        status: RoomStatus.values.asNameMap()[json['status']] ?? RoomStatus.ended,
        game: (json['game'] as num?)?.toInt() ?? 0,
        config: PartyConfig.fromJson((json['config'] as Map).cast<String, Object?>()),
        content: json['content'] as String? ?? 'essai',
        createdAtMs: createdAtMs,
        hostSeenAtMs: hostSeenAtMs,
        endReason: json['endReason'] as String?,
      );
}

/// Le buzzer commun d'une partie. L'hôte l'ouvre pour chaque occasion de
/// buzzer ([key] décrit la question et les équipes déjà bloquées) ; un
/// joueur le prend par transaction, seulement s'il est ouvert pour la même
/// occasion : le premier gagne.
class BuzzerState {
  final int game;

  /// Numéro d'ouverture, croissant dans la partie.
  final int slot;
  final String key;
  final bool open;
  final int? team;
  final String? by;
  final int? atMs;

  const BuzzerState({
    required this.game,
    required this.slot,
    required this.key,
    required this.open,
    this.team,
    this.by,
    this.atMs,
  });

  Map<String, Object?> toJson() =>
      {'game': game, 'slot': slot, 'key': key, 'open': open, 'team': team, 'by': by, 'at': atMs};

  factory BuzzerState.fromJson(Map<String, Object?> json) => BuzzerState(
        game: (json['game'] as num).toInt(),
        slot: (json['slot'] as num).toInt(),
        key: json['key'] as String,
        open: json['open'] as bool,
        team: (json['team'] as num?)?.toInt(),
        by: json['by'] as String?,
        atMs: (json['at'] as num?)?.toInt(),
      );
}

/// Une action envoyée par un joueur, en attente de l'hôte.
class PartyIntent {
  final String id;
  final String by;
  final PartyAction action;

  /// État de la partie vu par le joueur au moment d'agir (voir
  /// PartyReferee.contextKey) : l'hôte écarte une validation, un « suivant »
  /// ou un « passer » qui visait une question déjà dépassée.
  final String ctx;

  const PartyIntent({required this.id, required this.by, required this.action, required this.ctx});
}

/// Une ligne du journal de la partie.
class PartyLogEntry {
  final int seq;
  final PartyAction action;
  const PartyLogEntry(this.seq, this.action);
}

/// Le stockage du salon, vu d'un téléphone. Firestore en vrai ; en mémoire
/// dans les tests.
///
/// Les heures renvoyées (création du salon, battement de l'hôte, sonde
/// d'horloge) sont celles du SERVEUR, en millisecondes.
abstract interface class PartyRoomBackend {
  /// Identifiant anonyme Firebase du joueur sur ce téléphone.
  String get uid;

  /// Salon [code], lu sur le serveur ; null s'il n'existe pas.
  Future<PartyRoomInfo?> fetchRoom(String code);

  /// Crée le salon s'il n'existe pas encore (heure de création = heure du
  /// serveur). Faux si le code est déjà pris.
  Future<bool> createRoom(PartyRoomInfo room);

  /// L'hôte change le statut, la partie ou la configuration.
  Future<void> updateRoom(String code, {RoomStatus? status, int? game, PartyConfig? config, String? endReason});

  /// Battement de cœur de l'hôte (heure du serveur).
  Future<void> heartbeat(String code);

  Stream<PartyRoomInfo?> watchRoom(String code);

  Future<PartyMember?> fetchMember(String code, String uid);
  Future<List<PartyMember>> fetchMembers(String code);

  /// Premier passage dans le salon (heure d'arrivée = heure du serveur).
  Future<void> joinMember(String code, PartyMember member);

  /// Changement de prénom, d'équipe ou de rôle (son propre document).
  Future<void> updateMember(String code, PartyMember member);

  Stream<List<PartyMember>> watchMembers(String code);

  /// Horloge commune : écrit l'heure du serveur dans le document du joueur
  /// (la future se termine quand le serveur a confirmé l'écriture)…
  Future<void> writeServerTime(String code);

  /// … puis la relit (ms).
  Future<int?> readServerTime(String code);

  Future<void> appendLog(String code, int game, int seq, PartyAction action);
  Stream<List<PartyLogEntry>> watchLog(String code, int game);

  Future<void> sendIntent(String code, int game, PartyAction action, String ctx);
  Stream<List<PartyIntent>> watchIntents(String code, int game);

  Future<void> openBuzzer(String code, BuzzerState state);
  Stream<BuzzerState?> watchBuzzer(String code);

  /// Prend le buzzer par transaction, seulement s'il est ouvert pour la
  /// partie [game] et l'occasion [key]. Vrai si ce téléphone l'a eu.
  Future<bool> takeBuzzer(String code, {required int game, required String key, required int team, required int atMs});
}

/// Ouvre la connexion au salon en ligne, ou null si le mode connecté n'est
/// pas disponible sur cet appareil. Firestore en vrai
/// (connectFirestorePartyBackend), la mémoire dans les tests.
typedef PartyBackendConnector = Future<PartyRoomBackend?> Function();

/// Horloge du téléphone recalée sur celle du serveur : [offsetMs] est
/// estimé par [ClockOffsetEstimator].
class SyncedPartyClock implements PartyClock {
  SyncedPartyClock(this.localNowMs, {this.offsetMs = 0});

  /// Heure locale du téléphone (ms) : DateTime.now en vrai, simulée dans
  /// les tests.
  final int Function() localNowMs;
  int offsetMs;

  @override
  int nowMs() => localNowMs() + offsetMs;
}

/// Estimation de l'écart entre l'heure du téléphone et celle du serveur.
///
/// Une mesure : heure locale avant d'écrire un horodatage serveur, heure
/// locale quand le serveur a confirmé, et l'horodatage relu. Le serveur a
/// écrit vers le milieu de l'aller-retour, d'où une erreur d'au plus la
/// moitié de l'aller-retour. On garde la mesure à l'aller-retour le plus
/// court, la plus précise.
class ClockOffsetEstimator {
  final List<({int rttMs, int offsetMs})> samples = [];

  void add({required int sentLocalMs, required int serverMs, required int ackLocalMs}) {
    final rtt = ackLocalMs - sentLocalMs;
    if (rtt < 0) return;
    samples.add((rttMs: rtt, offsetMs: serverMs - (sentLocalMs + ackLocalMs) ~/ 2));
  }

  /// Écart retenu (serveur − local), ou null sans mesure.
  int? get offsetMs => samples.isEmpty ? null : samples.reduce((a, b) => a.rttMs <= b.rttMs ? a : b).offsetMs;

  /// Précision de l'estimation : la moitié de l'aller-retour retenu.
  int? get precisionMs => samples.isEmpty ? null : samples.map((s) => s.rttMs).reduce(math.min) ~/ 2;
}

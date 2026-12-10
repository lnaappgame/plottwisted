import 'dart:async';
import 'dart:math' as math;

import 'party_config.dart';
import 'party_connected_transport.dart';
import 'party_room.dart';

/// Pourquoi on n'a pas pu rejoindre une soirée.
enum PartyJoinError {
  /// Le mode connecté n'est pas disponible sur cet appareil (Firebase).
  unavailable,

  /// Aucune soirée avec ce code.
  notFound,

  /// Soirée créée il y a plus de 24 h.
  expired,

  /// Soirée terminée (l'hôte est parti).
  ended,

  /// Réseau, ou refus du serveur.
  network,
}

/// Ce qui empêche l'hôte de lancer la partie.
enum PartyStartProblem { tooFewPlayers, tooManyPlayers, emptyTeam, noTeam, noGm }

/// Une soirée connectée, vue d'un téléphone : le salon, ses joueurs, le
/// rôle de chacun, l'horloge commune, et la vie de l'hôte.
///
/// - L'hôte crée le salon ([create]), donne le code, puis lance la partie
///   ([startGame]) et les revanches. Il envoie un battement de cœur toutes
///   les 20 s. S'il quitte ([leave] ou [dispose]), la soirée se termine
///   pour tous.
/// - Un joueur rejoint avec le code ([join]). S'il perd le réseau, il
///   revient avec le même code : même identifiant anonyme, donc même
///   équipe, et le journal de la partie lui redonne le même état.
class PartyRoomSession {
  PartyRoomSession._({
    required this.backend,
    required this.code,
    required this.isHost,
    required int Function() localNowMs,
    required this.room,
  }) : clock = SyncedPartyClock(localNowMs);

  final PartyRoomBackend backend;
  final String code;
  final bool isHost;

  /// Horloge commune : heure du téléphone recalée sur celle du serveur.
  final SyncedPartyClock clock;
  final ClockOffsetEstimator estimator = ClockOffsetEstimator();

  PartyRoomInfo room;
  List<PartyMember> members = const [];

  /// Vrai si ce téléphone vient d'entrer dans le salon pour la première
  /// fois (faux pour un retour après coupure) : c'est lui qui compte dans
  /// `party_join`.
  bool isNewMember = false;

  bool ended = false;
  PartyEndReason? endReason;

  /// L'hôte ne donne plus signe de vie depuis 45 s.
  bool hostLate = false;

  String get uid => backend.uid;

  final List<void Function()> _listeners = [];
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _timer;
  int _staleChecks = 0;
  bool _disposed = false;

  void addListener(void Function() l) => _listeners.add(l);
  void removeListener(void Function() l) => _listeners.remove(l);

  void _notify() {
    for (final l in List.of(_listeners)) {
      l();
    }
  }

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;

  // ─── Créer, rejoindre ───

  /// L'hôte crée un salon avec un code libre, et y entre dans la première
  /// équipe.
  static Future<PartyRoomSession> create({
    required PartyRoomBackend backend,
    required String hostName,
    required PartyMode mode,
    required List<PartyTeam> teams,
    required String locale,
    String content = 'essai',
    int Function()? localNowMs,
    math.Random? rng,
  }) async {
    final random = rng ?? math.Random();
    final name = _cleanName(hostName);
    for (var attempt = 0; attempt < 12; attempt++) {
      final code = PartyRoomCode.generate(random);
      final room = PartyRoomInfo(
        code: code,
        hostUid: backend.uid,
        hostName: name,
        status: RoomStatus.lobby,
        game: 0,
        config: PartyConfig(
          mode: mode,
          players: 0,
          teams: teams,
          gm: GmMode.dedicated,
          seed: 0,
          link: PartyLink.connected,
          locale: locale,
        ),
        content: content,
      );
      if (!await backend.createRoom(room)) continue;
      final session = PartyRoomSession._(
        backend: backend,
        code: code,
        isHost: true,
        localNowMs: localNowMs ?? _systemNow,
        room: room,
      );
      await backend.joinMember(code, PartyMember(uid: backend.uid, name: name, gm: true));
      session.isNewMember = true;
      session.members = [PartyMember(uid: backend.uid, name: name, gm: true)];
      await session._start();
      return session;
    }
    throw StateError('Aucun code de salon libre');
  }

  /// Un joueur rejoint le salon [code] sous le prénom [name]. S'il y était
  /// déjà (même identifiant anonyme), il retrouve son équipe et son rôle.
  static Future<({PartyRoomSession? session, PartyJoinError? error})> join({
    required PartyRoomBackend backend,
    required String code,
    required String name,
    int Function()? localNowMs,
  }) async {
    final c = PartyRoomCode.normalize(code);
    if (!PartyRoomCode.isValid(c)) return (session: null, error: PartyJoinError.notFound);
    final now = localNowMs ?? _systemNow;
    try {
      final room = await backend.fetchRoom(c);
      if (room == null) return (session: null, error: PartyJoinError.notFound);
      // Heure du téléphone : une marge de 24 h rend l'écart d'horloge
      // négligeable ici (les règles Firestore refont le contrôle).
      if (room.isExpired(now())) return (session: null, error: PartyJoinError.expired);
      if (room.ended || room.hostUid == backend.uid) {
        // L'hôte ne peut pas reprendre un salon qu'il a quitté : on le
        // ferme pour tout le monde, il en crée un nouveau.
        if (!room.ended) await backend.updateRoom(c, status: RoomStatus.ended, endReason: PartyEndReason.hostLeft.name);
        return (session: null, error: PartyJoinError.ended);
      }
      final session = PartyRoomSession._(backend: backend, code: c, isHost: false, localNowMs: now, room: room);
      final cleanName = _cleanName(name);
      final existing = await backend.fetchMember(c, backend.uid);
      if (existing == null) {
        final members = await backend.fetchMembers(c);
        final me = PartyMember(uid: backend.uid, name: cleanName, team: _smallestTeam(room.config.teamCount, members));
        await backend.joinMember(c, me);
        session.isNewMember = true;
        session.members = [...members, me];
      } else {
        final me = cleanName.isEmpty || cleanName == existing.name ? existing : existing.copyWith(name: cleanName);
        if (me != existing) await backend.updateMember(c, me);
        session.members = await backend.fetchMembers(c);
      }
      await session._start();
      return (session: session, error: null);
    } catch (_) {
      return (session: null, error: PartyJoinError.network);
    }
  }

  static String _cleanName(String name) {
    final n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    return n.length > PartyRoomLimits.maxNameLength ? n.substring(0, PartyRoomLimits.maxNameLength) : n;
  }

  static int _smallestTeam(int teamCount, List<PartyMember> members) {
    var best = 0;
    var bestCount = 1 << 30;
    for (var t = 0; t < teamCount; t++) {
      final n = members.where((m) => m.team == t).length;
      if (n < bestCount) {
        best = t;
        bestCount = n;
      }
    }
    return best;
  }

  Future<void> _start() async {
    await syncClock();
    _subs.add(backend.watchRoom(code).listen(_onRoom, onError: (_) {}));
    _subs.add(backend.watchMembers(code).listen(_onMembers, onError: (_) {}));
    if (isHost) {
      _timer = Timer.periodic(PartyRoomLimits.heartbeatEvery, (_) => _heartbeat());
    } else {
      _timer = Timer.periodic(PartyRoomLimits.hostCheckEvery, (_) => checkHost());
    }
  }

  /// Horloge commune : quelques mesures de l'heure du serveur ; on garde la
  /// plus précise (voir ClockOffsetEstimator).
  Future<void> syncClock({int probes = 3}) async {
    for (var i = 0; i < probes; i++) {
      try {
        final sent = clock.localNowMs();
        await backend.writeServerTime(code);
        final ack = clock.localNowMs();
        final server = await backend.readServerTime(code);
        if (server != null) estimator.add(sentLocalMs: sent, serverMs: server, ackLocalMs: ack);
      } catch (_) {
        // Sans mesure, l'horloge reste celle du téléphone.
      }
    }
    final offset = estimator.offsetMs;
    if (offset != null) clock.offsetMs = offset;
  }

  void _onRoom(PartyRoomInfo? r) {
    if (_disposed) return;
    if (r == null) {
      _end(PartyEndReason.hostLeft);
      return;
    }
    room = r;
    _staleChecks = 0;
    if (r.ended) {
      _end(PartyEndReason.hostLeft);
      return;
    }
    if (!isHost) _updateHostLate();
    _notify();
  }

  void _onMembers(List<PartyMember> list) {
    if (_disposed) return;
    members = list;
    _notify();
  }

  Future<void> _heartbeat() async {
    if (ended || _disposed) return;
    try {
      await backend.heartbeat(code);
    } catch (_) {}
  }

  bool _updateHostLate() {
    final seen = room.hostSeenAtMs;
    if (seen == null) return false;
    final late = clock.nowMs() - seen > PartyRoomLimits.hostLateAfter.inMilliseconds;
    if (late == hostLate) return false;
    hostLate = late;
    return true;
  }

  /// Vérifie que l'hôte donne signe de vie. Au-delà de 3 minutes sans
  /// battement, constaté deux fois de suite (un téléphone qui sort de veille
  /// reçoit d'abord un salon un peu ancien), la soirée se termine.
  void checkHost() {
    if (isHost || ended || _disposed) return;
    final seen = room.hostSeenAtMs;
    if (seen == null) return;
    final changed = _updateHostLate();
    if (clock.nowMs() - seen > PartyRoomLimits.hostGoneAfter.inMilliseconds) {
      if (++_staleChecks >= 2) {
        _end(PartyEndReason.hostGone);
        return;
      }
    } else {
      _staleChecks = 0;
    }
    if (changed) _notify();
  }

  void _end(PartyEndReason reason) {
    if (ended) return;
    ended = true;
    endReason = reason;
    _timer?.cancel();
    _notify();
  }

  // ─── Salon d'attente ───

  PartyMember? memberOf(String uid) {
    for (final m in members) {
      if (m.uid == uid) return m;
    }
    return null;
  }

  PartyMember? get me => memberOf(uid);

  List<PartyMember> membersOfTeam(int team) => [for (final m in members) if (!m.gm && m.team == team) m];

  PartyMember? get gm {
    for (final m in members) {
      if (m.gm) return m;
    }
    return null;
  }

  /// Le maître du jeu est toujours obligatoire en mode connecté (l'hôte par
  /// défaut) : le choix du MJ est toujours proposé.
  bool get gmOffered => true;

  /// Ce joueur peut-il prendre le rôle de MJ (libre, ou c'est déjà lui) ?
  bool get gmAvailable => gm == null || gm!.uid == uid;

  /// L'hôte désigne [uid] maître du jeu : l'ancien MJ rejoint la plus petite
  /// équipe.
  Future<void> makeGm(String target) async {
    if (!isHost || ended) return;
    final next = memberOf(target);
    if (next == null || next.gm) return;
    final old = gm;
    final updated = <PartyMember>[next.copyWith(gm: true, clearTeam: true)];
    if (old != null) updated.add(old.copyWith(gm: false, team: _smallestTeam(room.config.teamCount, members)));
    members = [for (final m in members) updated.firstWhere((u) => u.uid == m.uid, orElse: () => m)];
    _notify();
    for (final m in updated) {
      await backend.updateMember(code, m);
    }
  }

  Future<void> chooseTeam(int team) => _updateMe((m) => m.copyWith(team: team, gm: false));

  Future<void> chooseGm() async {
    if (!gmAvailable) return;
    await _updateMe((m) => m.copyWith(gm: true, clearTeam: true));
  }

  Future<void> _updateMe(PartyMember Function(PartyMember) change) async {
    final current = me;
    if (current == null) return;
    final next = change(current);
    members = [for (final m in members) m.uid == uid ? next : m];
    _notify();
    await backend.updateMember(code, next);
  }

  /// Ce qui manque pour lancer la partie, ou null.
  ({PartyStartProblem problem, int? team})? get startProblem {
    final teamCount = room.config.teamCount;
    if (members.length < PartyConfig.minPlayers) {
      return (problem: PartyStartProblem.tooFewPlayers, team: PartyConfig.minPlayers - members.length);
    }
    if (gm == null) return (problem: PartyStartProblem.noGm, team: null);
    if (members.length > PartyConfig.maxPlayers) return (problem: PartyStartProblem.tooManyPlayers, team: null);
    if (members.any((m) => !m.gm && (m.team == null || m.team! >= teamCount))) {
      return (problem: PartyStartProblem.noTeam, team: null);
    }
    for (var t = 0; t < teamCount; t++) {
      if (membersOfTeam(t).isEmpty) return (problem: PartyStartProblem.emptyTeam, team: t);
    }
    return null;
  }

  /// L'hôte lance une partie (la première, ou une revanche) : nouvelle
  /// graine, nombre de joueurs et MJ selon le salon.
  Future<PartyConfig?> startGame({math.Random? rng}) async {
    if (!isHost || ended || startProblem != null) return null;
    final base = room.config;
    final config = PartyConfig(
      mode: base.mode,
      players: members.length,
      teams: base.teams,
      gm: GmMode.dedicated,
      seed: (rng ?? math.Random()).nextInt(1 << 31),
      link: PartyLink.connected,
      locale: base.locale,
    );
    final game = room.game + 1;
    await backend.updateRoom(code, status: RoomStatus.playing, game: game, config: config);
    room = room.copyWith(status: RoomStatus.playing, game: game, config: config);
    _notify();
    return config;
  }

  /// Le transport de la partie en cours (à fermer avec la partie).
  ConnectedPartyTransport openGame() => ConnectedPartyTransport(
        backend: backend,
        code: code,
        game: room.game,
        isHost: isHost,
        clock: clock,
        memberOf: memberOf,
      );

  /// Quitter la soirée. Si c'est l'hôte, elle se termine pour tous.
  Future<void> leave() async {
    if (isHost && !ended) {
      ended = true;
      endReason = PartyEndReason.left;
      try {
        await backend.updateRoom(code, status: RoomStatus.ended, endReason: PartyEndReason.hostLeft.name);
      } catch (_) {}
    } else if (!ended) {
      ended = true;
      endReason = PartyEndReason.left;
    }
    await dispose();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    if (isHost && !ended) {
      // L'hôte s'en va sans passer par « Quitter » : la soirée se termine
      // quand même pour tout le monde.
      ended = true;
      endReason = PartyEndReason.left;
      unawaited(backend
          .updateRoom(code, status: RoomStatus.ended, endReason: PartyEndReason.hostLeft.name)
          .catchError((Object _) {}));
    }
    _disposed = true;
    _timer?.cancel();
    _listeners.clear();
    final cancels = [for (final s in _subs) s.cancel()];
    _subs.clear();
    await Future.wait(cancels);
  }
}

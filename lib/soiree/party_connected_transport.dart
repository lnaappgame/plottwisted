import 'dart:async';

import 'party_actions.dart';
import 'party_clock.dart';
import 'party_engine.dart';
import 'party_referee.dart';
import 'party_room.dart';
import 'party_transport.dart';

/// Transport du mode connecté : chaque joueur sur son téléphone, autour
/// d'un salon en ligne (Firestore en vrai, voir party_room_firestore.dart).
///
/// Le moteur ne change pas : il envoie des actions et applique celles qui
/// lui reviennent, dans l'ordre. Ici, l'ordre commun est le journal de la
/// partie, tenu par l'HÔTE :
/// - l'hôte ajoute ses propres actions au journal et les applique aussitôt ;
/// - un joueur écrit ses actions dans `intents` ; l'hôte les vérifie
///   (auteur, rôle, question encore d'actualité) puis les ajoute au
///   journal ;
/// - le buzz passe par le buzzer commun, pris par transaction : seul le
///   premier gagne, quel que soit le téléphone. L'hôte le reporte ensuite
///   dans le journal ;
/// - chaque téléphone rejoue le journal dans l'ordre. Un joueur qui revient
///   après une coupure rejoue tout depuis le début et retrouve le même état.
///
/// Toutes les actions sont horodatées sur l'horloge commune (heure du
/// serveur estimée) : le pitch mot à mot, les 10 s du ping-pong et les
/// lettres de la finale partent de l'heure de départ inscrite au journal.
class ConnectedPartyTransport implements PartyTransport {
  ConnectedPartyTransport({
    required this.backend,
    required this.code,
    required this.game,
    required this.isHost,
    required this.clock,
    required this.memberOf,
  });

  final PartyRoomBackend backend;
  final String code;

  /// Numéro de la partie dans le salon (une revanche ouvre la suivante).
  final int game;
  final bool isHost;

  @override
  final PartyClock clock;

  /// Membres du salon (pour vérifier l'auteur d'une action).
  final PartyMember? Function(String uid) memberOf;

  String get uid => backend.uid;

  final StreamController<PartyAction> _controller = StreamController<PartyAction>.broadcast(sync: true);
  final List<StreamSubscription<Object?>> _subs = [];
  PartyReferee? _referee;
  bool _closed = false;

  /// Actions appliquées, dans l'ordre du journal.
  final List<PartyAction> applied = [];

  /// Vrai pendant le rattrapage du journal à l'ouverture (reconnexion) :
  /// l'écran ne rejoue ni sons ni mesures pendant ce temps.
  bool get replaying => _replaying;
  bool _replaying = false;

  /// Dernière erreur du stockage (réseau, règles), pour l'écran.
  Object? lastError;

  /// Appelé à chaque erreur du stockage.
  void Function(Object error)? onError;

  /// Actions écartées par l'hôte (rôle ou question dépassée) : pour les
  /// tests et le débogage.
  int rejectedIntents = 0;
  int staleIntents = 0;

  // ─── Hôte ───
  int _seq = 0;
  final Set<String> _seenIntents = {};
  int _slot = 0;
  String? _openKey;
  bool _buzzerOpen = false;
  final Set<int> _handledSlots = {};

  // ─── Joueur ───
  final Map<int, PartyAction> _pending = {};

  @override
  Stream<PartyAction> get actions => _controller.stream;

  PartyReferee? get referee => _referee;

  /// À appeler juste après la création du moteur (qui s'abonne à
  /// [actions] dans son constructeur) : le transport commence alors à
  /// écouter le salon.
  void attach(PartyEngine engine) {
    if (_referee != null) return;
    _referee = PartyReferee(engine);
    if (isHost) {
      _subs.add(backend.watchIntents(code, game).listen(_onIntents, onError: _fail));
      _subs.add(backend.watchBuzzer(code).listen(_onBuzzer, onError: _fail));
    } else {
      _replaying = true;
      _subs.add(backend.watchLog(code, game).listen(_onLog, onError: _fail));
    }
  }

  @override
  Future<void> send(PartyAction action) async {
    if (_closed) return;
    final stamped = action.by == uid ? action : PartyAction.fromJson({...action.toJson(), 'by': uid});
    if (stamped is BuzzAction) return _buzz(stamped);
    if (isHost) {
      _append(stamped);
      return;
    }
    try {
      await backend.sendIntent(code, game, stamped, _referee?.contextKey() ?? '');
    } catch (e) {
      _fail(e);
    }
  }

  // ─── Buzz : transaction sur le buzzer commun ───

  /// Résultat du dernier buzz de ce téléphone (null : aucun, ou en cours).
  bool? lastBuzzWon;

  Future<void> _buzz(BuzzAction action) async {
    final referee = _referee;
    final key = referee?.buzzKey();
    if (referee == null || key == null || !referee.canBuzz(action.team)) return;
    lastBuzzWon = null;
    try {
      lastBuzzWon =
          await backend.takeBuzzer(code, game: game, key: key, team: action.team, atMs: action.atMs);
    } catch (e) {
      lastBuzzWon = false;
      _fail(e);
    }
  }

  // ─── Hôte : journal, actions des joueurs, buzzer ───

  void _append(PartyAction action) {
    if (_closed) return;
    final seq = ++_seq;
    unawaited(backend.appendLog(code, game, seq, action).catchError(_fail));
    _emit(action);
    _syncBuzzer();
  }

  void _onIntents(List<PartyIntent> intents) {
    final fresh = [for (final i in intents) if (!_seenIntents.contains(i.id)) i]
      ..sort((a, b) => a.action.atMs.compareTo(b.action.atMs));
    for (final intent in fresh) {
      _seenIntents.add(intent.id);
      _handleIntent(intent);
    }
  }

  void _handleIntent(PartyIntent intent) {
    final referee = _referee;
    if (referee == null || _closed) return;
    final action = intent.action;
    if (action.by != intent.by || action is BuzzAction || !referee.allows(action, memberOf(intent.by))) {
      rejectedIntents++;
      return;
    }
    if (PartyReferee.needsContext(action) && intent.ctx != referee.contextKey()) {
      staleIntents++;
      return;
    }
    _append(action);
  }

  void _onBuzzer(BuzzerState? state) {
    if (state == null || state.game != game || state.open || state.team == null || state.by == null) return;
    if (state.slot != _slot || !_handledSlots.add(state.slot)) return;
    _buzzerOpen = false;
    final member = memberOf(state.by!);
    if (member != null && member.team == state.team) {
      _append(BuzzAction(state.atMs ?? clock.nowMs(), state.team!, by: state.by!));
    } else {
      _syncBuzzer();
    }
  }

  /// Ouvre le buzzer pour une nouvelle occasion (nouvelle question, ou main
  /// qui passe après une erreur), ou le rouvre si le dernier buzz a été
  /// refusé par le moteur.
  void _syncBuzzer() {
    if (!isHost || _closed) return;
    final key = _referee?.buzzKey();
    if (key == null) {
      _openKey = null;
      return;
    }
    if (key == _openKey && _buzzerOpen) return;
    _openKey = key;
    _buzzerOpen = true;
    _slot++;
    unawaited(backend.openBuzzer(code, BuzzerState(game: game, slot: _slot, key: key, open: true)).catchError(_fail));
  }

  // ─── Joueur : rejeu du journal ───

  void _onLog(List<PartyLogEntry> entries) {
    for (final e in entries) {
      if (e.seq > applied.length) _pending[e.seq] = e.action;
    }
    while (_pending.containsKey(applied.length + 1)) {
      _emit(_pending.remove(applied.length + 1)!);
    }
    _replaying = false;
  }

  void _emit(PartyAction action) {
    if (_closed) return;
    applied.add(action);
    _controller.add(action);
  }

  void _fail(Object error) {
    lastError = error;
    onError?.call(error);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    // Tous les abonnements s'arrêtent tout de suite (on n'attend leurs
    // futures qu'ensuite).
    final cancels = [for (final s in _subs) s.cancel()];
    _subs.clear();
    final closing = _controller.close();
    await Future.wait([...cancels, closing]);
  }
}

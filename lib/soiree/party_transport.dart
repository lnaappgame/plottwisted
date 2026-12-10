import 'dart:async';

import 'party_actions.dart';
import 'party_clock.dart';

/// Couche « transport » du mode Soirée : envoie et reçoit les actions.
///
/// Le moteur (PartyEngine) ne connaît que cette interface. Il envoie les
/// actions de l'interface par [send] et n'applique que celles qui lui
/// reviennent par [actions], dans l'ordre où elles arrivent. Cet ordre est
/// l'ordre commun de la partie : c'est lui qui départage deux buzz presque
/// simultanés.
///
/// - Phase 1 : [LocalPartyTransport], tout sur le même appareil.
/// - Phase 2 : un salon Firestore (code de 4 lettres ou QR). Chaque action
///   y est écrite dans un journal ordonné, et chaque téléphone rejoue le
///   journal dans le même ordre ; le moteur n'a pas à changer.
abstract interface class PartyTransport {
  /// Horloge commune de la partie.
  PartyClock get clock;

  /// Les actions validées, dans l'ordre commun.
  Stream<PartyAction> get actions;

  Future<void> send(PartyAction action);

  Future<void> close();
}

/// Un seul téléphone : chaque action envoyée revient aussitôt, de façon
/// synchrone (l'écran se met à jour dans la même frame que le toucher).
class LocalPartyTransport implements PartyTransport {
  LocalPartyTransport({PartyClock? clock}) : clock = clock ?? SystemPartyClock();

  @override
  final PartyClock clock;

  final StreamController<PartyAction> _controller = StreamController<PartyAction>.broadcast(sync: true);

  /// Journal des actions envoyées, dans l'ordre : utile pour rejouer une
  /// partie (tests) et préfigure le journal du salon en ligne.
  final List<PartyAction> log = [];

  @override
  Stream<PartyAction> get actions => _controller.stream;

  @override
  Future<void> send(PartyAction action) async {
    if (_controller.isClosed) return;
    log.add(action);
    _controller.add(action);
  }

  @override
  Future<void> close() => _controller.close();
}

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Toucher tolérant de la carte (îles, étiquettes, flèches de bord, boutons,
/// et la carte elle-même) : un clic ou un toucher compte même si la souris ou
/// le doigt a un peu bougé, et même si la carte a glissé de quelques points
/// entre-temps.
///
/// Pourquoi : à la souris, la carte part en glissement dès 2 px de mouvement
/// (kPrecisePointerPanSlop) et un toucher ordinaire est alors perdu. Sur PC,
/// il fallait plusieurs clics pour entrer dans l'île de la Bobine (retour de
/// Damien, 02/12/2026).
class MapTap extends StatelessWidget {
  /// Toucher, sans sa position.
  final VoidCallback? onTap;

  /// Toucher, avec sa position (coordonnées globales de l'écran).
  final void Function(Offset globalPosition)? onTapAt;
  final HitTestBehavior behavior;
  final Widget child;

  const MapTap({super.key, this.onTap, this.onTapAt, this.behavior = HitTestBehavior.opaque, required this.child});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null || onTapAt != null;
    return RawGestureDetector(
      behavior: behavior,
      gestures: {
        if (enabled)
          MapTapRecognizer: GestureRecognizerFactoryWithHandlers<MapTapRecognizer>(
            () => MapTapRecognizer(debugOwner: this),
            (r) => r.onTap = (position) {
              onTap?.call();
              onTapAt?.call(position);
            },
          ),
      },
      child: child,
    );
  }
}

/// Reconnaît un toucher bref (moins d'une seconde) dont le point n'a pas
/// bougé de plus de [kTouchSlop] (16 dp à la souris), qu'il ait gagné l'arène
/// des gestes ou non (le glissement de la carte peut l'avoir emporté pour un
/// tout petit mouvement). Un second doigt posé n'importe où annule le
/// toucher (pincement). Un même toucher n'est compté qu'une fois : par le
/// repère le plus haut, jamais aussi par la carte dessous.
class MapTapRecognizer extends OneSequenceGestureRecognizer {
  MapTapRecognizer({super.debugOwner});

  void Function(Offset globalPosition)? onTap;

  static const double mouseTolerance = 16;
  static const Duration maxDuration = Duration(milliseconds: 1000);

  /// Pointeurs dont le toucher a déjà été compté (par un repère).
  static final List<int> _handled = [];

  int? _pointer;
  Offset _down = Offset.zero;
  Duration _downTime = Duration.zero;
  PointerDeviceKind _kind = PointerDeviceKind.touch;
  bool _globalRoute = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    if (onTap == null) return false;
    if (event.kind == PointerDeviceKind.mouse && event.buttons != kPrimaryMouseButton) return false;
    return super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) {
      // Second doigt sur le même repère : un pincement, pas un toucher.
      _cancel();
      return;
    }
    _pointer = event.pointer;
    _down = event.position;
    _downTime = event.timeStamp;
    _kind = event.kind;
    startTrackingPointer(event.pointer, event.transform);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onGlobalEvent);
    _globalRoute = true;
  }

  double get _tolerance => _kind == PointerDeviceKind.touch ? kTouchSlop : mouseTolerance;

  void _onGlobalEvent(PointerEvent event) {
    // Un autre doigt posé ailleurs pendant le toucher : pincement.
    if (event is PointerDownEvent && event.pointer != _pointer) _cancel();
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      if ((event.position - _down).distance > _tolerance) _cancel();
    } else if (event is PointerUpEvent) {
      final pointer = event.pointer, position = event.position;
      final ok = (position - _down).distance <= _tolerance &&
          event.timeStamp - _downTime <= maxDuration &&
          !_handled.contains(pointer);
      if (ok) {
        _handled.add(pointer);
        if (_handled.length > 16) _handled.removeAt(0);
        resolve(GestureDisposition.accepted);
      } else {
        resolve(GestureDisposition.rejected);
      }
      _stop();
      if (ok) invokeCallback<void>('onTap', () => onTap?.call(position));
    } else if (event is PointerCancelEvent) {
      _cancel();
    }
  }

  void _cancel() {
    if (_pointer == null) return;
    resolve(GestureDisposition.rejected);
    _stop();
  }

  void _stop() {
    final p = _pointer;
    _pointer = null;
    if (_globalRoute) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onGlobalEvent);
      _globalRoute = false;
    }
    if (p != null) stopTrackingPointer(p);
  }

  // Perdre l'arène (la carte a glissé de quelques points) n'annule pas le
  // toucher : on continue de suivre le pointeur jusqu'à ce qu'il se lève.
  @override
  void rejectGesture(int pointer) {}

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    if (_globalRoute) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onGlobalEvent);
      _globalRoute = false;
    }
    super.dispose();
  }

  @override
  String get debugDescription => 'map tap';
}

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'indicators.dart';
import 'map_tap.dart';
import 'tilt.dart';

/// Ce qu'affiche la flèche du bord de l'écran quand un repère est hors champ
/// (îles, lieux spéciaux) : son symbole, et la pastille « ! » s'il y a
/// quelque chose à faire.
class EdgeHint {
  final String symbol;
  final bool alert;
  const EdgeHint({required this.symbol, this.alert = false});
}

/// Un repère posé sur la carte (étiquette, île, flèche...) : un widget plat
/// (il reste « debout », non incliné), placé au point [at] de l'image. Il
/// suit le glissement, le zoom et l'inclinaison de la carte.
class MapMarker {
  final Offset at; // en pixels de l'image
  final Widget child;

  /// Décalage du widget par rapport au point, en fraction de sa taille
  /// (-0,5 ; -0,5 = centré ; -0,5 ; -1 = posé dessus).
  final Offset anchor;
  final Key? key;

  /// Garder le repère entier à l'écran (entre les barres du haut et du bas) :
  /// tant que son point est visible, il est décalé vers l'intérieur au lieu
  /// d'être coupé par le bord ; un peu au-delà, il s'efface en restant entier
  /// (jamais d'étiquette tronquée). Un repère qui a une flèche de bord
  /// ([edgeHint]) laisse la place à sa flèche dès que son point sort du champ.
  final bool keepOnScreen;

  /// Décaler le repère s'il chevauche un repère posé avant lui (même option).
  final bool avoidOverlap;

  /// Repère facultatif : masqué s'il ne trouve aucune place libre.
  final bool optional;

  /// Clé d'un autre repère à suivre : posé juste au-dessus de sa position
  /// finale (après décalage), et peint par-dessus tout le reste. S'il y
  /// chevaucherait un autre repère (île, flèche de bord, étiquette, barre,
  /// boutons), il glisse le long de sa cible, ou passe dessous ([childBelow]).
  final Key? attachTo;

  /// Repère attaché : variante peinte quand il passe SOUS sa cible (flèche
  /// tournée vers le haut). Sans elle, il reste au-dessus.
  final Widget? childBelow;

  /// Hors de l'écran : flèche au bord, du côté où se trouve le repère ; un
  /// toucher fait glisser la carte jusqu'à lui.
  final EdgeHint? edgeHint;

  /// Toucher de la flèche de bord quand la carte ne peut pas glisser jusqu'au
  /// repère (déjà en butée, par exemple sur un écran de PC où le continent
  /// tient entier en hauteur) : l'action du repère lui-même (ouvrir l'île).
  /// Sans elle, la flèche fait seulement glisser la carte.
  final VoidCallback? onEdgeTap;

  /// Niveaux de zoom ([MapZoom]) où le repère est montré, bornes comprises
  /// (noms des régions seulement en zoomant, par exemple).
  final int minLevel;
  final int maxLevel;

  const MapMarker({
    required this.at,
    required this.child,
    this.anchor = const Offset(-0.5, -0.5),
    this.key,
    this.keepOnScreen = false,
    this.avoidOverlap = false,
    this.optional = false,
    this.attachTo,
    this.childBelow,
    this.edgeHint,
    this.onEdgeTap,
    this.minLevel = 0,
    this.maxLevel = 99,
  });
}

/// Distance (dp) au-delà du bord sur laquelle un repère [MapMarker.keepOnScreen]
/// dont le point est sorti du champ s'efface (entier, collé au bord).
const double kMarkerFadeDistance = 48;

/// Liseré (dp) gardé libre autour des décors [MapView.keepClear].
const double kKeepClearMargin = 4;

/// Paliers de zoom par défaut (gros plan d'une région) : de loin (0), au
/// cadrage d'arrivée (1), de près (2).
const List<double> kDefaultZoomSteps = [0.82, 1.6];

/// Niveau de zoom courant, lu par les étiquettes : 0 de loin, puis 1, 2...
/// à chaque palier de [MapView.zoomSteps] franchi en zoomant.
class MapZoom extends InheritedWidget {
  final int level;
  const MapZoom({super.key, required this.level, required super.child});

  /// [zoom] = échelle courante / échelle du cadrage d'arrivée.
  static int levelFor(double zoom, [List<double> steps = kDefaultZoomSteps]) => steps.where((s) => zoom > s).length;

  static int of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MapZoom>()?.level ?? 1;

  @override
  bool updateShouldNotify(MapZoom old) => old.level != level;
}

/// Pilotage de la vue depuis l'écran (zooms animés, retour au cadrage
/// d'arrivée, aller jusqu'à un point).
class MapViewController {
  _MapViewState? _state;

  /// Zoom animé jusqu'à ce que [imageRect] remplisse la largeur de l'écran.
  Future<void> zoomTo(Rect imageRect, {Duration duration = const Duration(milliseconds: 420)}) =>
      _state?._zoomTo(imageRect, duration) ?? Future.value();

  /// Retour animé au cadrage d'arrivée (dézoom au retour d'une région).
  Future<void> zoomHome({Duration duration = const Duration(milliseconds: 520)}) =>
      _state?._animateTo(_state!._homeTx, _state!._homeTy, _state!._homeS, duration) ?? Future.value();

  /// Zoom animé d'un facteur, autour du centre de l'écran (boutons + et −).
  Future<void> zoomBy(double factor) => _state?._zoomBy(factor) ?? Future.value();

  /// Glisse la carte jusqu'à centrer [imagePoint].
  Future<void> panTo(Offset imagePoint) => _state?._panTo(imagePoint) ?? Future.value();

  /// Point de l'écran correspondant au point [imagePoint] de l'image.
  Offset? screenOf(Offset imagePoint) => _state?._screenOf(imagePoint);

  /// Rectangle (écran) où l'on VOIT le repère de clé [key] au dernier
  /// affichage : sa flèche au bord de l'écran s'il est hors champ, sinon là où
  /// il a été posé (après les décalages anti-chevauchement) ; null s'il n'est
  /// pas affiché. Sert aux bulles d'aide (viser le repère tel qu'il est vu).
  Rect? markerRect(Key key) => _state?._edgeRects[key] ?? _state?._markerRects[key];

  /// Emprise à l'écran des décors [MapView.keepClear] au dernier affichage,
  /// dans le même ordre (vérifiée par les tests de chevauchement).
  List<Rect> get keepClearRects => List.unmodifiable(_state?._keepClearRects ?? const <Rect>[]);
}

/// Une image posée sur la carte : le continent entier, ou le gros plan d'une
/// région sur son cadre. [overlay] (calque d'état, à la résolution du masque)
/// est peint sur le même rectangle. [feather] : bords fondus dans ce qui est
/// dessous (gros plan posé sur le continent).
class MapLayer {
  final ui.Image image;
  final ui.Image? overlay;
  final Rect rect;
  final bool feather;

  /// Toile du soir, peinte sur l'image avec l'opacité [duskOpacity] (0 à 1),
  /// sous le calque d'état : le gros plan passe du jour au soir en fondu.
  final ui.Image? dusk;
  final double duskOpacity;
  const MapLayer(
      {required this.image,
      required this.rect,
      this.overlay,
      this.feather = false,
      this.dusk,
      this.duskOpacity = 0});

  @override
  bool operator ==(Object other) =>
      other is MapLayer &&
      other.image == image &&
      other.overlay == overlay &&
      other.rect == rect &&
      other.feather == feather &&
      other.dusk == dusk &&
      other.duskOpacity == duskOpacity;

  @override
  int get hashCode => Object.hash(image, overlay, rect, feather, dusk, duskOpacity);
}

/// Carte inclinée (perspective 15°), glisser pour explorer, pincer (ou + / −)
/// pour zoomer, toucher pour choisir. Les images sont peintes sur un plateau
/// penché, dans le repère de la carte ([contentSize], repère projeté de
/// map.json) ; les repères restent droits.
class MapView extends StatefulWidget {
  final Size contentSize;
  final List<MapLayer> layers;
  final double tiltDeg;

  /// Échelle d'arrivée : [coverRect] remplit l'écran (gros plan de région), ou
  /// bien la carte remplit la hauteur utile ([fitHeight], continent en
  /// portrait), ou la carte est contenue entière.
  final Rect? coverRect;
  final bool fitHeight;

  /// Point de la carte à centrer à l'arrivée (sinon le milieu).
  final Offset? initialFocus;
  final List<MapMarker> markers;
  final void Function(Offset point) onTap;

  /// Fin d'un glissement ou d'un zoom : point de la carte au centre de l'écran.
  final void Function(Offset center)? onViewSettled;
  final MapViewController? controller;

  /// Marges du haut et du bas (barres posées sur la carte) : cadrage
  /// d'arrivée, flèches de bord et boutons de zoom en tiennent compte.
  final double topInset;
  final double bottomInset;

  /// Couleur de la mer autour de l'image (celle du bord de l'image, pour
  /// qu'aucune couture ne se voie).
  final Color seaColor;

  /// Échelle d'arrivée relative au mode choisi.
  final double containFactor;

  /// Boutons + et − (en bas à droite).
  final bool zoomButtons;

  /// Paliers du niveau de zoom ([MapZoom]), en zoom relatif au cadrage
  /// d'arrivée.
  final List<double> zoomSteps;

  /// Décors peints à laisser visibles (rectangles en pixels de l'image) : les
  /// repères « avoidOverlap » s'en écartent comme des boutons de zoom, à tous
  /// les niveaux de zoom.
  final List<Rect> keepClear;

  const MapView({
    super.key,
    required this.contentSize,
    required this.layers,
    required this.onTap,
    this.onViewSettled,
    this.tiltDeg = 15,
    this.coverRect,
    this.fitHeight = false,
    this.initialFocus,
    this.markers = const [],
    this.controller,
    this.topInset = 0,
    this.bottomInset = 0,
    this.seaColor = const Color(0xFF11315D),
    this.containFactor = 0.96,
    this.zoomButtons = false,
    this.zoomSteps = kDefaultZoomSteps,
    this.keepClear = const [],
  });

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> with SingleTickerProviderStateMixin {
  double _tx = 0, _ty = 0, _s = 1;
  double _homeTx = 0, _homeTy = 0, _homeS = 1;
  Size? _size;
  TiltProjection? _proj;
  double _minS = 0.1;
  double _maxS = 1.1;
  final Map<Key, Rect> _markerRects = {};
  final Map<Key, Rect> _edgeRects = {};
  final List<Rect> _keepClearRects = [];

  double _s0 = 1;
  Offset _focusImage = Offset.zero;

  late final AnimationController _anim = AnimationController(vsync: this);
  Animation<double>? _curve;
  ({double tx, double ty, double s})? _from, _to;

  double get _w => widget.contentSize.width;
  double get _h => widget.contentSize.height;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _anim.addListener(() {
      final from = _from, to = _to, c = _curve;
      if (from == null || to == null || c == null) return;
      final t = c.value;
      setState(() {
        _s = ui.lerpDouble(from.s, to.s, t)!;
        _tx = ui.lerpDouble(from.tx, to.tx, t)!;
        _ty = ui.lerpDouble(from.ty, to.ty, t)!;
      });
    });
  }

  @override
  void didUpdateWidget(MapView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    if (old.contentSize != widget.contentSize) _size = null; // nouvelle carte : nouveau cadrage
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _settleTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _layout(Size size) {
    if (_size == size && _proj != null) return;
    final first = _size == null;
    _size = size;
    _proj = TiltProjection(size, widget.tiltDeg);
    final proj = _proj!;
    final vw = size.width;
    final top = proj.toPlane(Offset(vw / 2, widget.topInset)).dy;
    final bottom = proj.toPlane(Offset(vw / 2, size.height - widget.bottomInset)).dy;
    final vhp = bottom - top;
    final contain = math.min(vw / _w, vhp / _h);
    // Plein écran : tout l'écran couvert, y compris le haut du plateau penché,
    // plus large que l'écran (voir _xBounds).
    final full = _xBounds(), fullTop = proj.toPlane(Offset(vw / 2, 0)).dy;
    final fullBottom = proj.toPlane(Offset(vw / 2, size.height)).dy;
    final cover = widget.coverRect;
    final coverS =
        cover == null ? 0.0 : math.max((full.$2 - full.$1) / cover.width, (fullBottom - fullTop) / cover.height) * 1.01;
    final home = cover != null
        ? coverS
        : widget.fitHeight
            ? vhp / _h * widget.containFactor
            : contain * widget.containFactor;
    // Dézoom jusqu'à voir toute la carte, zoom jusqu'à 3 fois l'arrivée.
    _minS = math.min(home, contain * 0.78);
    _maxS = math.max(home * 3, contain * 3);
    if (first) {
      _s = home;
      final focus = widget.initialFocus ?? cover?.center ?? Offset(_w / 2, _h / 2);
      final center = Offset(vw / 2, (top + bottom) / 2);
      _tx = center.dx - focus.dx * _s;
      _ty = center.dy - focus.dy * _s;
      _clamp();
      _homeS = _s;
      _homeTx = _tx;
      _homeTy = _ty;
    } else {
      _clamp();
    }
  }

  /// (tx, ty, s) ramenés dans les bornes : la carte couvre l'écran autant
  /// qu'elle le peut, et sinon reste centrée.
  ({double tx, double ty, double s}) _clamped(double tx, double ty, double s) {
    final size = _size!, proj = _proj!;
    final vw = size.width;
    final h0 = proj.toPlane(Offset(vw / 2, 0)).dy;
    final h1 = proj.toPlane(Offset(vw / 2, size.height)).dy;
    final vhp = h1 - h0;
    s = s.clamp(_minS, math.max(_minS, _maxS));
    final lw = _w * s, lh = _h * s;
    // En haut de l'écran, le plateau penché montre une bande plus large que
    // l'écran : les bornes horizontales sont celles du bord du haut.
    final (xl, xr) = _xBounds();
    tx = lw < xr - xl ? (vw - lw) / 2 : tx.clamp(xr - lw, xl);
    ty = lh < vhp ? h0 + (vhp - lh) / 2 : ty.clamp(h1 - lh, h0);
    return (tx: tx, ty: ty, s: s);
  }

  void _clamp() {
    if (_size == null || _proj == null) return;
    final c = _clamped(_tx, _ty, _s);
    _tx = c.tx;
    _ty = c.ty;
    _s = c.s;
  }

  /// Abscisses (dans le plan) des coins du haut de l'écran.
  (double, double) _xBounds() {
    final size = _size!, proj = _proj!;
    return (proj.toPlane(Offset.zero).dx, proj.toPlane(Offset(size.width, 0)).dx);
  }

  Offset _imageOf(Offset screen) {
    final p = _proj!.toPlane(screen);
    return Offset((p.dx - _tx) / _s, (p.dy - _ty) / _s);
  }

  Offset? _screenOf(Offset image) {
    final proj = _proj;
    if (proj == null) return null;
    return proj.toScreen(Offset(_tx + image.dx * _s, _ty + image.dy * _s));
  }

  /// Cadre (écran) englobant le rectangle [image] de l'image, inclinaison comprise.
  Rect _screenRectOf(TiltProjection proj, Rect image) {
    final pts = [
      for (final c in [image.topLeft, image.topRight, image.bottomLeft, image.bottomRight])
        proj.toScreen(Offset(_tx + c.dx * _s, _ty + c.dy * _s))
    ];
    return Rect.fromLTRB(pts.map((p) => p.dx).reduce(math.min), pts.map((p) => p.dy).reduce(math.min),
        pts.map((p) => p.dx).reduce(math.max), pts.map((p) => p.dy).reduce(math.max));
  }

  Future<void> _animateTo(double tx, double ty, double s, Duration duration, {bool clamp = true}) async {
    if (_size == null) return;
    final target = clamp ? _clamped(tx, ty, s) : (tx: tx, ty: ty, s: s);
    _from = (tx: _tx, ty: _ty, s: _s);
    _to = target;
    _anim.duration = duration;
    _curve = CurvedAnimation(parent: _anim, curve: Curves.easeInOutCubic);
    try {
      await _anim.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Animation interrompue (doigt posé sur la carte, autre animation, carte
      // fermée) : on rend quand même la main. Sans cela, l'appelant attendait
      // pour toujours : plus aucune région ne s'ouvrait après un « Continuer »
      // touché pendant que la carte bougeait, jusqu'au redémarrage du jeu.
      return;
    }
    _settled();
  }

  Future<void> _zoomTo(Rect rect, Duration duration) {
    final size = _size;
    if (size == null) return Future.value();
    final s = math.min(_maxS * 1.6, size.width / rect.width * 0.95);
    final c = _proj!.toPlane(Offset(size.width / 2, size.height / 2));
    return _animateTo(c.dx - rect.center.dx * s, c.dy - rect.center.dy * s, s, duration, clamp: false);
  }

  Future<void> _zoomBy(double factor) {
    final size = _size;
    if (size == null) return Future.value();
    final center = Offset(size.width / 2, (widget.topInset + size.height - widget.bottomInset) / 2);
    final focus = _imageOf(center);
    final s = (_s * factor).clamp(_minS, _maxS);
    final p = _proj!.toPlane(center);
    return _animateTo(p.dx - focus.dx * s, p.dy - focus.dy * s, s, const Duration(milliseconds: 260));
  }

  Future<void> _panTo(Offset image) {
    final size = _size;
    if (size == null) return Future.value();
    final center = Offset(size.width / 2, (widget.topInset + size.height - widget.bottomInset) / 2);
    final p = _proj!.toPlane(center);
    return _animateTo(p.dx - image.dx * _s, p.dy - image.dy * _s, _s, const Duration(milliseconds: 480));
  }

  /// Zone de l'écran où un repère compte comme visible (sinon : flèche de
  /// bord), comme dans [build].
  Rect _visibleArea() {
    final size = _size!;
    return Rect.fromLTRB(0, widget.topInset, size.width, size.height - widget.bottomInset).deflate(14);
  }

  /// Toucher d'une flèche de bord : la carte glisse jusqu'au repère. Si elle
  /// ne peut pas l'amener dans le champ (butée : sur PC, le continent tient
  /// entier en hauteur et ne glisse plus), l'action du repère est faite
  /// directement ([MapMarker.onEdgeTap]) ; sinon le toucher ne faisait rien
  /// (île de l'Énigme, retour de Damien du 02/12).
  void _onEdgeArrowTap(MapMarker m) {
    final size = _size, proj = _proj, action = m.onEdgeTap;
    if (size == null || proj == null) return;
    if (action != null) {
      final center = Offset(size.width / 2, (widget.topInset + size.height - widget.bottomInset) / 2);
      final p = proj.toPlane(center);
      final t = _clamped(p.dx - m.at.dx * _s, p.dy - m.at.dy * _s, _s);
      final after = proj.toScreen(Offset(t.tx + m.at.dx * t.s, t.ty + m.at.dy * t.s));
      if (!_visibleArea().contains(after)) {
        action();
        return;
      }
    }
    _panTo(m.at);
  }

  void _onScaleStart(ScaleStartDetails d) {
    _anim.stop();
    _s0 = _s;
    _focusImage = _imageOf(d.localFocalPoint);
  }

  void _settled() {
    final cb = widget.onViewSettled, size = _size;
    if (cb == null || size == null) return;
    cb(_imageOf(Offset(size.width / 2, (widget.topInset + size.height - widget.bottomInset) / 2)));
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    setState(() {
      _s = (_s0 * d.scale).clamp(_minS, _maxS);
      final p = _proj!.toPlane(d.localFocalPoint);
      _tx = p.dx - _focusImage.dx * _s;
      _ty = p.dy - _focusImage.dy * _s;
      _clamp();
    });
  }

  Timer? _settleTimer;

  /// Fin d'une suite de crans de molette : signalée une fois, à l'arrêt.
  void _settleSoon() {
    _settleTimer?.cancel();
    _settleTimer = Timer(const Duration(milliseconds: 250), _settled);
  }

  /// Zoom d'un facteur autour du point [local] de l'écran (il reste sous le
  /// curseur).
  void _zoomAt(Offset local, double factor) {
    if (_size == null || _proj == null || factor <= 0) return;
    _anim.stop();
    final focus = _imageOf(local);
    final s = (_s * factor).clamp(_minS, _maxS);
    final p = _proj!.toPlane(local);
    setState(() {
      _s = s;
      _tx = p.dx - focus.dx * s;
      _ty = p.dy - focus.dy * s;
      _clamp();
    });
    _settleSoon();
  }

  /// Glissement de [delta] (écran) depuis le point [local].
  void _panBy(Offset local, Offset delta) {
    if (_size == null || _proj == null) return;
    _anim.stop();
    final a = _proj!.toPlane(local), b = _proj!.toPlane(local + delta);
    setState(() {
      _tx += b.dx - a.dx;
      _ty += b.dy - a.dy;
      _clamp();
    });
    _settleSoon();
  }

  /// Sur ordinateur (version web) : molette = zoom centré sur le curseur ;
  /// pincement du pavé tactile (Ctrl + molette pour le navigateur) = zoom ;
  /// glissement à deux doigts sur le pavé tactile = déplacement. Le pincement
  /// au doigt sur téléphone passe par le geste d'échelle, inchangé.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(event, (e) {
        final ev = e as PointerScrollEvent;
        if (ev.kind == PointerDeviceKind.trackpad) {
          _panBy(ev.localPosition, -ev.scrollDelta);
        } else if (ev.scrollDelta.dy != 0) {
          _zoomAt(ev.localPosition, math.exp(-ev.scrollDelta.dy.clamp(-300.0, 300.0) / 400));
        }
      });
    } else if (event is PointerScaleEvent) {
      GestureBinding.instance.pointerSignalResolver
          .register(event, (e) => _zoomAt(e.localPosition, (e as PointerScaleEvent).scale));
    }
  }

  /// Rectangle occupé par une flèche de bord centrée en [at] (pastille, pointe
  /// et pastille « ! » comprises).
  static Rect _edgeArrowRect(Offset at) => Rect.fromCenter(center: at, width: 50, height: 50);

  /// Position libre la plus proche de [at] le long du bord de [inner]
  /// (verticalement sur les bords gauche et droit, sinon horizontalement).
  static Offset _slideAlongEdge(Offset at, {required bool vertical, required Rect inner, required List<Rect> taken}) {
    bool free(Offset c) => !taken.any((t) => t.overlaps(_edgeArrowRect(c).deflate(1)));
    if (free(at)) return at;
    const step = 26.0;
    for (var k = 1; k <= 12; k++) {
      for (final sign in const [1, -1]) {
        final c = vertical
            ? Offset(at.dx, (at.dy + sign * k * step).clamp(inner.top, inner.bottom))
            : Offset((at.dx + sign * k * step).clamp(inner.left, inner.right), at.dy);
        if (free(c)) return c;
      }
    }
    return at;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      _layout(size);
      final proj = _proj!;
      final placed = <_Placed>[];
      final edges = <Widget>[];
      // Partie utile de l'écran (sous la barre du haut, au-dessus du bas) ;
      // les repères « keepOnScreen » y restent entiers.
      final area = Rect.fromLTRB(0, widget.topInset, size.width, size.height - widget.bottomInset);
      final bounds = area.deflate(4);
      // Zone où un repère est considéré visible.
      final visible = area.deflate(14);
      final center = visible.center;
      final inner = visible.deflate(16);
      // Boutons + et − : aucun repère ne passe dessous.
      final obstacles = <Rect>[
        if (widget.zoomButtons)
          Rect.fromLTWH(size.width - 10 - 38, size.height - widget.bottomInset - 8 - 82, 38, 82).inflate(4),
      ];
      _edgeRects.clear();
      // Les repères attachés en dernier : peints par-dessus les autres.
      final ordered = [
        ...widget.markers.where((m) => m.attachTo == null),
        ...widget.markers.where((m) => m.attachTo != null),
      ];
      final edgeTaken = <Rect>[];
      final level = MapZoom.levelFor(_s / _homeS, widget.zoomSteps);
      for (final m in ordered) {
        // Repère d'un autre niveau de zoom (nom de région de loin...) : absent,
        // flèche de bord comprise.
        if (level < m.minLevel || level > m.maxLevel) continue;
        final p = proj.toScreen(Offset(_tx + m.at.dx * _s, _ty + m.at.dy * _s));
        final hint = m.edgeHint;
        if (hint != null && !visible.contains(p)) {
          // Point du bord de [inner] sur la droite centre → repère ; s'il
          // chevauche une autre flèche ou les boutons, il glisse le long du bord.
          final d = p - center;
          final kx = d.dx == 0 ? double.infinity : (inner.width / 2) / d.dx.abs();
          final ky = d.dy == 0 ? double.infinity : (inner.height / 2) / d.dy.abs();
          final k = math.min(kx, ky);
          final at =
              _slideAlongEdge(center + d * k, vertical: kx <= ky, inner: inner, taken: [...edgeTaken, ...obstacles]);
          final r = _edgeArrowRect(at);
          edgeTaken.add(r);
          if (m.key != null) _edgeRects[m.key!] = r;
          final dd = p - at;
          edges.add(Positioned(
            key: m.key is ValueKey ? ValueKey('edge:${(m.key as ValueKey).value}') : null,
            left: at.dx - 21,
            top: at.dy - 21,
            child: _EdgeArrow(hint: hint, angle: math.atan2(dd.dy, dd.dx), onTap: () => _onEdgeArrowTap(m)),
          ));
          // La flèche remplace le repère : jamais un repère à moitié coupé
          // au bord, à côté de sa propre flèche.
          if (m.keepOnScreen) continue;
        }
        var opacity = 1.0;
        if (m.keepOnScreen) {
          // Point sorti du champ : le repère reste entier au bord et s'efface.
          final out =
              [bounds.left - p.dx, p.dx - bounds.right, bounds.top - p.dy, p.dy - bounds.bottom, 0.0].reduce(math.max);
          if (out >= kMarkerFadeDistance) continue;
          opacity = 1 - out / kMarkerFadeDistance;
        } else if (p.dx < -200 || p.dy < -200 || p.dx > size.width + 200 || p.dy > size.height + 200) {
          continue;
        }
        placed.add(_Placed(m, p, opacity));
      }
      // Les flèches de bord comptent comme des repères posés : les étiquettes
      // et la flèche « ICI » s'en écartent.
      obstacles.addAll(edgeTaken);
      // Grands décors peints : à l'écran (cadre englobant de leurs coins,
      // inclinaison comprise), ils comptent aussi comme déjà occupés, avec un
      // liseré de [kKeepClearMargin] pour qu'aucune étiquette ne les frôle.
      _keepClearRects
        ..clear()
        ..addAll(widget.keepClear.map((r) => _screenRectOf(proj, r)));
      final screen = Offset.zero & size;
      obstacles.addAll(_keepClearRects.where((r) => r.overlaps(screen)).map((r) => r.inflate(kKeepClearMargin)));
      // Toucher de la carte : tolérant (voir MapTap), compté seulement si aucun
      // repère ne l'a pris.
      return Listener(
        onPointerSignal: _onPointerSignal,
        child: MapTap(
          onTapAt: (global) {
            final box = context.findRenderObject();
            if (box is RenderBox && box.attached) widget.onTap(_imageOf(box.globalToLocal(global)));
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: (_) => _settled(),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _MapPainter(
                        layers: widget.layers,
                        matrix: proj.matrix,
                        tx: _tx,
                        ty: _ty,
                        s: _s,
                        sea: widget.seaColor,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: MapZoom(
                    level: level,
                    child: CustomMultiChildLayout(
                      delegate: _MarkerLayout(
                        placed: placed,
                        topInset: widget.topInset,
                        bottomInset: widget.bottomInset,
                        bounds: bounds,
                        obstacles: obstacles,
                        rects: _markerRects,
                      ),
                      children: [
                        for (var i = 0; i < placed.length; i++)
                          LayoutId(
                            key: placed[i].marker.key,
                            id: i,
                            // Toujours enveloppé (même à 1) : l'arbre ne change pas
                            // quand le repère s'efface, ses animations continuent.
                            child: placed[i].marker.keepOnScreen
                                ? Opacity(opacity: placed[i].opacity, child: placed[i].marker.child)
                                : placed[i].marker.child,
                          ),
                        // Variantes « dessous » des repères attachés (une seule des
                        // deux est posée à l'écran, l'autre est mise de côté).
                        for (var i = 0; i < placed.length; i++)
                          if (placed[i].marker.childBelow case final below?)
                            LayoutId(
                              key: placed[i].marker.key is ValueKey
                                  ? ValueKey('${(placed[i].marker.key as ValueKey).value}:below')
                                  : null,
                              id: _BelowId(i),
                              child: below,
                            ),
                      ],
                    ),
                  ),
                ),
                ...edges,
                if (widget.zoomButtons)
                  Positioned(
                    right: 10,
                    bottom: widget.bottomInset + 8,
                    child: Column(
                      children: [
                        _ZoomButton(key: const ValueKey('zoomIn'), icon: Icons.add, onTap: () => _zoomBy(1.4)),
                        const SizedBox(height: 6),
                        _ZoomButton(key: const ValueKey('zoomOut'), icon: Icons.remove, onTap: () => _zoomBy(1 / 1.4)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _ZoomButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ZoomButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Toucher tolérant (voir MapTap) : un clic un peu tremblé n'est pas pris
    // pour un glissement de la carte.
    return MapTap(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xCC120D09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
        ),
        child: Icon(icon, color: AppColors.goldBright, size: 20),
      ),
    );
  }
}

/// Flèche au bord de l'écran vers un lieu hors champ.
class _EdgeArrow extends StatelessWidget {
  final EdgeHint hint;
  final double angle;
  final VoidCallback onTap;
  const _EdgeArrow({required this.hint, required this.angle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final symbolIsText = hint.symbol.runes.every((r) => r < 0x2000);
    return MapTap(
      onTap: onTap,
      child: SizedBox(
        width: 42,
        height: 42,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: angle,
              child: CustomPaint(size: const Size(42, 42), painter: _ArrowBubblePainter()),
            ),
            symbolIsText
                ? Text(hint.symbol, style: AppTextStyles.display(size: hint.symbol.length > 2 ? 10 : 14))
                : Text(hint.symbol, style: const TextStyle(fontSize: 15)),
            if (hint.alert)
              const Positioned(
                top: -4,
                right: -4,
                child: Pulse(child: RedBadge(text: '!', size: 16)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pastille ronde avec une pointe du côté du lieu (vers la droite avant rotation).
class _ArrowBubblePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 15.0;
    final path = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..moveTo(c.dx + r - 2, c.dy - 7)
      ..lineTo(c.dx + r + 7, c.dy)
      ..lineTo(c.dx + r - 2, c.dy + 7)
      ..close();
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(path, Paint()..color = const Color(0xE6120D09));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = AppColors.goldBright);
  }

  @override
  bool shouldRepaint(_ArrowBubblePainter old) => false;
}

class _Placed {
  final MapMarker marker;
  final Offset screen;

  /// < 1 : repère « keepOnScreen » dont le point est sorti du champ.
  final double opacity;
  const _Placed(this.marker, this.screen, [this.opacity = 1]);
}

/// Identifiant de la variante « dessous » du repère attaché n° [index].
class _BelowId {
  final int index;
  const _BelowId(this.index);

  @override
  bool operator ==(Object other) => other is _BelowId && other.index == index;

  @override
  int get hashCode => Object.hash(_BelowId, index);
}

const Offset _offscreen = Offset(-10000, -10000);

/// Décalages essayés en dernier recours, du plus proche au plus lointain
/// (grille de 8 dp jusqu'à 200 dp).
final List<Offset> _spiral = () {
  const step = 8.0, n = 25;
  final out = [
    for (var i = -n; i <= n; i++)
      for (var j = -n; j <= n; j++)
        if (i != 0 || j != 0) Offset(i * step, j * step),
  ]..sort((a, b) => a.distance.compareTo(b.distance));
  return out;
}();

/// Pose chaque repère à son point de l'écran ; ceux qui le demandent restent
/// entiers à l'écran, évitent de chevaucher les précédents (et les flèches de
/// bord, les barres, les boutons), ou suivent un autre repère (flèche).
class _MarkerLayout extends MultiChildLayoutDelegate {
  final List<_Placed> placed;
  final double topInset, bottomInset;

  /// Partie de l'écran où les repères « keepOnScreen » restent entiers.
  final Rect bounds;

  /// Déjà occupé avant les repères : flèches de bord, boutons de zoom.
  final List<Rect> obstacles;

  /// Rectangles posés, par clé (rempli à chaque mise en page, lu par
  /// MapViewController.markerRect).
  final Map<Key, Rect> rects;
  _MarkerLayout({
    required this.placed,
    required this.topInset,
    required this.bottomInset,
    required this.bounds,
    required this.obstacles,
    required this.rects,
  });

  /// [r] ramené dans [bounds] (s'il y tient).
  Rect _inside(Rect r) {
    var dx = 0.0, dy = 0.0;
    if (r.width <= bounds.width) {
      if (r.left < bounds.left) {
        dx = bounds.left - r.left;
      } else if (r.right > bounds.right) {
        dx = bounds.right - r.right;
      }
    }
    if (r.height <= bounds.height) {
      if (r.top < bounds.top) {
        dy = bounds.top - r.top;
      } else if (r.bottom > bounds.bottom) {
        dy = bounds.bottom - r.bottom;
      }
    }
    return r.translate(dx, dy);
  }

  @override
  void performLayout(Size size) {
    // Étiquettes déjà posées : une nouvelle étiquette qui en chevaucherait une
    // est décalée au plus près (dessus, dessous, à gauche, à droite, puis un
    // second pas depuis ces positions). Les barres posées sur la carte (titre
    // en haut, aide en bas), les boutons de zoom et les flèches de bord
    // comptent comme des étiquettes : on s'en écarte aussi.
    final taken = <Rect>[
      if (topInset > 0) Rect.fromLTWH(-1000, -1000, size.width + 2000, topInset + 1000),
      if (bottomInset > 0) Rect.fromLTWH(-1000, size.height - bottomInset, size.width + 2000, bottomInset + 1000),
      ...obstacles,
    ];
    final byKey = <Key, Rect>{};
    rects.clear();
    bool free(Rect c) => !taken.any((t) => t.overlaps(c.deflate(2)));
    // Surface recouverte (repli quand aucune place n'est libre).
    double overlap(Rect c) {
      var a = 0.0;
      for (final t in taken) {
        if (t.overlaps(c)) {
          final i = t.intersect(c);
          a += i.width * i.height;
        }
      }
      return a;
    }

    void placeMarker(int i) {
      final m = placed[i].marker;
      final s = layoutChild(i, BoxConstraints.loose(size));
      Rect fit(Rect c) => m.keepOnScreen ? _inside(c) : c;
      var r = fit(Rect.fromLTWH(placed[i].screen.dx + m.anchor.dx * s.width,
          placed[i].screen.dy + m.anchor.dy * s.height, s.width, s.height));
      if (m.avoidOverlap) {
        // Point hors champ (repère qui s'efface au bord) : montré seulement
        // s'il tient à sa place au bord, jamais repoussé loin vers le milieu
        // de l'écran, où il ne montrerait plus rien.
        if (placed[i].opacity < 1 && !free(r)) {
          positionChild(i, _offscreen);
          return;
        }
        if (!free(r)) {
          final r0 = r;
          double cost(Rect c) => (c.center - r0.center).distance;
          final limit = s.height * 2.5 + s.width * 0.6;
          final seen = <Rect>{r0};
          final candidates = <Rect>[];
          void expand(Rect from) {
            for (final t in taken.where((t) => t.overlaps(from.deflate(2))).toList()) {
              for (final c in [
                from.translate(0, t.bottom - from.top),
                from.translate(0, t.top - from.bottom),
                from.translate(t.right - from.left, 0),
                from.translate(t.left - from.right, 0),
              ]) {
                final f = fit(c);
                if (cost(f) <= limit && seen.add(f)) candidates.add(f);
              }
            }
          }

          expand(r0);
          for (final c in [...candidates]) {
            if (!free(c)) expand(c);
          }
          candidates.sort((a, b) => cost(a).compareTo(cost(b)));
          var found = candidates.where(free).firstOrNull;
          // Carte chargée (dézoom) : on cherche plus largement autour du
          // point, au plus près.
          if (found == null) {
            for (final o in _spiral) {
              if (o.distance > limit) break;
              final f = fit(r0.shift(o));
              if (cost(f) <= limit && free(f)) {
                found = f;
                break;
              }
            }
          }
          if (found != null) {
            r = found;
          } else if (m.optional) {
            positionChild(i, _offscreen); // pas de place : masqué
            return;
          } else {
            // Repère obligatoire sans place libre : le moins recouvert.
            for (final c in candidates) {
              if (overlap(c) < overlap(r) - 0.5) r = c;
            }
          }
        }
        taken.add(r);
      }
      if (m.key != null) {
        byKey[m.key!] = r;
        rects[m.key!] = r;
      }
      positionChild(i, r.topLeft);
    }

    // Repères attachés (flèche vers l'étiquette conseillée) : au-dessus de la
    // position finale de leur cible, peints par-dessus tout le reste. S'ils
    // chevaucheraient un autre repère (île, flèche de bord, barre...) ou
    // sortiraient de l'écran : glissés le long de la cible, ou passés dessous.
    void placeAttached(int i) {
      final m = placed[i].marker;
      final s = layoutChild(i, BoxConstraints.loose(size));
      final bid = _BelowId(i);
      final sb = hasChild(bid) ? layoutChild(bid, BoxConstraints.loose(size)) : null;
      final target = byKey[m.attachTo];
      if (target == null) {
        positionChild(i, _offscreen);
        if (sb != null) positionChild(bid, _offscreen);
        return;
      }
      // Le rebond (10 dp, en s'éloignant de la cible) compte dans la place prise.
      const lift = 10.0;
      final options = <({Rect rect, Rect zone, bool below})>[];
      final xs = <double>[target.center.dx];
      for (var k = 1; k <= 10; k++) {
        for (final sign in const [-1, 1]) {
          final x = target.center.dx + sign * k * 12;
          if (x >= target.left + 18 && x <= target.right - 18) xs.add(x);
        }
      }
      for (final x in xs) {
        final above = Rect.fromLTWH(x - s.width / 2, target.top + 2 - s.height, s.width, s.height);
        options.add(
            (rect: above, zone: Rect.fromLTRB(above.left, above.top - lift, above.right, above.bottom), below: false));
        if (sb != null) {
          final below = Rect.fromLTWH(x - sb.width / 2, target.bottom - 2, sb.width, sb.height);
          options.add(
              (rect: below, zone: Rect.fromLTRB(below.left, below.top, below.right, below.bottom + lift), below: true));
        }
      }
      bool inBounds(Rect z) => bounds.inflate(0.5).contains(z.topLeft) && bounds.inflate(0.5).contains(z.bottomRight);
      double outside(Rect z) {
        final i = z.intersect(bounds);
        final inArea = i.width > 0 && i.height > 0 ? i.width * i.height : 0.0;
        return z.width * z.height - inArea;
      }

      // La première place libre ; sinon, la moins gênante.
      var c = options.first;
      final free0 = options.where((o) => inBounds(o.zone) && free(o.zone)).firstOrNull;
      if (free0 != null) {
        c = free0;
      } else {
        var best = overlap(c.zone) + outside(c.zone);
        for (final o in options.skip(1)) {
          final cost = overlap(o.zone) + outside(o.zone);
          if (cost < best - 0.5) {
            best = cost;
            c = o;
          }
        }
      }
      taken.add(c.zone);
      if (m.key != null) rects[m.key!] = c.rect;
      if (c.below) {
        positionChild(bid, c.rect.topLeft);
        positionChild(i, _offscreen);
      } else {
        positionChild(i, c.rect.topLeft);
        if (sb != null) positionChild(bid, _offscreen);
      }
    }

    // Ordre de pose : d'abord les cibles des repères attachés, chacune suivie
    // de sa flèche (l'indicateur principal a toujours sa place : les autres
    // repères s'en écartent), puis les autres dans l'ordre donné.
    final targets = <Key>{
      for (final p in placed)
        if (p.marker.attachTo != null) p.marker.attachTo!,
    };
    bool isTarget(int i) => placed[i].marker.key != null && targets.contains(placed[i].marker.key);
    final attached = [
      for (var i = 0; i < placed.length; i++)
        if (placed[i].marker.attachTo != null && hasChild(i)) i,
    ];
    final order = [
      for (var i = 0; i < placed.length; i++)
        if (placed[i].marker.attachTo == null && hasChild(i) && isTarget(i)) i,
      for (var i = 0; i < placed.length; i++)
        if (placed[i].marker.attachTo == null && hasChild(i) && !isTarget(i)) i,
    ];
    final done = <int>{};
    for (final i in order) {
      placeMarker(i);
      if (!isTarget(i)) continue;
      for (final j in attached) {
        if (placed[j].marker.attachTo == placed[i].marker.key && done.add(j)) placeAttached(j);
      }
    }
    for (final j in attached) {
      if (done.add(j)) placeAttached(j); // cible absente : mis de côté
    }
  }

  @override
  bool shouldRelayout(_MarkerLayout old) => true;
}

class _MapPainter extends CustomPainter {
  final List<MapLayer> layers;
  final Matrix4 matrix;
  final double tx, ty, s;
  final Color sea;

  _MapPainter({
    required this.layers,
    required this.matrix,
    required this.tx,
    required this.ty,
    required this.s,
    required this.sea,
  });

  static final Paint _image = Paint()..filterQuality = FilterQuality.medium;

  void _drawLayer(Canvas canvas, MapLayer l) {
    final img = l.image;
    canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), l.rect, _image);
    final d = l.dusk;
    if (d != null && l.duskOpacity > 0) {
      // L'alpha de la couleur du pinceau règle l'opacité de l'image peinte.
      canvas.drawImageRect(
          d,
          Rect.fromLTWH(0, 0, d.width.toDouble(), d.height.toDouble()),
          l.rect,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..color = Color.fromRGBO(0, 0, 0, l.duskOpacity.clamp(0.0, 1.0)));
    }
    final o = l.overlay;
    if (o != null) {
      canvas.drawImageRect(o, Rect.fromLTWH(0, 0, o.width.toDouble(), o.height.toDouble()), l.rect, _image);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // La carte reste dans sa zone : sur un écran large (ordinateur), l'appli
    // est une colonne de 520 dp au plus, et la carte zoomée débordait de part
    // et d'autre, là où les îles ne sont plus que des flèches de bord.
    canvas.clipRect(Offset.zero & size);
    // La mer au-delà de la carte (le haut du plateau penché laisse voir le large).
    canvas.drawRect(Offset.zero & size, Paint()..color = sea);
    canvas.save();
    canvas.transform(matrix.storage);
    canvas.translate(tx, ty);
    canvas.scale(s);
    for (final l in layers) {
      if (!l.feather) {
        _drawLayer(canvas, l);
        continue;
      }
      // Gros plan posé sur le continent : ses bords s'effacent progressivement
      // dans le continent dessous, sans couture visible.
      final r = l.rect;
      canvas.saveLayer(r, Paint());
      _drawLayer(canvas, l);
      final f = r.shortestSide * 0.07;
      void fade(Rect strip, Alignment from, Alignment to) {
        canvas.drawRect(
          strip,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..shader = LinearGradient(begin: from, end: to, colors: const [Color(0xFF000000), Color(0x00000000)])
                .createShader(strip),
        );
      }

      fade(Rect.fromLTWH(r.left, r.top, f, r.height), Alignment.centerLeft, Alignment.centerRight);
      fade(Rect.fromLTWH(r.right - f, r.top, f, r.height), Alignment.centerRight, Alignment.centerLeft);
      fade(Rect.fromLTWH(r.left, r.top, r.width, f), Alignment.topCenter, Alignment.bottomCenter);
      fade(Rect.fromLTWH(r.left, r.bottom - f, r.width, f), Alignment.bottomCenter, Alignment.topCenter);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      !listEquals(old.layers, layers) ||
      old.sea != sea ||
      old.tx != tx ||
      old.ty != ty ||
      old.s != s ||
      old.matrix != matrix;
}

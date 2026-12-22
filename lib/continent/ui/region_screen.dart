import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';

import '../../services/app_settings.dart';
import '../../services/game_state.dart';
import '../../theme/app_theme.dart';
import '../data/continent_data.dart';
import '../data/continent_map.dart';
import '../logic/ad_policy.dart';
import '../logic/continent_rules.dart';
import '../logic/island_light.dart';
import '../logic/map_progress.dart';
import 'common.dart';
import 'indicators.dart';
import 'map_layers.dart';
import 'map_tap.dart';
import 'map_view.dart';
import 'riddle_runner.dart';
import 'daily_invite_ui.dart';
import 'welcome_offer_ui.dart';
import 'zone_sheet.dart';

/// Gros plan d'une région, avec navigation libre sur tout le continent : on
/// glisse au-delà du cadre vers les régions voisines (le continent est peint
/// dessous, le gros plan de la région au centre de l'écran par-dessus), on
/// touche une zone d'une autre région pour l'ouvrir directement (le gros plan
/// change de région sans repasser par le continent), et on revient sur la
/// zone précédente pour la finir.
class RegionScreen extends StatefulWidget {
  final int regionId;

  /// Bouton « Continuer » du continent : zone dont la prochaine énigme s'ouvre
  /// dès l'arrivée, sans passer par sa fiche (comme son bouton JOUER).
  final int? continueZone;
  const RegionScreen({super.key, required this.regionId, this.continueZone});

  /// Fond flouté des pages d'énigme de cette région (petite version du gros plan).
  static ImageProvider backgroundFor(int regionId) => regionBackdrop(regionId);

  @override
  State<RegionScreen> createState() => _RegionScreenState();
}

class _RegionScreenState extends State<RegionScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final MapProgress _progress = context.read<MapProgress>();
  late final MapLayers _continent = MapLayers.continentOf(_map);
  final MapViewController _controller = MapViewController();

  /// Région dont le gros plan est affiché (change pendant la navigation).
  late int _regionId = widget.regionId;
  MapLayers? _close; // gros plan affiché
  int _switchToken = 0;

  /// Zone touchée avant d'aller dans une autre région (« ↩ » pour y revenir).
  int? _previousZone;
  bool _busy = false;
  bool _continued = false;

  /// Zone qui joue son animation de conquête (une fois).
  int? _celebrate;

  /// Lumière du gros plan, pour une région qui a une toile du soir (l'Île
  /// Prime Time, voir IslandLight) : part du soir affichée, de 0 (jour) à 1
  /// (soir). Reste à 0, sans minuteur, pour toutes les autres régions.
  late final AnimationController _dusk;
  Timer? _lightTimer;

  ContinentGame get _game => context.read<ContinentGame>();
  ContinentMap get _map => _game.data.map;
  MapRegion get _region => _map.regionById[_regionId]!;

  @override
  void initState() {
    super.initState();
    _dusk = AnimationController(vsync: this)
      ..addListener(() {
        if (mounted) setState(() {});
      });
    WidgetsBinding.instance.addObserver(this);
    _progress.addListener(_onProgress);
    // Reprise au prochain lancement : on reviendra sur ce gros plan.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _progress.setLastRegion(_regionId);
      _logEnter(_regionId);
    });
    _load();
  }

  @override
  void dispose() {
    _lightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _dusk.dispose();
    _progress.removeListener(_onProgress);
    super.dispose();
  }

  /// Retour dans l'appli : l'heure a pu beaucoup changer.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncLight();
  }

  Future<void> _load() async {
    final close = MapLayers.regionOf(_region);
    await Future.wait([_continent.load(rootBundle), close.load(rootBundle)]);
    // S'il fait soir, la toile du soir est là dès le premier affichage (pas
    // d'éclair de jour à l'arrivée).
    final light = _duskTarget(close);
    if (light > 0) await close.loadDusk(rootBundle);
    if (!mounted) return;
    // Réglée avant que le gros plan soit affichable (l'écran montre encore
    // l'attente) : jamais une image de jour suivie d'un saut au soir.
    if (_dusk.value != light) _dusk.value = light;
    _close = close;
    await _refreshOverlays();
    if (!mounted) return;
    setState(() {});
    _watchLight();
    _continueIfAsked();
  }

  /// Part du soir voulue pour le gros plan [close], maintenant (0 pour une
  /// région sans toile du soir).
  double _duskTarget(MapLayers close) => close.duskAsset == null ? 0 : IslandLight.duskAt(IslandLight.now());

  /// Une région à deux lumières se remet à l'heure chaque minute (et son
  /// sous-titre « Les lumières s'allument dans… » avec) ; les autres n'ont
  /// aucun minuteur.
  void _watchLight() {
    _lightTimer?.cancel();
    _lightTimer = null;
    if (_close?.duskAsset == null) return;
    _lightTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {});
      _syncLight();
    });
  }

  /// Met la lumière du gros plan à l'heure : fondu de 2 s si elle a changé
  /// de façon visible (retour dans l'appli après des heures), sinon d'un coup
  /// (d'une minute à l'autre, le fondu d'une heure avance de 1/60).
  Future<void> _syncLight() async {
    final close = _close;
    if (close == null || close.duskAsset == null) return;
    final target = _duskTarget(close);
    if (target > 0) await close.loadDusk(rootBundle);
    if (!mounted || close != _close) return;
    if ((_dusk.value - target).abs() < 0.05) {
      if (_dusk.value != target) _dusk.value = target;
    } else {
      _dusk.animateTo(target, duration: const Duration(seconds: 2), curve: Curves.easeInOut);
    }
  }

  /// « Continuer » (continent) : la prochaine énigme de la zone demandée, une
  /// seule fois, si elle est toujours jouable.
  void _continueIfAsked() {
    final id = widget.continueZone;
    if (id == null || _continued) return;
    _continued = true;
    final z = _map.zoneById[id];
    if (z == null || _game.hidden(z) || !_game.rules.zoneAccessible(z.id)) return;
    final next = _game.nextUnsolved(z.id);
    if (next == null) return;
    _openZone(z, index: next.index);
  }

  void _onProgress() => _refreshOverlays();

  Future<void> _refreshOverlays() async {
    final rules = _game.rules, fresh = _progress.newZones;
    final a = _continent.ready && await _continent.refresh(_map, rules, fresh);
    final close = _close;
    final b = close != null && close.ready && await close.refresh(_map, rules, fresh);
    if ((a || b) && mounted) setState(() {});
  }

  /// Mesure (2.0.0) : entrée dans le gros plan d'une région.
  void _logEnter(int regionId) {
    if (!mounted) return;
    context.read<GameState>().analytics.logMapRegionEnter(region: regionId, stars: _game.rules.stars);
  }

  /// Passe au gros plan d'une autre région (sans bouger la vue). L'ancien
  /// gros plan reste affiché jusqu'à ce que le nouveau soit prêt.
  Future<void> _switchRegion(int regionId) async {
    if (regionId == _regionId) return;
    final r = _map.regionById[regionId];
    if (r == null || r.reserve || r.frame == null) return;
    final token = ++_switchToken;
    setState(() => _regionId = regionId); // titre et étoiles tout de suite
    _progress.setLastRegion(regionId);
    _logEnter(regionId);
    final close = MapLayers.regionOf(r);
    await close.load(rootBundle);
    await close.refresh(_map, _game.rules, _progress.newZones);
    final light = _duskTarget(close);
    if (light > 0) await close.loadDusk(rootBundle);
    if (!mounted || token != _switchToken) return;
    if (_dusk.value != light) _dusk.value = light;
    setState(() => _close = close);
    _watchLight();
  }

  /// Fin d'un glissement : le gros plan suit la région au centre de l'écran.
  void _onViewSettled(Offset center) {
    final z = _map.zoneById[_continent.zoneAt(center)];
    if (z == null || z.isReserve) return;
    _switchRegion(z.regionId);
  }

  /// Arrivée : la dernière zone jouée si elle est dans cette région (reprise),
  /// sinon les zones jouables de la région au centre de l'écran.
  Offset? _initialFocus() {
    final rules = _game.rules;
    final asked = _map.zoneById[widget.continueZone ?? -1];
    if (asked != null && asked.regionId == widget.regionId) return asked.label;
    final last = _map.zoneById[_progress.lastZoneId ?? -1];
    if (last != null && last.regionId == widget.regionId) return last.label;
    final open = _map.zonesOf(widget.regionId).where((z) => rules.openZones.contains(z.id)).toList();
    if (open.isEmpty) return null;
    return Offset(open.fold(0.0, (a, z) => a + z.label.dx) / open.length,
        open.fold(0.0, (a, z) => a + z.label.dy) / open.length);
  }

  void _onZoneTap(MapZone z) {
    final rules = _game.rules;
    final en = isEn(context);
    if (z.isReserve) {
      showMapToast(context, tr(context, 'Terres inconnues', 'Unknown lands'),
          tr(context, "Le continent s'agrandira ici plus tard.", 'The continent will grow here later.'));
      return;
    }
    final region = _map.regionById[z.regionId]!;
    if (!rules.regionOpen(z.regionId)) {
      final t = _map.thresholdFor(z.regionId);
      showMapToast(
          context,
          '🔒 ${region.nameFor(en ? 'en' : 'fr')}',
          tr(context, 'Région verrouillée : il te faut $t ★ au total, tu en as ${rules.stars}.',
              'Locked region: you need $t ★ in total, you have ${rules.stars}.'));
      return;
    }
    // Mini-zone fun masquée dans la langue du jeu (B4) : la terre peinte
    // seulement, sans zone à ouvrir.
    if (_game.hidden(z)) return;
    if (_game.data.isComingSoon(z)) {
      if (z.isFun) {
        showMapToast(context, tr(context, '🎭 Bientôt', '🎭 Coming soon'),
            tr(context, 'Une pause pour rire entre deux énigmes : son quiz arrive très vite.',
                'A fun break between riddles: its quiz is coming very soon.'));
        return;
      }
      showMapToast(context, tr(context, '🎞️ Bientôt', '🎞️ Coming soon'),
          tr(context, 'Les images de cette zone arrivent avec la prochaine série.',
              'The pictures for this zone are coming with the next batch.'));
      return;
    }
    if (!rules.zoneAccessible(z.id)) {
      showMapToast(context, tr(context, 'Terre dans la brume', 'Land in the mist'),
          tr(context, 'Conquiers une zone voisine pour la découvrir.', 'Conquer a neighboring zone to discover it.'));
      return;
    }
    if (z.regionId != _regionId) {
      // Zone d'une autre région : on y passe directement, en gardant de quoi
      // revenir sur la zone d'avant.
      _previousZone = _progress.lastZoneId;
      _switchRegion(z.regionId);
    }
    _openZone(z);
  }

  Future<void> _backToPrevious() async {
    final z = _map.zoneById[_previousZone ?? -1];
    if (z == null) return;
    setState(() => _previousZone = null);
    await _controller.panTo(z.label);
    if (!mounted) return;
    await _switchRegion(z.regionId);
  }

  /// Ouvre la fiche de la zone, puis l'énigme choisie. Avec [index]
  /// (bouton « Continuer »), cette énigme directement, sans la fiche.
  Future<void> _openZone(MapZone z, {int? index}) async {
    if (_busy) return;
    _busy = true;
    _progress.clearNewZone(z.id);
    index ??= await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ZoneSheet(zoneId: z.id),
    );
    if (!mounted) return;
    if (index != null) {
      _game.justConquered = null;
      await RiddleRunner.open(context, zone: z, index: index, background: RegionScreen.backgroundFor(z.regionId));
      if (!mounted) return;
      final conquered = _game.justConquered;
      if (conquered != null) {
        // Animation de conquête : la carte va jusqu'à la zone, qui se colore
        // de la teinte de la région et brille, puis le message de récompense.
        _game.justConquered = null;
        // Pub forcée au retour sur la carte après une zone conquise (seul
        // réglage : ContinentAdPolicy ; sans effet dans la version interne).
        // Jamais juste après une mini-zone fun, qui reste une pause (choix
        // par défaut D5 de la version de test).
        // Ni juste avant la fenêtre de l'offre de bienvenue (cette conquête-là
        // seulement : le compteur n'est pas touché), que la fête de la zone
        // ou celle d'une région terminée l'ouvre.
        if (!(_map.zoneById[conquered]?.isFun ?? false) &&
            ContinentAdPolicy.shouldShowAfterConquest(
          now: DateTime.now(),
          firstLaunchDay: context.read<AppSettings>().firstLaunchDay,
          riddlesFoundSinceLastAd: _progress.riddlesSinceAd,
          offerWindowNext:
              welcomeOfferAboutToOpen(context, regionCelebrated: _game.regionCelebrations.isNotEmpty),
        )) {
          await context.read<GameState>().adService.showForcedAd();
          _progress.markForcedAdShown();
          if (!mounted) return;
        }
        final zone = _map.zoneById[conquered];
        if (zone != null) {
          await _controller.panTo(zone.label);
          if (!mounted) return;
          setState(() => _celebrate = conquered);
          await Future<void>.delayed(const Duration(milliseconds: 1600));
          if (!mounted) return;
          setState(() => _celebrate = null); // animation jouée une fois
        }
      }
      await showPendingMapEvents(context, _game);
      if (!mounted) return;
      if (_game.regionCelebrations.isNotEmpty) {
        // Région terminée à 100 % : la fête a lieu sur le continent.
        _busy = false;
        Navigator.of(context).maybePop();
        return;
      }
      // Offre de bienvenue (2.2.0), quand son moment est réglé à distance sur
      // un nombre de zones : au retour d'une zone tout juste conquise, après
      // son message de récompense. Une seule fois.
      if (conquered != null) {
        // L'offre garde la priorité : si elle est au programme de ce retour (même reportée parce qu'une autre fenêtre
        // est ouverte), l'invitation à l'énigme du jour attend la conquête suivante.
        final offerNext = welcomeOfferAboutToOpen(context, regionCelebrated: false);
        await maybeShowWelcomeOffer(context, regionCelebrated: false);
        if (!mounted) return;
        // Invitation unique à l'énigme du jour, après la 2e zone conquise (voir daily_invite_ui.dart).
        if (!offerNext) {
          await maybeShowDailyInvite(context);
          if (!mounted) return;
        }
      }
    }
    _busy = false;
  }

  void _onMapTap(Offset point) {
    // Dans le cadre du gros plan, son masque (plus fin) ; ailleurs, celui du continent.
    var id = _close?.zoneAt(point) ?? 0;
    if (id == 0) id = _continent.zoneAt(point);
    final z = _map.zoneById[id];
    if (z != null) _onZoneTap(z);
  }

  List<MapMarker> _markers(ContinentRules rules, MapProgress progress) {
    final data = _game.data;
    final out = <MapMarker>[];
    final recommended = rules.recommendedZone(lastZoneId: progress.lastZoneId, inRegion: _regionId) ??
        rules.recommendedZone(lastZoneId: progress.lastZoneId);
    // Ordre de pose (les suivantes s'écartent des précédentes) : zones jouables
    // de la région affichée, ses autres zones, puis celles des autres régions.
    int rank(MapZone z) => (z.regionId == _regionId ? 0 : 2) + (rules.zoneAccessible(z.id) ? 0 : 1);
    // Mini-zones fun sans question dans la langue du jeu : masquées (B4).
    final zones = data.map.zones.where((z) => !z.isReserve && !_game.hidden(z)).toList()
      ..sort((a, b) => rank(a).compareTo(rank(b)));
    for (final z in zones) {
      final state = rules.stateOf(z.id, fresh: progress.newZones);
      if (state == ZoneState.reserve || state == ZoneState.regionLocked) continue;
      final label = _ZoneLabel(zone: z, state: state, onTap: () => _onZoneTap(z));
      out.add(MapMarker(
        key: ValueKey('zone-label-${z.id}'),
        at: z.label,
        avoidOverlap: true,
        // Près du bord : décalée vers l'intérieur, jamais coupée.
        keepOnScreen: true,
        // Hors de la région affichée, une étiquette sans place est masquée.
        optional: z.regionId != _regionId,
        edgeHint: z.id == recommended?.id ? const EdgeHint(symbol: '★', alert: true) : null,
        child: z.id == _celebrate
            ? ConquestBurst(
                key: ValueKey('conquest-${z.id}'),
                color: data.map.regionById[z.regionId]!.color,
                child: label,
              )
            : label,
      ));
    }
    // Régions fermées : leur nom et le seuil d'étoiles, à leur place.
    for (final r in data.map.regions) {
      if (r.reserve || rules.regionOpen(r.id)) continue;
      out.add(MapMarker(
        key: ValueKey('region-lock-${r.id}'),
        at: r.label,
        avoidOverlap: true,
        keepOnScreen: true,
        optional: true,
        child: _LockedRegionLabel(region: r, threshold: data.map.thresholdFor(r.id) ?? 0),
      ));
    }
    if (recommended != null) {
      // Flèche vers la zone conseillée : suit son étiquette, peinte par-dessus ;
      // passe sous l'étiquette si le dessus est occupé.
      out.add(MapMarker(
        key: const ValueKey('zone-arrow'),
        at: recommended.label,
        attachTo: ValueKey('zone-label-${recommended.id}'),
        child: BouncingArrow(label: tr(context, 'JOUE ICI', 'PLAY HERE')),
        childBelow: BouncingArrow(label: tr(context, 'JOUE ICI', 'PLAY HERE'), pointUp: true),
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<MapProgress>();
    final game = context.watch<GameState>();
    final rules = _game.rules;
    final region = _region;
    final en = isEn(context);
    final base = _continent.layer();
    final close = _close?.layer(feather: true, duskOpacity: _dusk.value);
    final previous = _map.zoneById[_previousZone ?? -1];

    return Scaffold(
      backgroundColor: const Color(0xFF11315D),
      body: Stack(
        children: [
          if (base == null || close == null)
            const Center(child: CircularProgressIndicator(color: AppColors.goldBright))
          else
            Positioned.fill(
              child: MapView(
                contentSize: Size(_map.repereW, _map.repereH),
                layers: [base, close],
                tiltDeg: _map.tilt,
                coverRect: _map.regionById[widget.regionId]!.frame,
                initialFocus: _initialFocus(),
                controller: _controller,
                zoomButtons: true,
                // Barre du haut (+ puce « ↩ zone précédente » quand elle est là).
                topInset: MediaQuery.paddingOf(context).top + (previous != null ? 80 : 56),
                bottomInset: 56,
                onTap: _onMapTap,
                onViewSettled: _onViewSettled,
                markers: _markers(rules, progress),
                // Grands décors (de cette région et des voisines visibles) : jamais sous une étiquette.
                keepClear: [for (final d in _game.data.decors) d.rect],
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: TopFade(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          HudIconButton(
                            buttonKey: const ValueKey('regionBack'),
                            icon: Icons.arrow_back,
                            tooltip: tr(context, 'Retour au continent', 'Back to the continent'),
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              child: Text(region.nameFor(en ? 'en' : 'fr').toUpperCase(),
                                  key: ValueKey('title-$_regionId'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.display(size: 22, color: AppColors.goldBright)
                                      .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 6)])),
                            ),
                          ),
                          HudChip(
                              leading: '★',
                              text: '${rules.regionStars(region.id)} / ${rules.regionTotalStars(region.id)}'),
                          const SizedBox(width: 5),
                          HudChip(
                            leading: '🃏',
                            text: '${totalJokers(game)}',
                            onTap: () => showDialog(context: context, builder: (_) => const JokersDialog()),
                          ),
                        ],
                      ),
                      if (region.dusk)
                        Padding(
                          padding: const EdgeInsets.only(left: 44),
                          child: Text(islandLightLine(context, IslandLight.now()),
                              key: const ValueKey('islandLightLine'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.body(size: 12, weight: FontWeight.w600, color: const Color(0xFFECE3D2))
                                  .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 6)])),
                        ),
                      if (previous != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 44),
                          child: HudChip(
                            chipKey: const ValueKey('previousZone'),
                            leading: '↩',
                            text: _game.data.zoneName(previous, en ? 'en' : 'fr'),
                            onTap: _backToPrevious,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xD9120D09),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                        tr(context, 'Touche une zone · glisse vers les régions voisines',
                            'Tap a zone · drag to the neighboring regions'),
                        style: AppTextStyles.body(size: 11.5, weight: FontWeight.w600, color: const Color(0xFFECE3D2))),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Région fermée vue depuis un gros plan voisin : son nom et le seuil.
class _LockedRegionLabel extends StatelessWidget {
  final MapRegion region;
  final int threshold;
  const _LockedRegionLabel({required this.region, required this.threshold});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
        decoration: BoxDecoration(
          color: const Color(0xB3120D09),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0x66C9A24B)),
        ),
        child: Text(
          '🔒 ${region.nameFor(isEn(context) ? 'en' : 'fr').toUpperCase()} · ${tr(context, 'à', 'at')} $threshold ★',
          style: AppTextStyles.display(size: 13, color: const Color(0xFFCFC3AE)),
        ),
      ),
    );
  }
}

/// Étiquette d'une zone dans le gros plan.
class _ZoneLabel extends StatelessWidget {
  final MapZone zone;
  final ZoneState state;
  final VoidCallback onTap;
  const _ZoneLabel({required this.zone, required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final game = context.read<ContinentGame>();
    final rules = game.rules;
    final progress = context.read<MapProgress>();
    if (state == ZoneState.locked || state == ZoneState.soon) {
      final soon = state == ZoneState.soon;
      return MapTap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          // Pas d'« alignment » ici : sous les contraintes lâches de la carte,
          // un Container aligné prend toute la largeur de l'écran.
          child: Container(
            padding: soon ? const EdgeInsets.symmetric(horizontal: 8, vertical: 5) : const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xB3120D09),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0x66C9A24B)),
            ),
            child: soon
                ? Text(zone.isFun ? tr(context, '🎭 Bientôt', '🎭 Soon') : tr(context, '🎞️ Bientôt', '🎞️ Soon'),
                    style: AppTextStyles.body(size: 10.5, weight: FontWeight.w700, color: const Color(0xFFCFC3AE)))
                : const Icon(Icons.lock, size: 14, color: Color(0xFFCFC3AE)),
          ),
        ),
      );
    }
    final conquered = state == ZoneState.conquered;
    final stars = rules.starsIn(zone.id), n = rules.riddleCount(zone.id);
    final bonus = game.data.riddlesOf(zone.id).where((r) => progress.bonusOf(r.key) == true).length;
    final regionColor = game.data.map.regionById[zone.regionId]!.color;
    final name = game.data.zoneName(zone, isEn(context) ? 'en' : 'fr');
    final label = Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
      constraints: const BoxConstraints(maxWidth: 150),
      decoration: BoxDecoration(
        color: conquered ? Color.lerp(regionColor, Colors.black, 0.35)!.withValues(alpha: 0.92) : const Color(0xE0120D09),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
            color: state == ZoneState.fresh ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.7),
            width: state == ZoneState.fresh ? 2 : 1),
        boxShadow: const [BoxShadow(color: Color(0x77000000), blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text((zone.isPictos ? '🎞️ ' : (zone.isFun ? '🎭 ' : '')) + name,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AppTextStyles.body(size: 11, weight: FontWeight.w800, color: AppColors.goldBright)
                  .copyWith(height: 1.1)),
          Text(conquered ? '👑 ★ $stars/$n' : '★ $stars/$n${bonus > 0 ? '  🎀$bonus' : ''}',
              style: AppTextStyles.body(size: 10, weight: FontWeight.w700, color: const Color(0xFFECE3D2))),
        ],
      ),
    );
    return MapTap(
      onTap: onTap,
      child: Padding(
        // Le ruban NOUVELLE déborde du cadre : la marge du haut le contient.
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            label,
            if (state == ZoneState.fresh)
              Positioned(top: -9, left: -4, child: Ribbon(text: tr(context, 'NOUVELLE', 'NEW'))),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../screens/home_screen.dart' show showProfileDialog;
import '../../screens/instructions_screen.dart';
import '../../screens/settings_screen.dart';
import '../../screens/shop_screen.dart';
import '../../services/app_settings.dart';
import '../../services/daily_riddle_state.dart';
import '../../services/game_state.dart';
import '../../services/internal_build.dart';
import '../../theme/app_theme.dart';
import '../../widgets/avatar_view.dart';
import '../data/continent_data.dart';
import '../data/continent_map.dart';
import '../logic/continent_rules.dart';
import '../logic/daily_config.dart';
import '../logic/map_progress.dart';
import '../v1_reprise.dart';
import 'carnet_screen.dart';
import 'coach_marks.dart';
import 'common.dart';
import 'daily_banner.dart';
import 'indicators.dart';
import 'islands.dart';
import 'map_layers.dart';
import 'map_tap.dart';
import 'map_view.dart';
import 'region_screen.dart';
import 'riddle_runner.dart';
import 'web_test_panel.dart';
import 'welcome_offer_ui.dart';

/// Paliers de zoom du continent (zoom relatif au cadrage d'arrivée) : jusqu'à
/// 1,2 la vue d'ensemble, sans noms de régions ; puis les noms ; au-delà de
/// 1,85 leurs étoiles. Un toucher de « + » zoome de 1,4 : le 1er palier.
const List<double> kContinentZoomSteps = [1.2, 1.85];

/// Bande du bas du continent (dp) quand le bouton « Continuer » est affiché
/// au-dessus de la ligne « Prochaine région » (64 dp sans lui) : la carte et
/// ses repères restent au-dessus.
const double kContinentBottomWithContinue = 122;

/// L'énigme du jour a son bandeau sous la barre du haut (2.2.0, voir daily_config.dart) : seulement si son état est
/// fourni et chargé (les tests qui montent la carte sans lui n'ont pas de bandeau).
bool _dailyBannerShown(BuildContext context) =>
    kDailyPlace == DailyPlace.banner && context.watch<DailyRiddleState?>()?.loaded == true;

/// Accueil de Plot Twisted 2 : charge les données du Continent si besoin,
/// puis montre la carte.
class ContinentHome extends StatefulWidget {
  const ContinentHome({super.key});

  @override
  State<ContinentHome> createState() => _ContinentHomeState();
}

class _ContinentHomeState extends State<ContinentHome> {
  late final Future<ContinentData> _future =
      context.read<ContinentGame>().ensureLoaded(rootBundle);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ContinentData>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData) return const ContinentScreen();
        return Scaffold(
          backgroundColor: const Color(0xFF11315D),
          body: Center(
            child: snap.hasError
                ? Text('${snap.error}', style: const TextStyle(color: Colors.white))
                : const CircularProgressIndicator(color: AppColors.goldBright),
          ),
        );
      },
    );
  }
}

/// La carte du Continent : régions, îles, indicateurs, barre du haut.
class ContinentScreen extends StatefulWidget {
  const ContinentScreen({super.key});

  @override
  State<ContinentScreen> createState() => _ContinentScreenState();
}

class _ContinentScreenState extends State<ContinentScreen> {
  late final MapLayers _layers = MapLayers.continentOf(_game.data.map);
  final MapViewController _controller = MapViewController();
  bool _entering = false;

  /// Bannière de fin de région en cours (voir _celebrateRegions).
  ({MapRegion region, String reward, Completer<void> done})? _banner;
  int? _coachIndex;
  Timer? _ticker;
  late final MapProgress _progress = context.read<MapProgress>();

  ContinentGame get _game => context.read<ContinentGame>();

  @override
  void initState() {
    super.initState();
    _progress.addListener(_onProgress);
    // Comptes à rebours des îles.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _progress.removeListener(_onProgress);
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    await _layers.load(rootBundle);
    await _refreshOverlay();
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // Ancien joueur de la v1 : d'abord le message de reprise, puis les bulles.
      if (_progress.v1WelcomePending) await _showV1Welcome();
      if (!mounted) return;
      // Les bulles sont pour le joueur qui n'a encore conquis aucune zone : la 3e présente « ta première zone ».
      // Un joueur de la v1 repris avec des zones conquises (ou un ancien joueur) ne les voit pas ; elles restent
      // à « Revoir les bulles d'aide » (relecture 23/12).
      if (!_progress.coachDone && _game.rules.conquered.isEmpty) {
        setState(() => _coachIndex = 0);
        return;
      }
      if (!_progress.coachDone) _progress.setCoachDone();
      // Reprise : l'appli revient sur le dernier gros plan ouvert (le continent
      // reste à un toucher, bouton retour).
      final last = _game.data.map.regionById[_progress.lastRegionId ?? -1];
      // Énigme du jour pas encore trouvée : l'appli reste sur le continent, où son bandeau se voit dès l'arrivée.
      final daily = context.read<DailyRiddleState?>();
      final holdForDaily = kDailyHoldsLaunchOnContinent && daily != null && daily.loaded && !daily.solvedToday;
      if (!holdForDaily && last != null && !last.reserve && last.frame != null && _game.rules.regionOpen(last.id)) {
        _enterRegion(last, animate: false);
      } else {
        showPendingMapEvents(context, _game);
      }
    });
  }

  /// Message d'accueil de la reprise v1 (une seule fois), avec le cadeau de
  /// bienvenue donné au lancement (choix par défaut D4).
  Future<void> _showV1Welcome() async {
    _progress.clearV1Welcome();
    final rules = _game.rules;
    final n = _progress.v1Solved;
    final zones = rules.conquered.length;
    _game.pendingEvents.insert(
      0,
      MapEventMessage(
        icon: '🎬',
        title: tr(context, 'TA PROGRESSION EST REPRISE', 'YOUR PROGRESS IS BACK'),
        body: tr(
            context,
            'Tes $n énigmes trouvées sont sur la carte : ${rules.stars} ★ et $zones zone${zones > 1 ? 's' : ''} '
                'conquise${zones > 1 ? 's' : ''}.\nCadeau de bienvenue : 3 jokers.',
            'Your $n solved riddles are on the map: ${rules.stars} ★ and $zones zone${zones == 1 ? '' : 's'} '
                'conquered.\nWelcome gift: 3 jokers.'),
      ),
    );
    await showPendingMapEvents(context, _game);
  }

  void _onProgress() => _refreshOverlay();

  Future<void> _refreshOverlay() async {
    if (!_layers.ready) return;
    final changed = await _layers.refresh(_game.data.map, _game.rules, _progress.newZones);
    if (changed && mounted) setState(() {});
  }

  /// Bouton « Continuer » : droit à la prochaine énigme de la zone conseillée
  /// (celle de la flèche « ICI »), comme le « Jouer » de l'accueil de la v1
  /// (retour de Thierry, 06/12 : « revenir quand on veut »).
  ///
  /// [measure] faux : on lance la zone sans compter un toucher du bouton (la dernière bulle d'aide fait la même
  /// chose, mais ce n'est pas un toucher de CONTINUER : relecture 23/12).
  void _continue({bool measure = true}) {
    final z = _game.rules.recommendedZone(lastZoneId: _progress.lastZoneId);
    final r = z == null ? null : _game.data.map.regionById[z.regionId];
    // Trace locale (logcat, tag flutter) : un toucher « sans effet » sur le
    // OnePlus le 06/12, non reproduit ; ce qui suit le dira s'il revient.
    debugPrint('[continuer] zone=${z?.id} région=${r?.id} cadre=${r?.frame != null} en_cours=$_entering');
    if (z == null || r == null || r.frame == null) return;
    if (measure) context.read<GameState>().analytics.logMapContinue(zone: z.id, region: r.id);
    _enterRegion(r, continueZone: z.id);
  }

  Future<void> _enterRegion(MapRegion r, {bool animate = true, int? continueZone}) async {
    if (_entering) return;
    _entering = true;
    _progress.clearNewRegion(r.id);
    if (animate) await _controller.zoomTo(r.frame!);
    if (!mounted) return;
    await Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: Duration(milliseconds: animate ? 380 : 0),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => RegionScreen(regionId: r.id, continueZone: continueZone),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    ));
    if (!mounted) return;
    _entering = false;
    _progress.setLastRegion(null); // de retour sur le continent
    // Retour au continent : dézoom animé jusqu'au cadrage d'ensemble.
    await _controller.zoomHome();
    if (!mounted) return;
    final celebrated = await _celebrateRegions();
    if (!mounted) return;
    await showPendingMapEvents(context, _game);
    if (!mounted || !celebrated) return;
    // Offre de bienvenue (2.2.0) : une seule fois, juste après la fête d'une
    // région terminée, et seulement si elle est allumée à distance.
    await maybeShowWelcomeOffer(context, regionCelebrated: true);
  }

  /// Régions terminées à 100 % : bannière et région en or sur le continent.
  /// Vrai si au moins une fête a été jouée.
  Future<bool> _celebrateRegions() async {
    var celebrated = false;
    while (_game.regionCelebrations.isNotEmpty && mounted) {
      final c = _game.regionCelebrations.removeAt(0);
      final r = _game.data.map.regionById[c.regionId];
      if (r == null) continue;
      await _controller.panTo(r.label);
      if (!mounted) return celebrated;
      final done = Completer<void>();
      setState(() => _banner = (region: r, reward: c.reward, done: done));
      await done.future;
      celebrated = true;
      if (mounted) setState(() => _banner = null);
    }
    return celebrated;
  }

  void _onRegionTap(MapRegion r) {
    final rules = _game.rules;
    final en = isEn(context);
    if (r.reserve) {
      showMapToast(context, tr(context, 'Terres inconnues', 'Unknown lands'),
          tr(context, "Le continent s'agrandira ici plus tard.", 'The continent will grow here later.'));
      return;
    }
    if (!rules.regionOpen(r.id)) {
      final t = _game.data.map.thresholdFor(r.id);
      showMapToast(
          context,
          '🔒 ${r.nameFor(en ? 'en' : 'fr')}',
          tr(context, 'Région verrouillée : il te faut $t ★ au total, tu en as ${rules.stars}.',
              'Locked region: you need $t ★ in total, you have ${rules.stars}.'));
      return;
    }
    _enterRegion(r);
  }

  void _onMapTap(Offset point) {
    final id = _layers.zoneAt(point);
    final z = _game.data.map.zoneById[id];
    if (z == null) return;
    final r = _game.data.map.regionById[z.regionId];
    if (r != null) _onRegionTap(r);
  }

  // ─── Bulles d'aide ───
  List<CoachStep> _coachSteps() {
    final size = MediaQuery.sizeOf(context);
    final map = _game.data.map;
    // On vise le repère là où il est vu (décalé s'il en chevauchait un autre,
    // flèche au bord s'il est hors champ ; s'il déborde de l'écran, sa partie
    // visible) ; à défaut, son point de la carte.
    final screen = Offset.zero & size;
    Offset? frac(String markerKey, Offset point) {
      final r = _controller.markerRect(ValueKey(markerKey));
      final p = r != null && r.overlaps(screen) ? r.intersect(screen).center : _controller.screenOf(point);
      if (p == null) return null;
      return Offset((p.dx / size.width).clamp(0.05, 0.95), (p.dy / size.height).clamp(0.05, 0.95));
    }

    final heart = map.regionById[map.order.first]!;
    // Bandeau de l'énigme du jour (sous la barre du haut), s'il est affiché : même condition que _dailyBannerShown,
    // sans s'abonner (cette méthode sert aussi hors de build).
    final dailyShown = kDailyPlace == DailyPlace.banner && context.read<DailyRiddleState?>()?.loaded == true;
    final bannerY = MediaQuery.paddingOf(context).top + (kInternalBuild ? 72 : 56) + 8 + kDailyBannerHeight / 2;
    final loc = isEn(context) ? 'en' : 'fr';
    return continentCoachSteps(
      context,
      // Régions à conquérir et étoiles à gagner : lues dans les règles, jamais en dur.
      regions: map.regions.where((r) => !r.reserve).length,
      stars: _game.rules.totalStars,
      startZoneName: _game.data.zoneName(map.startZone, loc),
      heart: frac('region-label-${heart.id}', heart.label),
      banner: dailyShown ? Offset(0.5, (bannerY / size.height).clamp(0.05, 0.95)) : null,
    );
  }

  void _nextCoach() {
    final n = _coachSteps().length;
    final i = (_coachIndex ?? 0) + 1;
    if (i < n) {
      setState(() => _coachIndex = i);
      return;
    }
    // Première arrivée : le toucher de la dernière bulle lance la première énigme, comme CONTINUER. « Revoir les
    // bulles » (aide, tutoriel déjà vu) se ferme sans rien lancer. « Comment jouer » reste derrière le « ? ».
    final firstTime = !_progress.coachDone;
    setState(() => _coachIndex = null);
    _progress.setCoachDone();
    if (firstTime) _continue(measure: false);
  }

  void _openHelp() {
    showDialog(
      context: context,
      builder: (dialogContext) => _MenuDialog(
        title: tr(context, 'AIDE', 'HELP'),
        items: [
          (
            tr(context, '📖 Comment jouer', '📖 How to play'),
            () => showDialog(context: context, builder: (_) => const InstructionsScreen())
          ),
          (
            tr(context, '🎞️ ${carnetName(context)} : mes films trouvés', '🎞️ ${carnetName(context)}: movies I found'),
            () => CarnetScreen.open(context)
          ),
          (tr(context, '💬 Revoir les bulles d\'aide', '💬 Show the tips again'), () => setState(() => _coachIndex = 0)),
          (
            tr(context, '🎬 Tutoriel (4 énigmes de la v1)', '🎬 Tutorial (4 riddles from v1)'),
            () => RiddleRunner.openTutorial(context)
          ),
        ],
      ),
    );
  }

  /// Version web de test : la carte d'un ancien joueur (fausse partie v1 de
  /// 122 énigmes), reprise par la vraie fonction de reprise, puis son message.
  Future<void> _runV1Demo() async {
    final game = context.read<GameState>();
    final data = _game.data;
    await game.webTestSetV1Progress();
    await _progress.reset();
    _progress.webTestAllowV1Migration();
    await runV1Reprise(game: game, progress: _progress, data: data);
    _progress.setCoachDone();
    if (!mounted) return;
    await _refreshOverlay();
    if (!mounted) return;
    setState(() {});
    await _showV1Welcome();
  }

  void _openTestTools() {
    if (kWebTest) {
      showWebTestPanel(context, onDemo: _runV1Demo);
      return;
    }
    final game = context.read<GameState>();
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => _MenuDialog(
          title: tr(context, 'OUTILS DE TEST', 'TEST TOOLS'),
          subtitle: tr(context, 'Version interne seulement (jamais dans la version publiée).',
              'Internal build only (never in the published app).'),
          header: SwitchListTile(
            value: _progress.openAll,
            activeThumbColor: AppColors.goldBright,
            title: Text(tr(context, 'Tout ouvrir (aperçu des régions)', 'Open everything (preview)'),
                style: AppTextStyles.body(size: 14, color: const Color(0xFFECE3D2))),
            onChanged: (v) {
              _progress.setOpenAll(v);
              setLocal(() {});
            },
          ),
          items: [
            (
              tr(context, '🃏 +3 jokers de chaque', '🃏 +3 of each joker'),
              () => game.grantJokers(reveal: 3, eliminate: 3, actor: 3, character: 3, hint: 3, redJoker: 3, skip: 3)
            ),
            (
              tr(context, '👑 Zone conseillée : 4 ★ sur 5', '👑 Suggested zone: 4 ★ of 5'),
              () {
                final n = _game.debugAlmostConquer();
                showMapToast(
                    context,
                    tr(context, 'Zone conseillée presque conquise', 'Suggested zone almost conquered'),
                    tr(context, '$n énigme(s) marquée(s) trouvée(s) : il en reste une à jouer.',
                        '$n riddle(s) marked found: one left to play.'));
              }
            ),
            (
              tr(context, '🏆 Région presque terminée', '🏆 Region almost complete'),
              () {
                final n = _game.debugAlmostCompleteRegion();
                showMapToast(
                    context,
                    tr(context, 'Région presque terminée', 'Region almost complete'),
                    tr(context, '$n énigme(s) marquée(s) trouvée(s) : la dernière de la zone conseillée reste à jouer.',
                        '$n riddle(s) marked found: the last one of the suggested zone is left to play.'));
              }
            ),
            (
              tr(context, '★ +5 étoiles ailleurs', '★ +5 stars elsewhere'),
              () {
                final n = _game.debugAddStars(5);
                showMapToast(context, '+$n ★', '');
              }
            ),
            (
              tr(context, '🗺️ À 1 ★ de la prochaine région', '🗺️ 1 ★ from the next region'),
              () {
                final next = _game.rules.nextLockedRegion();
                final n = next == null ? 0 : _game.debugAddStars(next.missing - 1);
                showMapToast(context, '+$n ★', '');
              }
            ),
            (
              tr(context, '🗑️ Effacer la progression de la carte', '🗑️ Erase map progress'),
              () async {
                await _progress.reset();
                if (!mounted) return;
                showMapToast(context, tr(context, 'Carte remise à zéro', 'Map reset'), '');
                // Les bulles du premier lancement reviennent avec la carte neuve.
                setState(() => _coachIndex = 0);
              }
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<MapProgress>();
    context.watch<GameState>();
    context.watch<AppSettings>();
    final game = _game;
    final data = game.data;
    final rules = game.rules;
    final img = _layers.image;
    final steps = _coachIndex == null || img == null ? const <CoachStep>[] : _coachSteps();
    // Zone de la flèche « ICI » et du bouton « Continuer » (null : tout est
    // conquis dans les régions ouvertes).
    final recommended = rules.recommendedZone(lastZoneId: progress.lastZoneId);
    final dailyBand = _dailyBannerShown(context) ? kDailyBannerHeight : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFF11315D),
      body: Stack(
        children: [
          if (img == null)
            const Center(child: CircularProgressIndicator(color: AppColors.goldBright))
          else
            Positioned.fill(
              child: MapView(
                key: const ValueKey('continent-view'),
                contentSize: Size(data.map.repereW, data.map.repereH),
                layers: [_layers.layer()!],
                tiltDeg: data.map.tilt,
                controller: _controller,
                // Barre du haut (+ ruban « version de test » en interne).
                topInset: MediaQuery.paddingOf(context).top + (kInternalBuild ? 72 : 56) + dailyBand,
                // Bas : la ligne « Prochaine région », et au-dessus le bouton
                // « Continuer » quand il y a une zone à jouer.
                bottomInset: recommended == null ? 64 : kContinentBottomWithContinue,
                // Portrait : le continent remplit la hauteur utile (moins de mer
                // vide) ; on glisse de gauche à droite, les îles hors champ sont
                // signalées par des flèches au bord de l'écran.
                fitHeight: true,
                containFactor: 0.98,
                zoomButtons: true,
                // Vue d'ensemble (cadrage d'arrivée) : la carte et les îles,
                // sans noms ; les noms des régions arrivent en zoomant (petites
                // étiquettes), puis leurs étoiles (retour de Damien, 02/12).
                zoomSteps: kContinentZoomSteps,
                onTap: _onMapTap,
                markers: _markers(data, rules, progress),
              ),
            ),
          Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _TopBar(
                  onTestTools: _openTestTools,
                  onHelp: _openHelp,
                  // « Continuer l'aventure » de l'énigme du jour : comme le bouton CONTINUER.
                  onContinue: img != null && recommended != null ? _continue : null)),
          if (_banner case final b?)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 64 + dailyBand,
              left: 16,
              right: 16,
              child: _RegionCompleteBanner(
                key: ValueKey('banner-${b.region.id}'),
                region: b.region,
                reward: b.reward,
                onDone: () {
                  if (!b.done.isCompleted) b.done.complete();
                },
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (img != null && recommended != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ContinueButton(zone: recommended, data: data, rules: rules, onTap: _continue),
                    ),
                  _BottomHint(rules: rules),
                ],
              ),
            ),
          ),
          if (_coachIndex != null && steps.isNotEmpty)
            Positioned.fill(
              child: CoachOverlay(
                step: steps[_coachIndex!.clamp(0, steps.length - 1)],
                index: _coachIndex!,
                count: steps.length,
                onNext: _nextCoach,
              ),
            ),
        ],
      ),
    );
  }

  List<MapMarker> _markers(ContinentData data, ContinentRules rules, MapProgress progress) {
    final w = data.map.repereW, h = data.map.repereH;
    final map = data.map;
    final out = <MapMarker>[];
    final recommended = rules.recommendedZone(lastZoneId: progress.lastZoneId);
    // Ordre de pose (les suivants s'écartent des précédents) : l'étiquette de
    // la région conseillée et sa flèche (voir MapView), régions ouvertes,
    // régions fermées, îles (en mer, elles cèdent la place aux noms posés sur
    // les terres), terres inconnues.
    MapMarker regionMarker(MapRegion r) => MapMarker(
        key: ValueKey('region-label-${r.id}'),
        at: r.label,
        avoidOverlap: true,
        // Près du bord : décalée vers l'intérieur, jamais coupée.
        keepOnScreen: true,
        // Vue d'ensemble : aucun nom (la carte reste lisible) ; ils arrivent
        // en zoomant.
        minLevel: 1,
        // Sans place libre, une étiquette s'efface plutôt que d'en chevaucher
        // une autre (11 régions depuis le Projet 1B). Toujours montrée : celle
        // de la région conseillée (flèche « ICI »).
        optional: r.reserve || r.id != recommended?.regionId,
        child: _RegionLabel(region: r, rules: rules, progress: progress, onTap: () => _onRegionTap(r)),
      );
    int rank(MapRegion r) => r.reserve ? 2 : (rules.regionOpen(r.id) ? 0 : 1);
    final regions = [...map.regions]..sort((a, b) => rank(a).compareTo(rank(b)));
    out.addAll(regions.where((r) => !r.reserve).map(regionMarker));
    // Îles : des points de la carte (elles suivent glissement, zoom et
    // inclinaison) ; hors champ, une flèche au bord de l'écran les signale.
    for (final island in data.islands) {
      if (!islandVisible(context, island)) continue;
      final status = islandStatus(context, island);
      out.add(MapMarker(
        key: ValueKey('island-${island.id}'),
        at: Offset(island.at.dx * w, island.at.dy * h),
        anchor: const Offset(-0.5, -0.35),
        avoidOverlap: true,
        // Entière à l'écran ; hors champ, remplacée par sa flèche de bord.
        keepOnScreen: true,
        edgeHint: EdgeHint(symbol: island.symbol, alert: status.actionable),
        // Flèche de bord d'une île que la carte ne peut pas amener à l'écran
        // (PC) : elle ouvre l'île elle-même.
        onEdgeTap: () => openIsland(context, island),
        child: IslandMarker(island: island, onTap: () => openIsland(context, island)),
      ));
    }
    out.addAll(regions.where((r) => r.reserve).map(regionMarker));
    if (recommended != null) {
      final r = map.regionById[recommended.regionId]!;
      // Vue d'ensemble : le seul repère posé sur les terres, une petite flèche
      // « ICI » sur la région conseillée (hors champ : flèche au bord).
      out.add(MapMarker(
        key: const ValueKey('recommended-arrow-far'),
        at: r.label,
        anchor: const Offset(-0.5, -1),
        avoidOverlap: true,
        keepOnScreen: true,
        maxLevel: 0,
        edgeHint: const EdgeHint(symbol: '★', alert: false),
        onEdgeTap: () => _onRegionTap(r),
        // La marge du haut garde la place du rebond (10 dp) : rien ne s'y pose.
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: BouncingArrow(label: tr(context, 'ICI', 'HERE')),
        ),
      ));
      // En zoomant : la flèche suit l'étiquette de la région (même décalée),
      // peinte par-dessus les autres ; elle passe sous l'étiquette si une île,
      // une flèche de bord ou une autre étiquette occupe le dessus.
      out.add(MapMarker(
        key: const ValueKey('recommended-arrow'),
        at: r.label,
        attachTo: ValueKey('region-label-${r.id}'),
        minLevel: 1,
        child: BouncingArrow(label: tr(context, 'ICI', 'HERE')),
        childBelow: BouncingArrow(label: tr(context, 'ICI', 'HERE'), pointUp: true),
      ));
    }
    return out;
  }
}

/// Étiquette d'une région sur le continent.
class _RegionLabel extends StatelessWidget {
  final MapRegion region;
  final ContinentRules rules;
  final MapProgress progress;
  final VoidCallback onTap;
  const _RegionLabel({required this.region, required this.rules, required this.progress, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = region;
    final en = isEn(context);
    if (r.reserve) {
      return IgnorePointer(
        child: Text(tr(context, 'Terres inconnues', 'Unknown lands'),
            style: AppTextStyles.display(size: 14, color: const Color(0xCC3A3F4A))),
      );
    }
    final open = rules.regionOpen(r.id);
    final freshCount = r.zoneIds.where((id) => progress.newZones.contains(id) && rules.openZones.contains(id)).length;
    final isNew = progress.newRegions.contains(r.id);
    final stars = rules.regionStars(r.id), total = rules.regionTotalStars(r.id);
    final done = rules.regionConquered(r.id), zones = rules.regionZoneCount(r.id);
    // Petites étiquettes, comme celles des zones dans le gros plan d'une
    // région (retour de Damien, 02/12) : au 1er palier de zoom le nom seul
    // (cadenas, coupe), au suivant ses étoiles en plus. De loin, aucune (voir
    // regionMarker).
    final details = MapZoom.of(context) >= 2;
    // Région terminée à 100 % : étiquette dorée.
    final complete = open && rules.regionComplete(r.id);
    final ink = complete ? const Color(0xFF2A1A08) : const Color(0xFFECE3D2);
    final card = Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
      constraints: const BoxConstraints(maxWidth: 150),
      decoration: BoxDecoration(
        color: complete ? null : (open ? const Color(0xE0120D09) : const Color(0xB3120D09)),
        gradient: complete
            ? const LinearGradient(colors: [Color(0xF08A6A1F), Color(0xF0D9B24C), Color(0xF08A6A1F)])
            : null,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
            color: complete
                ? const Color(0xFFFFF1C1)
                : (open ? AppColors.gold.withValues(alpha: 0.7) : const Color(0x66C9A24B)),
            width: complete || (isNew && open) ? 1.5 : 1),
        boxShadow: const [BoxShadow(color: Color(0x77000000), blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text((!open ? '🔒 ' : '') + (complete ? '🏆 ' : '') + r.nameFor(en ? 'en' : 'fr'),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AppTextStyles.body(
                      size: 11,
                      weight: FontWeight.w800,
                      color: complete
                          ? const Color(0xFF2A1A08)
                          : (open ? AppColors.goldBright : const Color(0xFFCFC3AE)))
                  .copyWith(height: 1.1)),
          if (details)
            Text(
                complete
                    ? '100 % · $stars ★'
                    : open
                        ? '★ $stars/$total · 👑 $done/$zones'
                        : tr(context, 'à ${_threshold(r)} ★', 'at ${_threshold(r)} ★'),
                style: AppTextStyles.body(size: 10, weight: FontWeight.w700, color: open ? ink : const Color(0xFFCFC3AE))),
        ],
      ),
    );
    return MapTap(
      onTap: onTap,
      child: Padding(
        // Le ruban NOUVEAU et la pastille débordent de la carte : la marge les
        // contient (l'anti-chevauchement compte toute la taille du repère).
        padding: const EdgeInsets.fromLTRB(6, 10, 10, 6),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            card,
            if (isNew && open)
              Positioned(top: -9, left: -4, child: Ribbon(text: tr(context, 'NOUVEAU', 'NEW'))),
            if (freshCount > 0 && open) Positioned(top: -8, right: -8, child: RedBadge(text: '$freshCount')),
          ],
        ),
      ),
    );
  }

  int _threshold(MapRegion r) => rules.map.thresholdFor(r.id) ?? 0;
}

class _TopBar extends StatelessWidget {
  final VoidCallback onTestTools;
  final VoidCallback onHelp;
  final VoidCallback? onContinue;
  const _TopBar({required this.onTestTools, required this.onHelp, this.onContinue});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final game = context.watch<GameState>();
    final rules = context.read<ContinentGame>().rules;
    final t = AppLocalizations.of(context);
    return TopFade(
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  InkWell(
                    key: const ValueKey('continentProfile'),
                    onTap: () => showProfileDialog(context),
                    borderRadius: BorderRadius.circular(20),
                    child: AvatarView(avatar: settings.avatar, radius: 17, background: AppColors.gold),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          // Un toucher ouvre le Carnet : les films déjà trouvés (2.2.0).
                          HudChip(
                              chipKey: const ValueKey('continentStars'),
                              leading: '★',
                              text: '${rules.stars} / ${rules.totalStars}',
                              onTap: () => CarnetScreen.open(context)),
                          const SizedBox(width: 5),
                          HudChip(leading: '🗺️', text: '${frNumber(rules.continentShare * 100, context)} %'),
                          const SizedBox(width: 5),
                          HudChip(
                            chipKey: const ValueKey('continentJokers'),
                            leading: '🃏',
                            text: '${totalJokers(game)}',
                            onTap: () => showDialog(context: context, builder: (_) => const JokersDialog()),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  HudIconButton(
                    icon: Icons.settings,
                    tooltip: t.settingsTitle,
                    onTap: () => showDialog(context: context, builder: (_) => const SettingsScreen()),
                  ),
                  const SizedBox(width: 5),
                  HudIconButton(
                    icon: Icons.shopping_cart,
                    tooltip: t.homeShop,
                    onTap: () => showDialog(context: context, builder: (_) => const ShopScreen()),
                  ),
                  const SizedBox(width: 5),
                  HudIconButton(
                      buttonKey: const ValueKey('continentHelp'),
                      icon: Icons.help_outline,
                      tooltip: t.homeHelp,
                      onTap: onHelp),
                ],
              ),
              if (kInternalBuild)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: InkWell(
                      key: const ValueKey('continentTestTools'),
                      onTap: onTestTools,
                      child: Ribbon(
                          text: kWebTest ? 'VERSION DE TEST · 📝 DONNE TON AVIS' : 'VERSION DE TEST · 🧪 OUTILS',
                          color: const Color(0xFF5B3A8C)),
                    ),
                  ),
                ),
              // L'énigme du jour (2.2.0) : le rendez-vous, sous la barre.
              if (_dailyBannerShown(context))
                Padding(padding: const EdgeInsets.only(top: 8), child: DailyBanner(onContinue: onContinue)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton « Continuer » du continent : la prochaine énigme de la zone
/// conseillée (flèche « ICI »), en un toucher.
class _ContinueButton extends StatelessWidget {
  final MapZone zone;
  final ContinentData data;
  final ContinentRules rules;
  final VoidCallback onTap;
  const _ContinueButton({required this.zone, required this.data, required this.rules, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final loc = isEn(context) ? 'en' : 'fr';
    final n = data.riddlesOf(zone.id).length;
    return Center(
      child: ElevatedButton(
        key: const ValueKey('continentContinue'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.crimson,
          elevation: 6,
          padding: const EdgeInsets.fromLTRB(18, 8, 24, 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: AppColors.goldBright.withValues(alpha: 0.7)),
          ),
        ),
        onPressed: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.play_arrow_rounded, size: 30, color: Color(0xFFECE3D2)),
            const SizedBox(width: 6),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'CONTINUER', 'CONTINUE'),
                    style: AppTextStyles.display(size: 19, color: const Color(0xFFECE3D2))),
                Text('${data.zoneName(zone, loc)} · ${rules.starsIn(zone.id)} / $n ★',
                    style: AppTextStyles.body(size: 11, weight: FontWeight.w600, color: const Color(0xFFF3D9A0))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomHint extends StatelessWidget {
  final ContinentRules rules;
  const _BottomHint({required this.rules});

  @override
  Widget build(BuildContext context) {
    final next = rules.nextLockedRegion();
    final en = isEn(context);
    final text = next == null
        ? tr(context, 'Touche une région pour y entrer · glisse pour explorer · pince pour zoomer',
            'Tap a region to enter · drag to explore · pinch to zoom')
        : tr(context,
            'Prochaine région : ${next.region.nameFor('fr')} à ${rules.map.thresholdFor(next.region.id)} ★ (encore ${next.missing})',
            'Next region: ${next.region.nameFor(en ? 'en' : 'fr')} at ${rules.map.thresholdFor(next.region.id)} ★ (${next.missing} to go)');
    return IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xD9120D09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
          ),
          child: Text(text,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 11.5, weight: FontWeight.w600, color: const Color(0xFFECE3D2))),
        ),
      ),
    );
  }
}

/// Petit menu en boîte de dialogue (aide, outils de test).
class _MenuDialog extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? header;
  final List<(String, VoidCallback)> items;
  const _MenuDialog({required this.title, required this.items, this.subtitle, this.header});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF241C16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(subtitle!,
                    textAlign: TextAlign.center, style: AppTextStyles.body(size: 11.5, color: const Color(0xFF9C8D78))),
              ),
            const SizedBox(height: 10),
            if (header != null) header!,
            for (final (label, action) in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: AppColors.gold),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    action();
                  },
                  child: Text(label,
                      style: AppTextStyles.body(size: 13.5, weight: FontWeight.w700, color: AppColors.goldBright)),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.of(context).commonClose,
                  style: AppTextStyles.body(size: 13, color: const Color(0xFF9C8D78))),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bannière « Région terminée » : arrive, reste un moment, repart (ou se
/// ferme au toucher), puis appelle [onDone].
class _RegionCompleteBanner extends StatefulWidget {
  final MapRegion region;
  final String reward;
  final VoidCallback onDone;
  const _RegionCompleteBanner({super.key, required this.region, required this.reward, required this.onDone});

  @override
  State<_RegionCompleteBanner> createState() => _RegionCompleteBannerState();
}

class _RegionCompleteBannerState extends State<_RegionCompleteBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4600))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final en = isEn(context);
    return GestureDetector(
      key: const ValueKey('regionCompleteBanner'),
      onTap: () {
        _c.stop();
        widget.onDone();
      },
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = _c.value;
          // Entrée (0-12 %), pause, sortie (88-100 %).
          final inT = Curves.easeOutBack.transform((t / 0.12).clamp(0.0, 1.0));
          final outT = Curves.easeIn.transform(((t - 0.88) / 0.12).clamp(0.0, 1.0));
          return Opacity(
            opacity: (1 - outT).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -40 * (1 - inT) - 30 * outT),
              child: Transform.scale(scale: 0.8 + 0.2 * inT, child: child),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF8A6A1F), Color(0xFFE8C468), Color(0xFF8A6A1F)]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFFF1C1), width: 2),
            boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr(context, '🏆 RÉGION TERMINÉE À 100 % !', '🏆 REGION 100 % COMPLETE!'),
                  textAlign: TextAlign.center, style: AppTextStyles.display(size: 22, color: const Color(0xFF2A1A08))),
              Text(widget.region.nameFor(en ? 'en' : 'fr').toUpperCase(),
                  textAlign: TextAlign.center, style: AppTextStyles.display(size: 18, color: const Color(0xFF3A2408))),
              if (widget.reward.isNotEmpty)
                Text(tr(context, 'Récompense : ${widget.reward}', 'Reward: ${widget.reward}'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 13, weight: FontWeight.w800, color: const Color(0xFF2A1A08))),
            ],
          ),
        ),
      ),
    );
  }
}

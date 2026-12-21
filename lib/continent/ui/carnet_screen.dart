import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/puzzle.dart';
import '../../services/game_state.dart';
import '../../theme/app_theme.dart';
import '../data/continent_data.dart';
import '../data/continent_map.dart';
import '../logic/carnet.dart';
import '../logic/map_progress.dart';
import '../naming.dart';
import 'common.dart';
import 'indicators.dart';
import 'region_screen.dart';
import 'riddle_runner.dart';

/// Nom de l'écran, en français et en anglais (validé par Damien le 20/12/2026
/// pour le français ; un seul endroit à changer).
String carnetName(BuildContext context) => tr(context, 'Carnet', 'Notebook');

String _films(BuildContext context, int n) => tr(context, n > 1 ? '$n films' : '$n film', n == 1 ? '$n movie' : '$n movies');

/// Début du pitch d'une énigme écrite, avec les vrais noms à la place des
/// noms de l'énigme (le film est trouvé : plus rien à cacher).
String carnetPitch(Puzzle puzzle, String locale) {
  var text = puzzle.pitchTemplateFor(locale).replaceAll('{p1}', puzzle.p1.realFor(locale));
  if (puzzle.hasP2) text = text.replaceAll('{p2}', puzzle.p2.realFor(locale));
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Le Carnet (2.2.0) : tous les films déjà trouvés, rangés par région puis par
/// zone ; un toucher rouvre la révélation d'un film. Ouvert par la pastille
/// des étoiles du continent. Ne change rien à la partie : ni étoile, ni joker,
/// ni sauvegarde.
class CarnetScreen extends StatefulWidget {
  const CarnetScreen({super.key});

  static Future<void> open(BuildContext context) {
    final game = context.read<ContinentGame>();
    final carnet = Carnet.build(game.data, game.progress.statusOf, locale: game.locale);
    context.read<GameState>().analytics.logMapCarnetOpen(films: carnet.films);
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CarnetScreen()));
  }

  @override
  State<CarnetScreen> createState() => _CarnetScreenState();
}

class _CarnetScreenState extends State<CarnetScreen> {
  /// Régions dépliées ; null tant que la première n'a pas été choisie.
  Set<int>? _open;
  bool _busy = false;

  /// À l'ouverture : la région de la dernière zone jouée si elle a des films,
  /// sinon la première du carnet. Tout est déplié quand le carnet est court.
  Set<int> _initialOpen(Carnet carnet, ContinentGame game) {
    if (carnet.regions.isEmpty) return {};
    if (carnet.films <= 12) return {for (final r in carnet.regions) r.region.id};
    final last = game.data.map.zoneById[game.progress.lastZoneId ?? -1]?.regionId;
    final ids = {for (final r in carnet.regions) r.region.id};
    return {last != null && ids.contains(last) ? last : carnet.regions.first.region.id};
  }

  Future<void> _openFilm(MapZone zone, ZoneRiddle riddle) async {
    if (_busy) return;
    _busy = true;
    try {
      await RiddleRunner.open(context,
          zone: zone, index: riddle.index, background: RegionScreen.backgroundFor(zone.regionId), rereadOnly: true);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = context.read<ContinentGame>();
    final progress = context.watch<MapProgress>();
    final loc = isEn(context) ? 'en' : 'fr';
    final carnet = Carnet.build(game.data, progress.statusOf, locale: game.locale);
    final open = _open ??= _initialOpen(carnet, game);
    final stars = game.rules.stars;
    final others = stars - carnet.films;

    return Stack(
      fit: StackFit.expand,
      children: [
        const _Backdrop(),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          HudIconButton(
                            buttonKey: const ValueKey('carnetBack'),
                            icon: Icons.arrow_back,
                            tooltip: tr(context, 'Retour à la carte', 'Back to the map'),
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 10),
                          // Rétrécit plutôt que de se couper en plein mot (petit écran, grand texte, police dyslexie).
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(carnetName(context).toUpperCase(),
                                  style: AppTextStyles.display(size: 30, color: AppColors.goldBright)),
                            ),
                          ),
                          HudChip(chipKey: const ValueKey('carnetCount'), leading: '🎬', text: _films(context, carnet.films)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text.rich(
                              key: const ValueKey('carnetLede'),
                              TextSpan(children: [
                                TextSpan(
                                  text: tr(
                                      context,
                                      carnet.films > 1 ? '${carnet.films} films trouvés' : '${carnet.films} film trouvé',
                                      carnet.films == 1 ? '1 movie found' : '${carnet.films} movies found'),
                                  style: AppTextStyles.body(size: 12.5, weight: FontWeight.w800, color: AppColors.goldBright),
                                ),
                                TextSpan(text: tr(context, ' sur ${carnet.total}', ' out of ${carnet.total}')),
                              ]),
                              style: AppTextStyles.body(size: 12.5, color: const Color(0xFFCFC3AE)),
                            ),
                          ),
                          if (!carnet.isEmpty)
                            Text(tr(context, 'touche un film pour le revoir', 'tap a movie to see it again'),
                                style: AppTextStyles.body(size: 11, color: const Color(0xFF9C8D78))),
                        ],
                      ),
                      if (others > 0)
                        // Les étoiles de la pastille comptent aussi les questions des pauses fun :
                        // on le dit, pour que « 31 ★ » et « 26 films » ne ressemblent pas à une erreur.
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            tr(
                                context,
                                '$stars ★ en tout : ${_films(context, carnet.films)} + ${others > 1 ? '$others questions' : '1 question'} des pauses fun',
                                '$stars ★ in all: ${_films(context, carnet.films)} + ${others > 1 ? '$others fun-break questions' : '1 fun-break question'}'),
                            key: const ValueKey('carnetStarsLine'),
                            // Demi-gras : comme partout dans le jeu, « ★ » n'est jamais en graisse normale.
                            style: AppTextStyles.body(size: 11, weight: FontWeight.w600, color: const Color(0xFF9C8D78)),
                          ),
                        ),
                      const SizedBox(height: 6),
                      LayoutBuilder(
                        builder: (_, c) => ThinProgress(
                            value: carnet.total == 0 ? 0 : carnet.films / carnet.total, width: c.maxWidth),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: carnet.isEmpty
                            ? const _EmptyCarnet()
                            : ListView(
                                key: const ValueKey('carnetList'),
                                padding: const EdgeInsets.only(bottom: 16),
                                children: [
                                  for (final r in carnet.regions) ...[
                                    _RegionHeader(
                                      region: r,
                                      locale: loc,
                                      open: open.contains(r.region.id),
                                      onTap: () => setState(() {
                                        if (!open.remove(r.region.id)) open.add(r.region.id);
                                      }),
                                    ),
                                    if (open.contains(r.region.id))
                                      for (final z in r.zones) _ZoneBlock(zone: z, locale: loc, onFilm: _openFilm),
                                  ],
                                  Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Text(
                                        tr(context, '🔒 Les films pas encore trouvés restent secrets.',
                                            "🔒 Movies you haven't found yet stay secret."),
                                        textAlign: TextAlign.center,
                                        style: AppTextStyles.body(size: 11, color: const Color(0xFF9C8D78))),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fond du Carnet : le continent flouté et assombri. Toujours sombre (les
/// textes de la carte sont clairs, quel que soit le thème de la v1).
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF0C0906)),
        ClipRect(
          child: RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7, tileMode: TileMode.clamp),
              child: Image(
                image: const ResizeImage(AssetImage(MapAssets.continentImage), width: 480, policy: ResizeImagePolicy.fit),
                fit: BoxFit.cover,
                filterQuality: FilterQuality.low,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xE60C0906), Color(0xB30C0906), Color(0xCC0C0906)],
              stops: [0, 0.25, 1],
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyCarnet extends StatelessWidget {
  const _EmptyCarnet();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎬', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 10),
            Text(tr(context, 'TON CARNET EST VIDE', 'YOUR NOTEBOOK IS EMPTY'),
                key: const ValueKey('carnetEmpty'),
                textAlign: TextAlign.center,
                style: AppTextStyles.display(size: 22, color: AppColors.goldBright)),
            const SizedBox(height: 6),
            Text(
                tr(context, 'Chaque film trouvé sur la carte vient se ranger ici. Tu pourras le revoir quand tu veux.',
                    'Every movie you find on the map is saved here. Revisit it anytime.'),
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 13, color: const Color(0xFFCFC3AE)).copyWith(height: 1.4)),
          ],
        ),
      ),
    );
  }
}

class _RegionHeader extends StatelessWidget {
  final CarnetRegion region;
  final String locale;
  final bool open;
  final VoidCallback onTap;
  const _RegionHeader({required this.region, required this.locale, required this.open, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: ValueKey('carnetRegion:${region.region.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 42,
          padding: const EdgeInsets.only(left: 12, right: 8),
          decoration: BoxDecoration(
            color: const Color(0xDB120D09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: region.region.color,
                  border: Border.all(color: const Color(0x40FFFFFF), width: 1.5),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(region.region.nameFor(locale).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.display(size: 20, color: AppColors.goldBright)),
              ),
              Text(_films(context, region.films),
                  style: AppTextStyles.body(size: 11.5, weight: FontWeight.w700, color: AppColors.gold)),
              const SizedBox(width: 4),
              Icon(open ? Icons.expand_more : Icons.chevron_right, color: AppColors.gold, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _ZoneBlock extends StatelessWidget {
  final CarnetZone zone;
  final String locale;
  final void Function(MapZone zone, ZoneRiddle riddle) onFilm;
  const _ZoneBlock({required this.zone, required this.locale, required this.onFilm});

  @override
  Widget build(BuildContext context) {
    final data = context.read<ContinentGame>().data;
    final name = data.zoneName(zone.zone, locale);
    final pictos = zone.zone.isPictos;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 2, 5),
            child: Row(
              children: [
                // Le nom prend toute la place jusqu'au compteur, qui reste collé au bord droit : avec un Spacer
                // à côté d'un Flexible, le nom n'avait droit qu'à la moitié de la ligne et perdait son numéro.
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                AppTextStyles.body(size: 11.5, weight: FontWeight.w700, color: const Color(0xFFCFC3AE))),
                      ),
                      // « Premières images » ne dit pas son genre : on l'ajoute.
                      if (pictos && !name.contains(kStoryboardName)) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(4)),
                          child: Text(kStoryboardName.toUpperCase(),
                              style: AppTextStyles.body(size: 9, weight: FontWeight.w800, color: const Color(0xFF2A1A08))
                                  .copyWith(letterSpacing: 0.8)),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text('${zone.found.length} / ${zone.total} ★',
                    style: AppTextStyles.body(size: 11.5, weight: FontWeight.w700, color: AppColors.gold)),
              ],
            ),
          ),
          if (pictos)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Toujours autant de colonnes que la zone a de films : les vignettes gardent leur taille.
                for (var i = 0; i < zone.total; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: i < zone.found.length
                        ? _PictoThumb(riddle: zone.found[i] as PictoZoneRiddle, locale: locale, onTap: () => onFilm(zone.zone, zone.found[i]))
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            )
          else
            for (final r in zone.found)
              _FilmRow(riddle: r as WrittenRiddle, locale: locale, onTap: () => onFilm(zone.zone, r)),
        ],
      ),
    );
  }
}

class _FilmRow extends StatelessWidget {
  final WrittenRiddle riddle;
  final String locale;
  final VoidCallback onTap;
  const _FilmRow({required this.riddle, required this.locale, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final puzzle = riddle.puzzle;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        key: ValueKey('carnetFilm:${riddle.key}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 6, 4, 6),
          decoration: BoxDecoration(
            color: const Color(0x57000000),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.goldBright),
                // Graisse 700 : jamais plus de 800 dans le jeu, et « ★ » en 600 ou 700.
                child: const Text('★',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF2A1A08))),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${puzzle.titleFor(locale)} (${puzzle.year})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.goldBright)),
                    Text(carnetPitch(puzzle, locale),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(size: 11, color: const Color(0xFFA89A84))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.gold, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _PictoThumb extends StatelessWidget {
  final PictoZoneRiddle riddle;
  final String locale;
  final VoidCallback onTap;
  const _PictoThumb({required this.riddle, required this.locale, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final picto = riddle.picto;
    return InkWell(
      key: ValueKey('carnetFilm:${riddle.key}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.65)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.asset(
                  picto.assetPath,
                  fit: BoxFit.cover,
                  cacheWidth: 220,
                  errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0x33FFFFFF)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(picto.titleFor(locale),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 10, weight: FontWeight.w700, color: const Color(0xFFECE3D2))
                  .copyWith(height: 1.2)),
        ],
      ),
    );
  }
}

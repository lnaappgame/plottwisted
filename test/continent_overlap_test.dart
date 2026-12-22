import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/coach_marks.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/map_view.dart';
import 'package:cine_devinette/continent/ui/region_screen.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';

/// Repères de la carte : aucun ne doit être coupé par le bord de l'écran ni
/// en chevaucher un autre (étiquettes de régions et de zones, îles, flèches de
/// bord, flèche « ICI », boutons de zoom), sur le continent et dans le gros
/// plan de chacune des 8 régions, à plusieurs niveaux de zoom. Dans les gros
/// plans, aucune étiquette ni pastille ne couvre un grand décor peint
/// (assets/continent/decors.json : palais, phare, avion, tentes...).

List<MapDecor> _decors() => MapDecor.parseList(File('assets/continent/decors.json').readAsStringSync());

ContinentData _data() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
      decors: _decors(),
    );

/// Noms des décors, dans l'ordre de MapView.keepClear (pour les messages).
final List<String> _decorNames = [for (final d in _decors()) '${d.name} (région ${d.regionId})'];

/// Repères qui ne doivent jamais couvrir un décor : étiquettes et pastilles
/// de zones (« Bientôt » compris), noms des régions fermées.
bool _mustKeepClear(String key) => key.startsWith('zone-label-') || key.startsWith('region-lock-');

/// Polices Google Fonts : téléchargées à l'exécution, la requête reste en
/// attente en test (voir continent_screen_test.dart).
class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _HangingHttpClient();
}

class _HangingHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('Url') || name.contains('open') || name.contains('get') || name.contains('post')) {
      return Completer<HttpClientRequest>().future;
    }
    return null;
  }
}

/// Polices de remplacement aux proportions proches de celles du téléphone
/// (Bebas Neue étroite → Impact ; Libre Franklin / Roboto → Segoe UI), si
/// elles existent sur la machine (Windows). Sans elles, la police de test
/// (carrés pleins, bien plus large) rend le test plus sévère.
Future<void> _loadStandInFonts() async {
  Future<void> load(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }

  const fonts = r'C:\Windows\Fonts';
  await load('BebasNeue_regular', '$fonts\\impact.ttf');
  await load('BebasNeue', '$fonts\\impact.ttf');
  for (final v in ['regular', '500', '600']) {
    await load('LibreFranklin_$v', '$fonts\\segoeui.ttf');
  }
  for (final v in ['700', '800', '900']) {
    await load('LibreFranklin_$v', '$fonts\\segoeuib.ttf');
  }
  await load('Roboto', '$fonts\\segoeuib.ttf');
}

bool _isMarker(String key) =>
    key.startsWith('region-label-') ||
    key.startsWith('island-') ||
    key.startsWith('zone-label-') ||
    key.startsWith('region-lock-') ||
    key.startsWith('edge:') ||
    key.startsWith('recommended-arrow') ||
    key.startsWith('zone-arrow');

// La petite flèche « ICI » de la vue d'ensemble (recommended-arrow-far) garde déjà la place de son rebond.
bool _isArrow(String key) =>
    (key.startsWith('recommended-arrow') && !key.startsWith('recommended-arrow-far')) || key.startsWith('zone-arrow');

/// Rectangles (écran, dp) des repères affichés.
List<(String, Rect)> _markerRects(WidgetTester tester) {
  final out = <(String, Rect)>[];
  final seen = <String>{};
  for (final e
      in find.byWidgetPredicate((w) => (w is LayoutId || w is Positioned) && w.key is ValueKey<String>).evaluate()) {
    final key = (e.widget.key as ValueKey<String>).value;
    if (!_isMarker(key) || !seen.add(key)) continue;
    final box = e.renderObject as RenderBox;
    if (!box.hasSize) continue;
    final r = box.localToGlobal(Offset.zero) & box.size;
    if (r.right < -1000 || r.bottom < -1000) continue; // mis de côté (masqué)
    var rect = r;
    // La flèche rebondit de 10 dp en s'éloignant de sa cible.
    if (_isArrow(key)) {
      rect = key.endsWith(':below')
          ? Rect.fromLTRB(r.left, r.top, r.right, r.bottom + 10)
          : Rect.fromLTRB(r.left, r.top - 10, r.right, r.bottom);
    }
    out.add((key, rect));
  }
  for (final k in ['zoomIn', 'zoomOut']) {
    final f = find.byKey(ValueKey(k));
    if (f.evaluate().isNotEmpty) out.add((k, tester.getRect(f)));
  }
  return out;
}

/// Problèmes de la vue courante : repère coupé par le bord, repère sous une
/// barre, deux repères qui se chevauchent.
List<String> _problems(WidgetTester tester, String view, {required double topInset, required double bottomInset}) {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  final screen = Offset.zero & size;
  final useful = Rect.fromLTRB(0, topInset, size.width, size.height - bottomInset).inflate(0.5);
  final items = _markerRects(tester);
  final out = <String>[];
  for (final (k, r) in items) {
    if (!r.overlaps(screen)) continue;
    if (k == 'zoomIn' || k == 'zoomOut') continue;
    if (!(useful.contains(r.topLeft) && useful.contains(r.bottomRight))) {
      out.add('$view : « $k » coupé ou sous une barre ($r)');
    }
  }
  for (var i = 0; i < items.length; i++) {
    for (var j = i + 1; j < items.length; j++) {
      final (ka, a) = items[i];
      final (kb, b) = items[j];
      if (!a.overlaps(screen) || !b.overlaps(screen)) continue;
      if (a.deflate(1.1).overlaps(b.deflate(1.1))) {
        final inter = a.intersect(b);
        out.add('$view : « $ka » chevauche « $kb » '
            '(${inter.width.toStringAsFixed(0)}×${inter.height.toStringAsFixed(0)} dp)');
      }
    }
  }
  // Grands décors des gros plans : aucune étiquette, aucune pastille dessus.
  for (final mv in find.byType(MapView).evaluate()) {
    final decors = (mv.widget as MapView).controller?.keepClearRects ?? const <Rect>[];
    for (var d = 0; d < decors.length; d++) {
      final r = decors[d];
      if (!r.overlaps(screen)) continue;
      for (final (k, m) in items) {
        if (!_mustKeepClear(k) || !m.overlaps(screen)) continue;
        // Même marge que la pose des repères (MapView : 2 dp de contact toléré).
        if (m.deflate(2.1).overlaps(r)) {
          final inter = m.intersect(r);
          out.add('$view : « $k » couvre le décor « ${d < _decorNames.length ? _decorNames[d] : d} » '
              '(${inter.width.toStringAsFixed(0)}×${inter.height.toStringAsFixed(0)} dp)');
        }
      }
    }
  }
  return out;
}

/// Avec PT2_DUMP_DIR=<dossier>, chaque vue vérifiée qui pose problème (et les
/// vues d'arrivée et dézoomées) est enregistrée en PNG pour la regarder.
final String? _dumpDir = Platform.environment['PT2_DUMP_DIR'];

Future<void> _check(WidgetTester tester, List<String> into, String view,
    {required double topInset, required double bottomInset}) async {
  final found = _problems(tester, view, topInset: topInset, bottomInset: bottomInset);
  into.addAll(found);
  final dir = _dumpDir;
  if (dir == null || (found.isEmpty && !view.contains('arrivée') && !view.contains('dézoomé'))) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('dump-root')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ImageByteFormat.png);
    final name = view.replaceAll(RegExp(r'[^A-Za-z0-9éèàù+−-]+'), '_');
    File('$dir/${found.isEmpty ? '' : 'PB_'}$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _Harness {
  final SaveService save = SaveService();
  late final AppSettings settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false;
  late final GameState game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  final MapProgress progress = MapProgress()..coachDone = true;
  final ContinentData data = _data();
  late final ContinentGame continent = ContinentGame(progress, data: data);

  Widget app(Widget home) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider(create: (_) => EnigmeState(saveService: save, settings: settings)),
          ChangeNotifierProvider(create: (_) => DefiState(saveService: save)),
          ChangeNotifierProvider(create: (_) => StreakState(saveService: save)),
          Provider(create: (_) => SoundService()),
          ChangeNotifierProvider.value(value: progress),
          Provider.value(value: continent),
        ],
        child: RepaintBoundary(
          key: const ValueKey('dump-root'),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('fr'),
            home: home,
          ),
        ),
      );

  /// Toutes les énigmes des zones de la région [regionId] trouvées.
  void completeRegion(int regionId) {
    for (final z in data.map.zonesOf(regionId)) {
      for (final r in data.riddlesOf(z.id)) {
        progress.setStatus(r.key, RiddleStatus.found);
      }
    }
  }
}

/// Le téléphone de test (OnePlus 9) : 1080 × 2268 px utiles, 2,625 px/dp,
/// barre d'état de 39 dp.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2268);
  tester.view.devicePixelRatio = 2.625;
  tester.view.padding = const FakeViewPadding(top: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 102);
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('grands décors : chacun dans le gros plan de sa région, de taille plausible', () {
    final map = _data().map;
    final decors = _decors();
    expect(decors, isNotEmpty);
    for (final d in decors) {
      final frame = map.regionById[d.regionId]?.frame;
      expect(frame, isNotNull, reason: '${d.name} : région ${d.regionId} inconnue');
      expect(frame!.contains(d.rect.topLeft) && frame.contains(d.rect.bottomRight), isTrue,
          reason: '${d.name} : hors du cadre de la région ${d.regionId}');
      expect(d.rect.width, inInclusiveRange(8, 80), reason: '${d.name} : largeur');
      expect(d.rect.height, inInclusiveRange(8, 80), reason: '${d.name} : hauteur');
    }
  });

  Future<List<String>> scanContinent(WidgetTester tester, _Harness h, String name) async {
    await tester.pumpWidget(h.app(const ContinentHome()));
    for (var i = 0; i < 60 && find.byKey(const ValueKey('continent-view')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }
    await _settle(tester);
    const top = 39.0 + 56, bottom = kContinentBottomWithContinue; // bouton « Continuer » affiché
    final problems = <String>[];
    Future<void> check(String view) => _check(tester, problems, '$name / $view', topInset: top, bottomInset: bottom);
    await check('continent arrivée');
    final view = find.byKey(const ValueKey('continent-view'));
    // Glisser jusqu'aux deux bords.
    for (final (label, dx) in [('gauche', 400.0), ('droite', -800.0)]) {
      await tester.drag(view, Offset(dx, 0));
      await _settle(tester, frames: 3);
      await check('continent glissé à $label');
    }
    // Dézoom complet (continent entier), puis zooms avant.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('zoomOut')));
      await _settle(tester, frames: 4);
    }
    await check('continent dézoomé');
    for (var i = 1; i <= 6; i++) {
      await tester.tap(find.byKey(const ValueKey('zoomIn')));
      await _settle(tester, frames: 4);
      await check('continent zoom +$i');
      if (i == 4 || i == 6) {
        for (final (label, d) in [
          ('gauche', const Offset(500, 0)),
          ('haut', const Offset(0, 500)),
          ('droite', const Offset(-1000, 0)),
          ('bas', const Offset(0, -1000)),
        ]) {
          await tester.drag(view, d);
          await _settle(tester, frames: 3);
          await check('continent zoom +$i glissé $label');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
    return problems;
  }

  Future<List<String>> scanRegion(WidgetTester tester, _Harness h, int regionId, String name) async {
    await tester.pumpWidget(h.app(RegionScreen(regionId: regionId)));
    for (var i = 0; i < 60 && find.byKey(const ValueKey('zoomIn')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }
    await _settle(tester);
    const top = 39.0 + 56, bottom = 56.0;
    final problems = <String>[];
    Future<void> check(String view) => _check(tester, problems, '$name / $view', topInset: top, bottomInset: bottom);
    await check('région $regionId arrivée');
    final view = find.byType(MapView);
    for (final (label, d) in [('gauche', const Offset(150, 0)), ('droite', const Offset(-300, 0))]) {
      await tester.drag(view, d);
      await _settle(tester, frames: 4);
      await check('région $regionId glissé $label');
    }
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('zoomOut')));
      await _settle(tester, frames: 4);
      await check('région $regionId zoom −${i + 1}');
    }
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('zoomIn')));
      await _settle(tester, frames: 4);
    }
    await check('région $regionId zoom +2');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
    return problems;
  }

  // Un seul test : les images décodées sont gardées en cache (statique) d'un
  // écran à l'autre, liées à la zone du test qui les a chargées.
  testWidgets('aucun repère coupé ni chevauché, bulles d\'aide comprises : continent et 8 régions', (tester) async {
    _phone(tester);
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = _NoNetwork();
    addTearDown(() => HttpOverrides.global = previousOverrides);
    await tester.runAsync(_loadStandInFonts);

    final problems = <String>[];

    // 0. Bulles d'aide du premier lancement.
    problems.addAll(await _scanCoach(tester));

    // 1. Premier lancement : 0 étoile.
    {
      final h = _Harness();
      problems.addAll(await scanContinent(tester, h, 'départ'));
      problems.addAll(await scanRegion(tester, h, h.data.map.order.first, 'départ'));
      h.progress.dispose();
    }

    // 2. Cœur du cinéma terminé (régions suivantes NOUVELLES, comme la capture
    //    16 de la v0.4), flèche « ICI » dans la région suivante.
    {
      final h = _Harness();
      h.completeRegion(h.data.map.order.first);
      h.progress.markRegionsNew(h.continent.rules.openRegions.where((id) => id != h.data.map.order.first));
      h.progress.markZonesNew(h.continent.rules.openZones);
      problems.addAll(await scanContinent(tester, h, 'cœur terminé'));
      h.progress.dispose();
    }

    // 3. Tout ouvert, flèche « ICI » dans chacune des 8 régions tour à tour :
    //    continent, puis gros plan de la région.
    final order = _data().map.order;
    for (final regionId in order) {
      final h = _Harness();
      h.progress.setOpenAll(true);
      h.completeRegion(regionId == order.first ? order[1] : order.first);
      final first = h.data.map.zonesOf(regionId).where((z) => h.data.riddlesOf(z.id).isNotEmpty).first;
      h.progress.setLastZone(first.id);
      h.progress.markZonesNew(h.data.map.zonesOf(regionId).map((z) => z.id).take(3));
      final rec = h.continent.rules.recommendedZone(lastZoneId: first.id);
      expect(rec?.regionId, regionId, reason: 'flèche ICI attendue dans la région $regionId');
      problems.addAll(await scanContinent(tester, h, 'ICI en région $regionId'));
      problems.addAll(await scanRegion(tester, h, regionId, 'ICI en région $regionId'));
      h.progress.dispose();
    }

    for (final p in problems) {
      debugPrint(p);
    }
    expect(problems, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 8)));
}

/// Bulles d'aide du premier lancement : la bulle ne cache jamais le repère
/// qu'elle montre (halo de 62 dp autour du point).
Future<List<String>> _scanCoach(WidgetTester tester) async {
  final h = _Harness();
  h.progress.coachDone = false;
  await tester.pumpWidget(h.app(const ContinentHome()));
  for (var i = 0; i < 60 && find.byType(CoachOverlay).evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  }
  expect(find.byType(CoachOverlay), findsOneWidget);
  final problems = <String>[];
  var shown = 0;
  while (find.byType(CoachOverlay).evaluate().isNotEmpty && shown < 6) {
    await _settle(tester, frames: 2);
    final overlay = find.byType(CoachOverlay);
    final step = tester.widget<CoachOverlay>(overlay).step;
    final size = tester.getSize(overlay);
    final bubble = tester.getRect(find.ancestor(of: find.text(step.text), matching: find.byType(Container)).first);
    final p = step.pointAt;
    if (p != null) {
      // Le halo (rayon 62 dp) autour du point montré reste hors de la bulle.
      final c = Offset(p.dx * size.width, p.dy * size.height);
      final nearest = Offset(c.dx.clamp(bubble.left, bubble.right), c.dy.clamp(bubble.top, bubble.bottom));
      if ((nearest - c).distance < 62) problems.add('bulle ${shown + 1} : elle cache le point montré ($c, $bubble)');
    }
    shown++;
    await tester.tapAt(Offset(size.width / 2, 12)); // bulle suivante
    await tester.pump();
  }
  // Trois bulles avec le bandeau de l'énigme du jour ; ce banc n'en a pas (pas d'état fourni) : deux.
  expect(shown, 2);
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1)); // sauvegarde différée
  h.progress.dispose();
  return problems;
}

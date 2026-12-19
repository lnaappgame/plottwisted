// 2.2.0 : « L'Île Prime Time », de jour ou de soir selon l'heure du téléphone
// (décision de Damien du 18/12/2026). Jour de 7 h à 19 h, fondu de 19 h à
// 20 h, soir de 20 h à 6 h, fondu de 6 h à 7 h.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/logic/island_light.dart';
import 'package:cine_devinette/continent/ui/common.dart';
import 'package:cine_devinette/continent/ui/map_layers.dart';
import 'package:cine_devinette/continent/ui/map_view.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';

DateTime _at(int h, [int m = 0, int s = 0]) => DateTime(2026, 12, 19, h, m, s);

Future<ui.Image> _solid(Color c) {
  final rec = ui.PictureRecorder();
  Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 8, 8), Paint()..color = c);
  return rec.endRecording().toImage(8, 8);
}

void main() {
  group('IslandLight.duskAt (part du soir, de 0 à 1)', () {
    test('plein jour de 7 h à 19 h', () {
      for (final t in [_at(7), _at(7, 1), _at(12), _at(18, 59), _at(19)]) {
        expect(IslandLight.duskAt(t), 0, reason: '$t');
      }
    });

    test('plein soir de 20 h à 6 h, minuit compris', () {
      for (final t in [_at(20), _at(20, 1), _at(23, 59, 59), _at(0), _at(3), _at(5, 59), _at(6)]) {
        expect(IslandLight.duskAt(t), 1, reason: '$t');
      }
    });

    test('les lumières montent en ligne droite de 19 h à 20 h', () {
      expect(IslandLight.duskAt(_at(19, 15)), closeTo(0.25, 1e-9));
      expect(IslandLight.duskAt(_at(19, 30)), closeTo(0.5, 1e-9));
      expect(IslandLight.duskAt(_at(19, 45)), closeTo(0.75, 1e-9));
      expect(IslandLight.duskAt(_at(19, 59, 59)), closeTo(1, 0.001));
      expect(IslandLight.duskAt(_at(19, 0, 1)), closeTo(0, 0.001));
    });

    test('le soir s\'efface en ligne droite de 6 h à 7 h', () {
      expect(IslandLight.duskAt(_at(6, 15)), closeTo(0.75, 1e-9));
      expect(IslandLight.duskAt(_at(6, 30)), closeTo(0.5, 1e-9));
      expect(IslandLight.duskAt(_at(6, 45)), closeTo(0.25, 1e-9));
      expect(IslandLight.duskAt(_at(6, 59, 59)), closeTo(0, 0.001));
    });

    test('toujours entre 0 et 1, sans saut d\'une minute à l\'autre', () {
      var previous = IslandLight.duskAt(_at(0));
      for (var m = 1; m < 24 * 60; m++) {
        final v = IslandLight.duskAt(_at(m ~/ 60, m % 60));
        expect(v, inInclusiveRange(0, 1), reason: 'minute $m');
        expect((v - previous).abs(), lessThanOrEqualTo(1 / 60 + 1e-9), reason: 'minute $m');
        previous = v;
      }
      // … et de 23 h 59 à minuit non plus.
      expect(IslandLight.duskAt(_at(23, 59)), IslandLight.duskAt(_at(0)));
    });
  });

  group('« Les lumières s\'allument dans… »', () {
    test('temps restant avant 20 h ; rien quand elles sont allumées (20 h à 6 h)', () {
      expect(IslandLight.untilLightsOn(_at(18)), const Duration(hours: 2));
      expect(IslandLight.untilLightsOn(_at(19, 35)), const Duration(minutes: 25));
      expect(IslandLight.untilLightsOn(_at(6)), const Duration(hours: 14));
      expect(IslandLight.untilLightsOn(_at(20)), isNull);
      expect(IslandLight.untilLightsOn(_at(23, 30)), isNull);
      expect(IslandLight.untilLightsOn(_at(5, 59)), isNull);
      expect(IslandLight.lightsOn(_at(20)), isTrue);
      expect(IslandLight.lightsOn(_at(19, 59)), isFalse);
      expect(IslandLight.lightsOn(_at(6)), isFalse);
    });

    testWidgets('le sous-titre, en français et en anglais', (tester) async {
      Future<String> line(String lang, DateTime now) async {
        late String out;
        await tester.pumpWidget(MaterialApp(
          locale: Locale(lang),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(builder: (context) {
            out = islandLightLine(context, now);
            return const SizedBox();
          }),
        ));
        return out;
      }

      expect(await line('fr', _at(17, 10)), "Les lumières s'allument dans 2 h");
      expect(await line('fr', _at(19, 35)), "Les lumières s'allument dans 25 min");
      expect(await line('fr', _at(19, 59, 40)), "Les lumières s'allument dans 1 min");
      expect(await line('fr', _at(21)), 'Les lumières sont allumées');
      expect(await line('en', _at(17, 10)), 'The lights come on in 2h');
      expect(await line('en', _at(19, 35)), 'The lights come on in 25 min');
      expect(await line('en', _at(2)), 'The lights are on');
    });
  });

  group('heure de test ILE_HEURE_TEST', () {
    final real = DateTime(2026, 12, 19, 14, 20, 33);

    test('sans effet hors de la version interne, même si la valeur est passée', () {
      expect(IslandLight.clock(real, testHour: '21:30', internal: false), real);
      // Ce test tourne sans dart-define : l'heure de l'île est l'heure réelle.
      expect(IslandLight.clock(real), real);
    });

    test('version interne : la même date, à l\'heure demandée', () {
      expect(IslandLight.clock(real, testHour: '21:30', internal: true), DateTime(2026, 12, 19, 21, 30));
      expect(IslandLight.clock(real, testHour: '6', internal: true), DateTime(2026, 12, 19, 6));
      expect(IslandLight.clock(real, testHour: ' 19:45 ', internal: true), DateTime(2026, 12, 19, 19, 45));
    });

    test('valeur vide ou illisible : l\'heure réelle', () {
      for (final v in ['', '  ', 'soir', '25', '12:75', '-1', '20:xx']) {
        expect(IslandLight.clock(real, testHour: v, internal: true), real, reason: '« $v »');
      }
    });
  });

  group('région à deux lumières', () {
    Map<String, dynamic> regionJson({bool? soir}) => {
          'id': 11,
          'nom': "L'Île Prime Time",
          'couleur': [200, 150, 60],
          'x': 800,
          'y': 800,
          'ex': 800.0,
          'ey': 700.0,
          'v': <int>[],
          'zones': <int>[],
          'cadre': [700, 600, 896, 800],
          if (soir != null) 'soir': soir,
        };

    test('map.json : « soir » donne une toile du soir au gros plan, sinon rien', () {
      final island = MapRegion.fromJson(regionJson(soir: true));
      expect(island.dusk, isTrue);
      final layers = MapLayers.regionOf(island);
      expect(layers.imageAsset, 'assets/continent/r11.webp');
      expect(layers.duskAsset, 'assets/continent/r11_soir.webp');
      expect(layers.maskAsset, 'assets/continent/r11_ids.png');

      for (final r in [MapRegion.fromJson(regionJson()), MapRegion.fromJson(regionJson(soir: false))]) {
        expect(r.dusk, isFalse);
        expect(MapLayers.regionOf(r).duskAsset, isNull);
      }
    });

    test('la carte du jeu : chaque région « soir » a bien sa toile du soir dans les fichiers', () {
      final map = ContinentMap.parse(File('assets/continent/map.json').readAsStringSync());
      for (final r in map.regions.where((r) => r.dusk)) {
        expect(r.frame, isNotNull, reason: r.nom);
        expect(File(MapAssets.regionDuskImage(r.id)).existsSync(), isTrue, reason: MapAssets.regionDuskImage(r.id));
        expect(File(MapAssets.regionImage(r.id)).existsSync(), isTrue, reason: MapAssets.regionImage(r.id));
      }
      // Les régions du continent (0 à 10) n'ont qu'une lumière.
      final raw = jsonDecode(File('assets/continent/map.json').readAsStringSync()) as Map<String, dynamic>;
      for (final r in (raw['regions'] as List).cast<Map<String, dynamic>>().where((r) => (r['id'] as num) <= 10)) {
        expect(r['soir'], isNot(true), reason: '${r['nom']}');
      }
    });

    testWidgets('tant que la toile du soir n\'est pas chargée, le gros plan reste en jour', (tester) async {
      await tester.runAsync(() async {
        final layers = MapLayers.regionOf(MapRegion.fromJson(regionJson(soir: true)))..image = await _solid(Colors.red);
        expect(layers.layer(duskOpacity: 0.7)!.dusk, isNull);
        expect(layers.layer(duskOpacity: 0.7)!.duskOpacity, 0);
        layers.dusk = await _solid(Colors.blue);
        expect(layers.layer(duskOpacity: 0.7)!.dusk, isNotNull);
        expect(layers.layer(duskOpacity: 0.7)!.duskOpacity, 0.7);
        expect(layers.layer(duskOpacity: 7)!.duskOpacity, 1);
        // En plein jour, la toile du soir n'est pas peinte du tout.
        expect(layers.layer()!.dusk, isNull);
        expect(layers.layer() == layers.layer(), isTrue);
        expect(layers.layer(duskOpacity: 0.2) == layers.layer(duskOpacity: 0.3), isFalse);
      });
    });

    testWidgets('fondu peint : jour (rouge), moitié (violet), soir (bleu)', (tester) async {
      late ui.Image day, dusk;
      await tester.runAsync(() async {
        day = await _solid(const Color(0xFFFF0000));
        dusk = await _solid(const Color(0xFF0000FF));
      });
      final key = GlobalKey();

      Future<Color> center(double opacity) async {
        await tester.pumpWidget(MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 200,
                height: 200,
                child: MapView(
                  contentSize: const Size(100, 100),
                  tiltDeg: 0,
                  layers: [
                    MapLayer(
                        image: day, rect: const Rect.fromLTWH(0, 0, 100, 100), dusk: dusk, duskOpacity: opacity),
                  ],
                  onTap: (_) {},
                ),
              ),
            ),
          ),
        ));
        await tester.pump();
        late Color out;
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage();
          final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          final i = ((img.height ~/ 2) * img.width + img.width ~/ 2) * 4;
          out = Color.fromARGB(data.getUint8(i + 3), data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
        });
        return out;
      }

      int r(Color c) => (c.r * 255).round();
      int b(Color c) => (c.b * 255).round();

      final atDay = await center(0);
      expect([r(atDay), b(atDay)], [255, 0]);
      final half = await center(0.5);
      expect(r(half), closeTo(128, 3));
      expect(b(half), closeTo(128, 3));
      final atNight = await center(1);
      expect([r(atNight), b(atNight)], [0, 255]);
    });
  });
}

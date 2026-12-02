import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/continent/ui/map_tap.dart';
import 'package:cine_devinette/continent/ui/map_view.dart';

/// Entrées de la carte sur ordinateur et au doigt (retours de Damien sur la
/// version web, 02/12/2026) : clic un peu tremblé accepté (île de la Bobine),
/// glissement et pincement jamais pris pour un toucher, molette et pincement
/// du pavé tactile qui zooment, noms montrés selon le niveau de zoom.
void main() {
  late ui.Image image;
  setUpAll(() async {
    image = await createTestImage(width: 64, height: 64);
  });

  Future<
      ({
        List<Offset> mapTaps,
        List<String> markerTaps,
        MapViewController controller,
      })> pumpMap(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final mapTaps = <Offset>[];
    final markerTaps = <String>[];
    final controller = MapViewController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MapView(
          contentSize: const Size(1000, 1000),
          layers: [MapLayer(image: image, rect: const Rect.fromLTWH(0, 0, 1000, 1000))],
          controller: controller,
          zoomButtons: true,
          zoomSteps: const [1.2, 1.85],
          onTap: mapTaps.add,
          markers: [
            MapMarker(
              key: const ValueKey('ile'),
              at: const Offset(500, 500),
              child: MapTap(
                onTap: () => markerTaps.add('ile'),
                child: const SizedBox(key: ValueKey('ile-boite'), width: 60, height: 56),
              ),
            ),
            const MapMarker(
              key: ValueKey('nom'),
              at: Offset(300, 300),
              minLevel: 1,
              child: Text('Nom de région'),
            ),
          ],
        ),
      ),
    ));
    await tester.pump();
    return (mapTaps: mapTaps, markerTaps: markerTaps, controller: controller);
  }

  Future<void> mouseClick(WidgetTester tester, Offset at, {Offset move = Offset.zero}) async {
    final g = await tester.startGesture(at, kind: PointerDeviceKind.mouse, buttons: kPrimaryMouseButton);
    if (move != Offset.zero) {
      await g.moveBy(move / 2);
      await g.moveBy(move / 2);
    }
    await g.up();
    await tester.pump();
  }

  testWidgets('clic de souris tremblé (6 px) sur une île : compté une fois, pas par la carte', (tester) async {
    final m = await pumpMap(tester);
    final center = tester.getCenter(find.byKey(const ValueKey('ile-boite')));
    await mouseClick(tester, center, move: const Offset(6, 3));
    expect(m.markerTaps, ['ile']);
    expect(m.mapTaps, isEmpty);
    // Sans mouvement non plus, une seule fois.
    await mouseClick(tester, center);
    expect(m.markerTaps, ['ile', 'ile']);
    expect(m.mapTaps, isEmpty);
  });

  testWidgets('clic tremblé sur la carte : le toucher de la carte, au point du clic', (tester) async {
    final m = await pumpMap(tester);
    await mouseClick(tester, const Offset(150, 450), move: const Offset(5, -4));
    expect(m.mapTaps, hasLength(1));
    expect(m.markerTaps, isEmpty);
  });

  testWidgets('glissement : jamais un toucher (souris ni doigt)', (tester) async {
    final m = await pumpMap(tester);
    final center = tester.getCenter(find.byKey(const ValueKey('ile-boite')));
    await mouseClick(tester, center, move: const Offset(40, 0));
    await tester.drag(find.byKey(const ValueKey('ile-boite')), const Offset(0, 60));
    await tester.pump();
    expect(m.markerTaps, isEmpty);
    expect(m.mapTaps, isEmpty);
  });

  testWidgets('pincement à deux doigts commencé sur une île : pas de toucher', (tester) async {
    final m = await pumpMap(tester);
    final center = tester.getCenter(find.byKey(const ValueKey('ile-boite')));
    final a = await tester.startGesture(center);
    final b = await tester.startGesture(center + const Offset(150, 60));
    await b.moveBy(const Offset(60, 30));
    await tester.pump();
    await b.up();
    await a.up();
    await tester.pump();
    expect(m.markerTaps, isEmpty);
    expect(m.mapTaps, isEmpty);
  });

  testWidgets('molette : zoom centré sur le curseur ; noms montrés en zoomant', (tester) async {
    final m = await pumpMap(tester);
    expect(find.text('Nom de région'), findsNothing); // vue d'ensemble
    const cursor = Offset(200, 200);
    final before = m.controller.screenOf(const Offset(500, 500))!;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    for (var i = 0; i < 3; i++) {
      await tester.sendEventToBinding(pointer.hover(cursor));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -100))); // molette vers l'avant
      await tester.pump();
    }
    final after = m.controller.screenOf(const Offset(500, 500))!;
    // Zoom avant : le point s'éloigne du curseur.
    expect((after - cursor).distance, greaterThan((before - cursor).distance * 1.5));
    expect(find.text('Nom de région'), findsOneWidget);
    // Molette vers l'arrière : retour à la vue d'ensemble.
    for (var i = 0; i < 6; i++) {
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
      await tester.pump();
    }
    expect(find.text('Nom de région'), findsNothing);
    await tester.pump(const Duration(milliseconds: 300)); // fin de la molette signalée
  });

  testWidgets('pincement du pavé tactile (navigateur : Ctrl + molette) : zoom', (tester) async {
    final m = await pumpMap(tester);
    final before = m.controller.screenOf(const Offset(500, 500))!;
    const at = Offset(400, 300);
    await tester.sendEventToBinding(const PointerScaleEvent(position: at, kind: PointerDeviceKind.trackpad, scale: 1.6));
    await tester.pump();
    expect(find.text('Nom de région'), findsOneWidget);
    // Glissement à deux doigts sur le pavé tactile : déplace la carte.
    final zoomed = m.controller.screenOf(const Offset(500, 500))!;
    await tester.sendEventToBinding(
        const PointerScrollEvent(position: at, kind: PointerDeviceKind.trackpad, scrollDelta: Offset(0, 80)));
    await tester.pump();
    final moved = m.controller.screenOf(const Offset(500, 500))!;
    expect((moved - zoomed).distance, greaterThan(20));
    expect(before, isNot(zoomed));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('flèche de bord d\'une île que la carte ne peut pas amener à l\'écran : ouvre l\'île', (tester) async {
    // Écran de PC (île de l'Énigme, 02/12) : la carte tient entière, elle ne
    // glisse plus ; l'île est sous la barre du bas, montrée par sa flèche.
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    final controller = MapViewController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MapView(
          contentSize: const Size(1000, 1000),
          layers: [MapLayer(image: image, rect: const Rect.fromLTWH(0, 0, 1000, 1000))],
          controller: controller,
          bottomInset: 120,
          onTap: (_) {},
          markers: [
            MapMarker(
              key: const ValueKey('ile-bas'),
              at: const Offset(500, 990),
              keepOnScreen: true,
              edgeHint: const EdgeHint(symbol: '?'),
              onEdgeTap: () => opened.add('ile-bas'),
              child: const SizedBox(width: 60, height: 56),
            ),
            const MapMarker(
              key: ValueKey('sans-action'),
              at: Offset(980, 990),
              keepOnScreen: true,
              edgeHint: EdgeHint(symbol: '!'),
              child: SizedBox(width: 60, height: 56),
            ),
          ],
        ),
      ),
    ));
    await tester.pump();
    final edge = find.byKey(const ValueKey('edge:ile-bas'));
    expect(edge, findsOneWidget);
    final before = controller.screenOf(const Offset(500, 990));
    await mouseClick(tester, tester.getCenter(edge), move: const Offset(3, 2));
    await tester.pump(const Duration(milliseconds: 600));
    expect(opened, ['ile-bas']);
    expect(controller.screenOf(const Offset(500, 990)), before); // la carte n'a pas bougé
    // Sans action : la flèche essaie seulement de faire glisser la carte.
    await mouseClick(tester, tester.getCenter(find.byKey(const ValueKey('edge:sans-action'))));
    await tester.pump(const Duration(milliseconds: 600));
    expect(opened, ['ile-bas']);
  });

  testWidgets('flèche de bord quand la carte peut glisser : elle glisse, sans ouvrir l\'île', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    final controller = MapViewController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MapView(
          contentSize: const Size(1000, 1000),
          layers: [MapLayer(image: image, rect: const Rect.fromLTWH(0, 0, 1000, 1000))],
          controller: controller,
          zoomButtons: true,
          onTap: (_) {},
          markers: [
            MapMarker(
              key: const ValueKey('ile'),
              at: const Offset(950, 500),
              keepOnScreen: true,
              edgeHint: const EdgeHint(symbol: '?'),
              onEdgeTap: () => opened.add('ile'),
              child: const SizedBox(width: 60, height: 56),
            ),
          ],
        ),
      ),
    ));
    await tester.pump();
    // Zoom avant : l'île sort du champ à droite.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('zoomIn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    final edge = find.byKey(const ValueKey('edge:ile'));
    expect(edge, findsOneWidget);
    await tester.tap(edge);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(opened, isEmpty);
    expect(find.byKey(const ValueKey('edge:ile')), findsNothing); // l'île est à l'écran
  });

  testWidgets('boutons + et − : clic tremblé compté', (tester) async {
    final m = await pumpMap(tester);
    final before = m.controller.screenOf(const Offset(300, 300))!;
    await mouseClick(tester, tester.getCenter(find.byKey(const ValueKey('zoomIn'))), move: const Offset(4, 4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(m.controller.screenOf(const Offset(300, 300)), isNot(before));
    expect(find.text('Nom de région'), findsOneWidget);
    expect(m.mapTaps, isEmpty);
  });
}

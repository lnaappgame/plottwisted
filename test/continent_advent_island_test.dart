// L'Avent (1.0.16) sur la carte du Continent : l'île « Archipel des
// événements » l'ouvre pendant sa période, avec une pastille quand des cases
// attendent ; hors période, elle reste « Bientôt ».
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/ui/islands.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _archipel = MapIsland(
  id: 'evenements',
  nom: 'Archipel des événements',
  nomUs: 'Events Archipelago',
  symbol: '🎉',
  at: Offset(0.9, 0.745),
  color1: Color(0xFF5B3A8C),
  color2: Color(0xFF1B1033),
);

Future<IslandStatus> _statusAt(WidgetTester tester, DateTime day) async {
  final save = SaveService();
  final settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false;
  final game = GameState(adService: NoAdService(), saveService: save, settings: settings)..clock = () => day;
  late IslandStatus status;
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: game),
    ],
    child: MaterialApp(
      home: Builder(builder: (context) {
        status = islandStatus(context, _archipel);
        return const SizedBox();
      }),
    ),
  ));
  return status;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('hors période : « Bientôt », fermée', (tester) async {
    final s = await _statusAt(tester, DateTime(2026, 11, 30, 12));
    expect(s.locked, isTrue);
    expect(s.actionable, isFalse);
  });

  testWidgets('le 5 décembre : ouverte, pastille, cases à ouvrir', (tester) async {
    final s = await _statusAt(tester, DateTime(2026, 12, 5, 12));
    expect(s.locked, isFalse);
    expect(s.actionable, isTrue);
    expect(s.subtitle, contains('5')); // cases 1 à 5 à ouvrir
  });

  testWidgets('le 2 janvier : encore ouverte (rattrapage jusqu\'au 3)', (tester) async {
    final s = await _statusAt(tester, DateTime(2027, 1, 2, 12));
    expect(s.locked, isFalse);
  });
}

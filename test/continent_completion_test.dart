// Garde-fou du suivi « combien de joueurs ont tout fini » (demande de Damien, 17/12/2026).
//
// En v1, all_content_completed partait à la fin du dernier monde. La carte (2.0.0) joue les énigmes une par une, sans
// passer par cette fin de monde : l'événement n'est plus jamais parti en 2.0.0 et 2.1.0, sans que rien ne le signale.
// Ce test doit rester vert à chaque version : il casse si la fin des énigmes principales ou de la carte n'est plus
// détectée, si elle part plusieurs fois, ou si l'écran qui envoie les mesures ne l'envoie plus.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/services/analytics_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ContinentData data;
  setUpAll(() async => data = await ContinentData.load(rootBundle));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final locale in ['fr', 'en']) {
    test('parcours complet en $locale : « énigmes principales finies » puis « carte finie », une seule fois chacun', () {
      final progress = MapProgress()..coachDone = true;
      final game = ContinentGame(progress, data: data)..locale = locale;
      final mainRiddles = game.rules.mainRiddleCount;
      expect(game.rules.mainZoneCount, greaterThanOrEqualTo(70), reason: 'zones écrites de la carte');
      if (locale == 'fr') expect(mainRiddles, greaterThanOrEqualTo(350), reason: 'les 350 énigmes principales');
      var mainDone = 0, mapDone = 0, played = 0;
      int? mainAt, mapAt;
      for (;;) {
        final z = game.rules.recommendedZone(lastZoneId: progress.lastZoneId);
        if (z == null) break;
        for (final r in data.riddlesOf(z.id)) {
          if (progress.statusOf(r.key) == RiddleStatus.found) continue;
          final wasMain = game.rules.mainRiddlesComplete;
          final effect = game.record(z, r, RiddleStatus.found);
          played++;
          if (effect.mainRiddlesCompleted) {
            mainDone++;
            mainAt = played;
            expect(wasMain, isFalse);
            expect(game.rules.mainRiddlesComplete, isTrue);
            expect(z.isWritten, isTrue, reason: 'seule une énigme écrite peut finir les énigmes principales');
          } else {
            expect(game.rules.mainRiddlesComplete, wasMain, reason: 'passage à « tout fini » sans signal');
          }
          if (effect.mapCompleted) {
            mapDone++;
            mapAt = played;
          }
        }
        expect(played, lessThan(2000), reason: 'le parcours tourne en rond');
      }
      expect(mainDone, 1, reason: 'fin des énigmes principales : un seul signal');
      expect(mapDone, 1, reason: 'fin de la carte : un seul signal');
      expect(game.rules.mapComplete, isTrue);
      expect(mapAt, played, reason: 'la carte finit avec la dernière énigme jouée');
      expect(mainAt, lessThanOrEqualTo(mapAt!));
      // ignore: avoid_print
      print('$locale : $mainRiddles énigmes principales (${game.rules.mainZoneCount} zones), finies à la '
          '$mainAt-e énigme jouée ; carte finie à la $mapAt-e');
    });
  }

  test('progression reprise de la v1, déjà complète : aucun signal à la première énigme jouée ensuite', () {
    final progress = MapProgress()..coachDone = true;
    final game = ContinentGame(progress, data: data)..locale = 'fr';
    // Toutes les énigmes écrites trouvées d'avance, comme après la reprise d'une partie v1 finie.
    for (final z in data.map.zones.where((z) => z.isWritten)) {
      for (final r in data.riddlesOf(z.id)) {
        progress.setStatus(r.key, RiddleStatus.found);
      }
    }
    expect(game.rules.mainRiddlesComplete, isTrue);
    final other = data.map.zones.firstWhere((z) => !z.isWritten && game.rules.riddleCount(z.id) > 0);
    final effect = game.record(other, data.riddlesOf(other.id).first, RiddleStatus.found);
    expect(effect.mainRiddlesCompleted, isFalse);
  });

  test('l\'événement garde son nom GA4 et l\'écran des énigmes l\'envoie', () {
    // Même nom qu'en v1 : la ligne « all_content_completed » de GA4 compte les joueurs v1 et v2.
    expect(AnalyticsService.mainRiddlesCompletedEvent, 'all_content_completed');
    expect(AnalyticsService.mapCompletedEvent, 'map_completed');
    // Taille du contenu en texte (dimension GA4 lisible ; un nombre y donnerait « (not set) »).
    expect(AnalyticsService.asDimensions({'riddles': 350})['riddles'], '350');
    final runner = File('lib/continent/ui/riddle_runner.dart').readAsStringSync();
    expect(runner, contains('effect.mainRiddlesCompleted'));
    expect(runner, contains('logMainRiddlesCompleted('));
    expect(runner, contains('effect.mapCompleted'));
    expect(runner, contains('logMapCompleted('));
  });
}

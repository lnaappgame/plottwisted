// Simulateur de parcours complet (étape E du plan 1B, nuit du 13 au 14/12) : un joueur qui suit toujours la zone
// conseillée (le bouton « Continuer ») et trouve tout conquiert la carte entière, en français comme en anglais.
// Aucune zone jouable ni région ne reste fermée ; chaque région s'ouvre au plus tard à son seuil d'étoiles, et les
// régions s'ouvrent dans l'ordre de map.json. Le test imprime l'étoile à laquelle chaque région s'ouvre et la
// longueur du parcours, pour régler les seuils (notes/refonte-pt2/CHOIX-PAR-DEFAUT.md).

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ContinentData data;
  setUpAll(() async => data = await ContinentData.load(rootBundle));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final locale in ['fr', 'en']) {
    test('parcours complet en $locale : toute la carte se conquiert en suivant « Continuer »', () {
      final progress = MapProgress()..coachDone = true;
      final game = ContinentGame(progress, data: data)..locale = locale;
      final openedAt = <int, int>{}; // région → ★ du joueur à son ouverture
      // Région → ★ encore à prendre dans les régions déjà ouvertes au moment où elle s'ouvre : la marge du joueur.
      final slackAt = <int, int>{};
      void noteOpened() {
        for (final id in game.rules.openRegions) {
          if (openedAt.containsKey(id)) continue;
          openedAt[id] = game.rules.stars;
          slackAt[id] = [
                for (final o in openedAt.keys)
                  if (o != id) game.rules.regionTotalStars(o) - game.rules.regionStars(o)
              ].fold(0, (a, b) => a + b);
        }
      }

      noteOpened();
      final kinds = <String, int>{};
      var zones = 0;
      for (;;) {
        final z = game.rules.recommendedZone(lastZoneId: progress.lastZoneId);
        if (z == null) break;
        expect(game.rules.conquered.contains(z.id), isFalse, reason: 'zone ${z.id} conseillée alors que conquise');
        for (final r in data.riddlesOf(z.id)) {
          if (progress.statusOf(r.key) == RiddleStatus.found) continue;
          game.record(z, r, RiddleStatus.found);
          noteOpened();
        }
        expect(game.rules.conquered.contains(z.id), isTrue, reason: 'zone ${z.id} pas conquise après toutes ses énigmes');
        kinds.update(z.kind.name, (n) => n + 1, ifAbsent: () => 1);
        zones++;
        expect(zones, lessThan(500), reason: 'le parcours tourne en rond');
      }

      // Toute zone jouable dans cette langue est conquise : aucune impasse.
      final playable = [
        for (final z in data.map.playableZones)
          if (game.rules.riddleCount(z.id) > 0) z.id
      ];
      final left = playable.where((id) => !game.rules.conquered.contains(id)).toList();
      expect(left, isEmpty, reason: 'zones jamais conseillées ni conquises en $locale');
      expect(game.rules.stars, game.rules.totalStars, reason: 'toutes les ★ gagnées');

      // Chaque région hors réserve s'ouvre, au plus tard à son seuil, dans l'ordre de map.json.
      var previous = -1;
      final lines = <String>[];
      for (final id in data.map.order) {
        final region = data.map.regionById[id]!;
        if (region.reserve) continue;
        expect(openedAt.containsKey(id), isTrue, reason: 'région ${region.nom} jamais ouverte');
        final threshold = data.map.thresholdFor(id) ?? 0;
        expect(openedAt[id]!, lessThanOrEqualTo(threshold), reason: '${region.nom} ouverte après son seuil');
        expect(openedAt[id]!, greaterThanOrEqualTo(previous), reason: '${region.nom} ouverte avant la précédente');
        previous = openedAt[id]!;
        lines.add('${region.nameFor(locale)} : ouverte à ${openedAt[id]} ★ (seuil $threshold, '
            '${game.rules.regionTotalStars(id)} ★ dans la région, marge ${slackAt[id]} ★)');
      }
      // ignore: avoid_print
      print('Parcours $locale : $zones zones (${kinds.entries.map((e) => '${e.value} ${e.key}').join(', ')}), '
          '${game.rules.totalStars} ★\n  ${lines.join('\n  ')}');
      progress.dispose();
    });
  }
}

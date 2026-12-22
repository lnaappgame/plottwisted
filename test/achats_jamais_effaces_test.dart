// Décisions de PT prime du 22/12 : un achat n'est jamais effacé.
// - La remise à zéro n'efface que la progression : le stock de jokers est gardé (il peut venir d'un achat).
// - La restauration d'un compte Google garde, pour chaque joker, le plus grand des deux stocks.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('remise à zéro : la progression repart de zéro, les jokers et le « sans pub » restent', () async {
    final save = SaveService();
    final ads = NoAdService()
      ..isAdFree = true
      ..adFreeUntil = DateTime.now().add(const Duration(days: 5));
    final game = GameState(adService: ads, saveService: save, settings: AppSettings(saveService: save));
    addTearDown(game.dispose);
    game.grantJokers(reveal: 6, eliminate: 6, actor: 6, character: 6, hint: 6, redJoker: 3, skip: 1);
    game.enterWorld(3);
    await game.resetProgress();
    await game.flushSave();

    expect(game.worldIndex, 0);
    expect(game.currentLevelNumber, 1);
    expect((game.revealCount, game.eliminateCount, game.actorCount, game.characterCount, game.hintCount),
        (6, 6, 6, 6, 6));
    expect((game.redJokerCount, game.skipJokerCount), (3, 1));
    expect(ads.isAdFree, isTrue);
    expect(ads.adFreeUntil, isNotNull);
    // Et c'est bien ce qui est écrit sur le disque.
    final disk = (await save.load())!;
    expect((disk['revealCount'], disk['redJokerCount'], disk['skipJokerCount']), (6, 3, 1));
  });

  test('restauration : chaque joker garde le plus grand des deux stocks, le reste vient de la copie', () async {
    SharedPreferences.setMockInitialValues({
      'cine_devinette_save_v1': jsonEncode({'worldIndex': 1, 'revealCount': 9, 'redJokerCount': 3, 'hintCount': 0}),
    });
    await SaveService().writeAllFromBackup({
      'save': {'worldIndex': 7, 'revealCount': 2, 'redJokerCount': 5, 'hintCount': 4, 'actorCount': 1},
    });
    final disk = (await SaveService().load())!;
    expect(disk['worldIndex'], 7, reason: 'la progression vient de la copie');
    expect((disk['revealCount'], disk['redJokerCount'], disk['hintCount'], disk['actorCount']), (9, 5, 4, 1));
  });

  test('restauration sur un téléphone neuf, ou valeurs abîmées : jamais d\'erreur', () {
    expect(SaveService.mergeJokerStocks(null, {'revealCount': 2}), {'revealCount': 2});
    expect(SaveService.mergeJokerStocks({'revealCount': 'x', 'hintCount': 3}, {'revealCount': 2, 'hintCount': 'y'}),
        {'revealCount': 2, 'hintCount': 3});
  });
}

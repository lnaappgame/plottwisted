// Version web de test (WEB_TEST, Projet 1B) : texte de l'avis envoyé à Damien,
// carte d'un ancien joueur (fausse partie v1 de 122 énigmes).
import 'dart:io';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/web_test_panel.dart';
import 'package:cine_devinette/continent/v1_reprise.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('texte de l\'avis : les réponses, le mot libre et le prénom, sans rien d\'autre', () {
    final text = webTestFeedbackText(answers: ['Oui', null, 'La nouvelle'], comment: '  super carte ', name: 'Thierry');
    expect(text, startsWith('Plot Twist(ed), version de test : mon avis (Thierry)'));
    expect(text, contains('1. ${kWebTestQuestions[0].question} Oui'));
    expect(text, contains('2. ${kWebTestQuestions[1].question} —'));
    expect(text, contains('3. ${kWebTestQuestions[2].question} La nouvelle'));
    expect(text, endsWith('4. Un mot : super carte'));
    expect(webTestFeedbackText(answers: [null, null, null], comment: '', name: ''), isNot(contains('Un mot')));
  });

  test('carte d\'un ancien joueur : 122 énigmes v1 reprises par la vraie reprise', () async {
    final save = SaveService();
    final settings = AppSettings(saveService: save)
      ..sfxOn = false
      ..vibrationsOn = false;
    final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
    final data = ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
    );
    final progress = MapProgress();
    await runV1Reprise(game: game, progress: progress, data: data); // nouveau joueur : rien
    await game.webTestSetV1Progress();
    await progress.reset();
    progress.webTestAllowV1Migration();
    final report = await runV1Reprise(game: game, progress: progress, data: data);
    expect(report!.solved, 122);
    expect(report.stars, 122);
    expect(progress.v1WelcomePending, isTrue);
  });
}

// Textes du « premier quart d'heure » (2.2.0) : fin du tutoriel, Storyboard, révélation, bulles, invitation.
// Lus dans les fichiers .arb eux-mêmes (le test ne dépend pas des fichiers générés).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('fin du tutoriel : le Continent s\'ouvre, une énigme du jour par jour', () {
    expect(_arb('fr')['onboardDone'],
        "Tutoriel terminé ! Le Continent du cinéma s'ouvre à toi.\n\nChaque jour, une nouvelle énigme du jour t'y attend.");
    expect(_arb('en')['onboardDone'],
        'Tutorial complete! The Continent of Cinema is now open to you.\n\nEvery day, a new daily riddle awaits you there.');
  });
}

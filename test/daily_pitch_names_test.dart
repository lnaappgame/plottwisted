// Le pitch de l'énigme du jour n'a jamais de nom vide : même filet que dans le jeu (nom vide dans la langue du
// joueur -> le nom de l'acteur, en bleu). Parcourt les 270 jours du calendrier, en français et en anglais.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/continent/logic/daily_qcm.dart';
import 'package:cine_devinette/continent/ui/daily_screen.dart';
import 'package:cine_devinette/models/puzzle.dart';
import 'package:cine_devinette/theme/app_theme.dart';

void main() {
  for (final loc in ['fr', 'en']) {
    for (final colorblind in [false, true]) {
      test('270 jours, $loc${colorblind ? ', mode daltonien' : ''} : aucun nom vide dans le pitch', () {
        final colors = AppColors(false, colorblind: colorblind);
        for (var day = 0; day < 270; day++) {
          final p = DailyQcm.forDay(day).puzzle;
          final spans = dailyPitchSpans(p, loc, colors, colorblind: colorblind);
          final names = spans.whereType<TextSpan>().where((s) => s.style?.fontWeight == FontWeight.w800).toList();
          expect(names.length, p.hasP2 ? 2 : 1, reason: 'jour $day (${p.pitchTemplateFor(loc)})');
          for (final n in names) {
            final text = (n.text ?? '').replaceAll(RegExp(r'^\S\s'), '').trim();
            expect(text, isNotEmpty, reason: 'jour $day, $loc : nom vide');
          }
          final plain = TextSpan(children: spans).toPlainText();
          expect(plain.contains('{p'), isFalse, reason: 'jour $day');
        }
      });
    }
  }

  test('un nom vide passe en bleu, avec le nom de l\'acteur', () {
    // premier jour dont un nom est vide en anglais
    for (var day = 0; day < 270; day++) {
      final p = DailyQcm.forDay(day).puzzle;
      for (final (person, c) in [(p.p1, p.p1InitialColor), if (p.hasP2) (p.p2, p.p2InitialColor)]) {
        if (person.displayFor(c, 'en').trim().isNotEmpty) continue;
        final colors = AppColors(false);
        final spans = dailyPitchSpans(p, 'en', colors).whereType<TextSpan>().toList();
        final blue = spans.where((s) => s.style?.color == colors.forNameColor(NameColor.blue) && s.text == person.displayFor(NameColor.blue, 'en'));
        expect(blue, isNotEmpty, reason: 'jour $day');
        expect(person.displayFor(NameColor.blue, 'en').trim(), isNotEmpty);
        return;
      }
    }
    markTestSkipped('plus aucun nom vide dans le contenu : rien à vérifier ici');
  });
}

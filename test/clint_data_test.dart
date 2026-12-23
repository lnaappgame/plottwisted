import 'dart:io';

import 'package:cine_devinette/clint/clint_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final island = ClintIsland.parse(File(kClintAsset).readAsStringSync());

  test('les 40 questions se chargent, dont 12 storyboards', () {
    expect(island.questions.length, 40);
    expect(island.questions.where((q) => q.style == ClintStyle.storyboard).length, 12);
    expect(island.questions.where((q) => q.style == ClintStyle.enigme).length, 12);
    expect({for (final q in island.questions) q.id}.length, 40, reason: 'ids uniques');
    expect(island.tribute.texte, isNotEmpty);
    expect(island.tribute.texteUs, isNotEmpty);
  });

  test('4 choix distincts en FR et en EN, bonne réponse valide et à la même place', () {
    for (final q in island.questions) {
      final fr = q.choicesFor('fr'), en = q.choicesFor('en');
      expect(fr.choices.length, 4, reason: q.id);
      expect(en.choices.length, 4, reason: q.id);
      expect(fr.choices.toSet().length, 4, reason: '${q.id} FR');
      expect(en.choices.toSet().length, 4, reason: '${q.id} EN');
      expect(fr.answer, inInclusiveRange(0, 3), reason: q.id);
      expect(fr.answer, en.answer, reason: q.id);
      expect(q.explanationFor('fr'), isNotEmpty, reason: q.id);
      expect(q.explanationFor('en'), isNotEmpty, reason: q.id);
    }
  });

  test('aucun piège n\'est égal à la réponse ; ordre stable', () {
    for (final q in island.questions) {
      if (q.style == ClintStyle.enigme || q.style == ClintStyle.storyboard) {
        for (final loc in ['fr', 'en']) {
          final film = q.raw[loc == 'en' ? 'filmUs' : 'film'] as String;
          final traps = (q.raw[loc == 'en' ? 'piegesUs' : 'pieges'] as List).cast<String>();
          expect(traps, isNot(contains(film)), reason: '${q.id} $loc');
          expect(q.answerFor(loc), film, reason: q.id);
        }
      }
      expect(q.choicesFor('fr').choices, q.choicesFor('fr').choices);
    }
  });

  test('les storyboards ont leur image et leur légende', () {
    for (final q in island.questions.where((q) => q.style == ClintStyle.storyboard)) {
      expect(q.imageAsset, 'assets/ile_clint/sb_${q.id}.webp');
      expect(q.captionFrames('fr').length, 4, reason: q.id);
    }
  });

  test('chaque style a son corps', () {
    for (final q in island.questions) {
      switch (q.style) {
        case ClintStyle.enigme:
          expect(q.pitchFor('fr'), contains('{p1}'));
          expect(q.p1.real, isNotEmpty);
        case ClintStyle.cv:
          expect(q.linesFor('fr'), isNotEmpty);
        case ClintStyle.casting:
          expect(q.namesFor('fr'), isNotEmpty);
        case ClintStyle.annonce:
          expect(q.adFor('fr'), isNotEmpty);
        case ClintStyle.chiffres:
          expect(q.numbersFor('fr'), isNotEmpty);
        case ClintStyle.storyboard:
          break;
      }
    }
  });
}

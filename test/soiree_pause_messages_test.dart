import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/data/soiree_pause_messages.dart';

void main() {
  test('messages de la pause : assez de choix, FR et EN, répliques sourcées', () {
    final others = kPauseMessages.where((m) => m.audience == PauseAudience.others).toList();
    final mine = kPauseMessages.where((m) => m.audience == PauseAudience.mine).toList();
    expect(others.where((m) => m.family).length, greaterThanOrEqualTo(8));
    expect(mine.where((m) => m.family).length, greaterThanOrEqualTo(2));
    for (final m in kPauseMessages) {
      expect(m.fr.trim(), isNotEmpty);
      expect(m.en.trim(), isNotEmpty, reason: m.fr);
      expect(m.fr.contains('{team}'), m.en.contains('{team}'), reason: '${m.fr} / ${m.en}');
      if (m.isQuote) {
        // Une réplique de film n'est jamais inventée : film, année et source.
        expect(m.film, isNotNull, reason: m.fr);
        expect(m.year, isNotNull, reason: m.fr);
        expect(m.source, isNotNull, reason: m.fr);
        expect(m.credit('fr'), '${m.film} (${m.year})');
      } else {
        expect(m.credit('fr'), isNull);
      }
    }
  });

  test('tirage stable pendant une pause, nom de l\'équipe inséré, filtre Famille', () {
    final a = pickPauseMessage(audience: PauseAudience.others, family: true, seed: 1234);
    expect(pickPauseMessage(audience: PauseAudience.others, family: true, seed: 1234), same(a));
    final team = kPauseMessages.firstWhere((m) => m.fr.contains('{team}'));
    expect(team.text('fr', team: 'Les Bleus'), contains('Les Bleus'));
    expect(team.text('en', team: 'Les Bleus'), contains('Les Bleus'));
    const pool = [
      PauseMessage(fr: 'famille', en: 'family', kind: PauseMessageKind.humour, audience: PauseAudience.mine, family: true),
      PauseMessage(fr: 'amis', en: 'friends', kind: PauseMessageKind.humour, audience: PauseAudience.mine, family: false),
    ];
    for (var seed = 0; seed < 10; seed++) {
      expect(pickPauseMessage(audience: PauseAudience.mine, family: true, seed: seed, pool: pool).fr, 'famille');
    }
    final friends = {
      for (var seed = 0; seed < 10; seed++) pickPauseMessage(audience: PauseAudience.mine, family: false, seed: seed, pool: pool).fr,
    };
    expect(friends, {'famille', 'amis'});
  });
  test('répliques de nanars R-01 à R-15 : film, année, source ; 12 en famille, les 15 entre amis', () {
    final quotes = kPauseMessages.where((m) => m.isQuote).toList();
    expect(quotes, hasLength(15));
    expect(quotes.where((m) => m.family), hasLength(12));
    for (final m in quotes) {
      expect(m.audience, PauseAudience.others, reason: m.fr);
      expect(m.film, isNotEmpty, reason: m.fr);
      expect(m.filmEn, isNotEmpty, reason: m.fr);
      expect(m.year, inInclusiveRange(1970, 2014), reason: m.fr);
      expect(m.source, startsWith('https://www.'), reason: m.fr);
      expect(m.credit('fr'), '${m.film} (${m.year})');
    }
    expect(quotes.map((m) => m.source).where((s) => s!.contains('nanarland')), hasLength(14));
    // Texte exact de Cowork, fautes et lettres étirées comprises.
    final texts = quotes.map((m) => m.fr).toSet();
    expect(texts, contains('Elles-euh m\'inspirééé... elles-euh m\'aimééééééé'));
    expect(texts, contains('Je mets les pieds où je veux, Littlejohn, et c\'est souvent dans la gueule !'));
    // Entre amis : les 15 peuvent sortir ; en famille : jamais R-10, R-14, R-15.
    final shownInFamily = {
      for (var seed = 0; seed < 400; seed++) pickPauseMessage(audience: PauseAudience.others, family: true, seed: seed).fr,
    };
    expect(shownInFamily, isNot(contains('On se croirait au tir aux pigeons !')));
    expect(shownInFamily, isNot(contains('Elles-euh m\'inspirééé... elles-euh m\'aimééééééé')));
    final shownWithFriends = {
      for (var seed = 0; seed < 400; seed++) pickPauseMessage(audience: PauseAudience.others, family: false, seed: seed).fr,
    };
    expect(shownWithFriends, containsAll(texts));
    expect(quotes.firstWhere((m) => m.film == 'Doc Savage arrive').en, 'Mona, you\'re a brick');
  });
}

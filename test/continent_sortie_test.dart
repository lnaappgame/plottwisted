// Sortie 2.0.0 de la carte (04-05/12/2026) : B4, carte anglaise sans les
// mini-zones fun (quiz en français seulement) ; B6, seuils des régions
// franchissables dans chaque langue.
import 'dart:convert';
import 'dart:io';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/fun_quiz.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:flutter_test/flutter_test.dart';

ContinentData _loadData() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
      fun: FunQuiz.parse([
        for (final f in (jsonDecode(File(FunQuiz.indexPath).readAsStringSync()) as Map)['fichiers'] as List)
          File('assets/fun/$f').readAsStringSync()
      ]),
    );

ContinentRules _rules(ContinentData data, String locale, Set<String> found) => ContinentRules(
      map: data.map,
      riddleKeys: data.riddleKeysFor(locale),
      statusOf: (k) => found.contains(k) ? RiddleStatus.found : RiddleStatus.todo,
    );

/// Un joueur qui finit chaque zone ouverte, toujours la plus petite d'abord :
/// étoiles au moment où chaque région s'ouvre (par le seuil), et régions
/// ouvertes à la fin.
({Map<int, int> starsAtOpening, Set<int> opened, int stars, int total}) _playAll(ContinentData data, String locale) {
  final found = <String>{};
  final starsAtOpening = <int, int>{};
  var rules = _rules(data, locale, found);
  while (true) {
    for (final id in rules.openRegions) {
      starsAtOpening.putIfAbsent(id, () => rules.stars);
    }
    final next = rules.openZones.toList()..sort();
    if (next.isEmpty) break;
    found.addAll(data.riddleKeysFor(locale)[next.first]!);
    rules = _rules(data, locale, found);
  }
  return (starsAtOpening: starsAtOpening, opened: rules.openRegions, stars: rules.stars, total: rules.totalStars);
}

void main() {
  late ContinentData data;
  setUpAll(() => data = _loadData());

  group('B4 : carte anglaise sans les mini-zones fun en français seulement', () {
    test('masquées en anglais : Titres absurdes et Anecdotes ; le Bêtisier reste', () {
      final fun = data.map.zones.where((z) => z.isFun).toList();
      expect(fun, isNotEmpty);
      final byKind = <String, List<bool>>{};
      for (final z in fun) {
        expect(data.funHiddenIn(z, 'fr'), isFalse, reason: 'zone ${z.id} masquée en français');
        // Le jour où toutes ses questions existent en anglais, la zone revient d'elle-même.
        final pool = data.funPools[z.id] ?? const [];
        expect(data.funHiddenIn(z, 'en'), pool.isEmpty || !pool.every((q) => q.hasLang('en')));
        byKind.putIfAbsent(z.funKind!, () => []).add(data.funHiddenIn(z, 'en'));
      }
      expect(byKind['absurde'], everyElement(isTrue)); // français seulement (Q4)
      expect(byKind['anecdotes'], everyElement(isTrue)); // pas encore écrites
      expect(byKind['betisier'], everyElement(isFalse)); // écrit dans les deux langues
    });

    test('en anglais : ni étoiles, ni total, ni zone ouverte pour une mini-zone fun', () {
      final en = data.riddleKeysFor('en');
      final fr = data.riddleKeysFor('fr');
      final hidden = data.map.zones.where((z) => data.funHiddenIn(z, 'en')).toList();
      for (final z in hidden) {
        expect(en.containsKey(z.id), isFalse);
      }
      final funStars = hidden.fold<int>(0, (n, z) => n + (fr[z.id]?.length ?? 0));
      expect(funStars, greaterThan(0));
      final rulesEn = _rules(data, 'en', {});
      final rulesFr = _rules(data, 'fr', {});
      expect(rulesFr.totalStars - rulesEn.totalStars, funStars);
      final all = {for (final keys in fr.values) ...keys};
      final doneEn = _rules(data, 'en', all);
      for (final z in hidden) {
        expect(doneEn.stateOf(z.id), ZoneState.soon);
        expect(doneEn.openZones, isNot(contains(z.id)));
      }
    });

    test('en anglais, tout trouver termine chaque région à 100 %', () {
      final all = {for (final keys in data.riddleKeysFor('en').values) ...keys};
      final rules = _rules(data, 'en', all);
      for (final r in data.map.regions.where((r) => !r.reserve)) {
        if (rules.regionZoneCount(r.id) == 0) continue;
        expect(rules.regionComplete(r.id), isTrue, reason: 'région ${r.id} (${r.nom})');
      }
    });

    test('ContinentGame suit la langue du jeu', () {
      final game = ContinentGame(MapProgress(), data: data);
      final fr = game.rules.totalStars;
      game.locale = 'en';
      expect(game.rules.totalStars, lessThan(fr));
      expect(data.map.zones.where((z) => z.funKind == 'absurde').every(game.hidden), isTrue);
      expect(data.map.zones.where((z) => z.funKind == 'betisier').any(game.hidden), isFalse);
      game.locale = 'fr';
      expect(game.rules.totalStars, fr);
      expect(data.map.zones.where(game.hidden), isEmpty);
    });
  });

  group('B6 : seuils des régions, langue par langue', () {
    for (final locale in ['fr', 'en']) {
      test('$locale : en jouant tout, chaque région s\'ouvre, avec de la marge', () {
        final run = _playAll(data, locale);
        final full = _rules(data, locale, {for (final keys in data.riddleKeysFor(locale).values) ...keys});
        final lines = <String>[];
        for (final id in data.map.order) {
          final r = data.map.regionById[id];
          if (r == null || r.reserve) continue;
          expect(run.opened, contains(id), reason: '$locale : région ${r.nom} jamais ouverte');
          final t = data.map.thresholdFor(id);
          if (t == null || t == 0) continue;
          // Étoiles déjà gagnées quand la région s'est ouverte : au moins le
          // seuil (sinon elle s'est ouverte autrement), et la part du seuil
          // dans ce qui était jouable avant elle.
          final at = run.starsAtOpening[id]!;
          expect(at, greaterThanOrEqualTo(t));
          // Toutes les étoiles des régions d'avant dans l'ordre : le seuil ne
          // doit pas demander de tout finir (au plus 85 %).
          final k = data.map.order.indexOf(id);
          final before = data.map.order.take(k).fold<int>(0, (n, p) => n + full.regionTotalStars(p));
          lines.add('${r.nom} : seuil $t ★ sur $before jouables avant (${(100 * t / before).round()} %)');
          expect(t, lessThanOrEqualTo(before * 0.85), reason: '$locale : seuil de ${r.nom} trop haut');
        }
        // ignore: avoid_print
        print('[$locale] ${run.stars}/${run.total} ★ ; ${lines.join(' ; ')}');
        expect(run.stars, run.total, reason: '$locale : des étoiles restent hors d\'atteinte');
      });
    }
  });
}

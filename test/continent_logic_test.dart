import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/id_mask.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/ad_policy.dart';
import 'package:cine_devinette/continent/logic/answer_matching.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/logic/red_name_bonus.dart';
import 'package:cine_devinette/data/puzzles_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ContinentData _loadData() => ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
    );

void main() {
  group('Saisie tolérante (pictos)', () {
    test('normalisation : accents, ligatures, ponctuation, article initial, espaces', () {
      expect(normalizeAnswer("L'Âge de glace"), 'agedeglace');
      expect(normalizeAnswer('le fabuleux destin d’Amélie Poulain'), 'fabuleuxdestindameliepoulain');
      expect(normalizeAnswer('Cœur'), 'coeur');
      expect(normalizeAnswer('ÆON Flux'), 'aeonflux');
      expect(normalizeAnswer('Die Straße'), 'diestrasse');
      expect(normalizeAnswer('The Matrix'), 'matrix');
      expect(normalizeAnswer('Les Les'), 'les'); // un seul article retiré
      expect(normalizeAnswer('  ...  '), '');
    });

    test('titre FR ou US, & = et / and / rien', () {
      const titles = ['Fast & Furious', 'Fast & Furious'];
      expect(isAcceptedAnswer('fast and furious', titles), isTrue);
      expect(isAcceptedAnswer('Fast et Furious', titles), isTrue);
      expect(isAcceptedAnswer('fast furious', titles), isTrue);
      expect(isAcceptedAnswer("L'Âge de glace", ["L'Âge de glace", 'Ice Age']), isTrue);
      expect(isAcceptedAnswer('ice age', ["L'Âge de glace", 'Ice Age']), isTrue);
      expect(isAcceptedAnswer('amelie', ["Le Fabuleux Destin d'Amélie Poulain", 'Amélie']), isTrue);
    });

    test('une faute tolérée seulement à partir de 6 caractères', () {
      expect(isAcceptedAnswer('aladin', ['Aladdin']), isTrue); // 7 lettres, une faute
      expect(isAcceptedAnswer('alien', ['Alien']), isTrue);
      expect(isAcceptedAnswer('alian', ['Alien']), isFalse); // 5 lettres : exact seulement
      expect(isAcceptedAnswer('titanik', ['Titanic']), isTrue);
      expect(isAcceptedAnswer('titanikk', ['Titanic']), isFalse); // deux fautes
      expect(isAcceptedAnswer('', ['Titanic']), isFalse);
      expect(boundedLevenshtein('abcdef', 'abcxef'), 1);
      expect(boundedLevenshtein('abc', 'abcde'), 2);
    });
  });

  group('map.json et données du Continent', () {
    late ContinentData data;
    setUpAll(() => data = _loadData());

    test('chargement : 11 régions, 109 zones (70 écrites, 28 en images, 11 mini-zones fun)', () {
      final map = data.map;
      expect(map.repereW, 896);
      expect(map.repereH, 960);
      expect(map.tilt, 15);
      expect(map.regions, hasLength(11));
      expect(map.zones, hasLength(109));
      expect(map.zones.where((z) => z.isWritten), hasLength(70));
      expect(map.zones.where((z) => z.isPictos), hasLength(28));
      expect(map.zones.where((z) => z.isFun), hasLength(11));
      expect(map.zones.where((z) => z.isReserve), isEmpty);
      // Une mini-zone fun par région, en alternance Titres absurdes / Bêtisier / Anecdotes.
      for (final r in map.regions) {
        expect(map.zonesOf(r.id).where((z) => z.isFun), hasLength(1), reason: r.nom);
      }
      expect(map.zones.where((z) => z.isFun).map((z) => z.funKind).toSet(), {'absurde', 'betisier', 'anecdotes'});
      expect(map.order, [0, 3, 6, 8, 2, 5, 4, 1, 9, 7, 10]);
      expect(map.thresholdFor(0), 0);
      expect(map.thresholdFor(8), 90);
      expect(map.thresholdFor(7), 320);
      expect(map.thresholdFor(10), 355);
      expect(map.regionById[8]!.nameFor('en'), 'Pine Peninsula');
      expect(map.regionById[10]!.frame, isNotNull);
      expect(map.regionById[0]!.frame, const Rect.fromLTRB(245, 176, 698, 679));
      expect(map.regionById[0]!.nameFor('en'), 'Heart of Cinema');
      expect(map.startZone.nom, 'Blockbusters · 1');
      expect(map.startZone.id, 5);
      expect(map.premiereZone!.id, 1);
      expect(data.zoneName(map.premiereZone!, 'fr'), 'Premières images');
      expect(data.zoneName(map.premiereZone!, 'en'), 'First Frames');
      expect(data.zoneName(map.zoneById[7]!, 'fr'), 'Storyboard · 2');
    });

    test('chaque zone écrite pointe vers 5 vraies énigmes de son monde', () {
      for (final z in data.map.zones.where((z) => z.isWritten)) {
        final riddles = data.riddlesOf(z.id);
        expect(riddles, hasLength(5), reason: z.nom);
        final w = kWorlds.firstWhere((g) => g.number == z.world);
        for (final r in riddles.cast<WrittenRiddle>()) {
          expect(r.world, w.number);
          expect(r.level, inInclusiveRange(1, 10));
          expect(r.level <= 5, z.half == 1, reason: '${z.nom} niveau ${r.level}');
        }
      }
      // Les 70 zones écrites portent les 350 énigmes de la v1, sans doublon
      // (Projet 1B : plus aucune énigme v1 en réserve).
      final keys = data.map.zones.where((z) => z.isWritten).expand((z) => data.riddleKeys[z.id]!).toSet();
      expect(keys, hasLength(350));
      expect(data.activePuzzles, hasLength(350));
      for (final loc in ['fr', 'en']) {
        final reserveTitles = {
          for (final w in kWorlds)
            for (var i = 0; i < w.puzzles.length; i++)
              if (!keys.contains('${w.number}-${i + 1}')) RedNameBonus.titleKey(w.puzzles[i].titleFor(loc))
        }.difference({for (final p in data.activePuzzles) RedNameBonus.titleKey(p.titleFor(loc))});
        final pool = data.filmPool(loc).map(RedNameBonus.titleKey).toSet();
        expect(pool.intersection(reserveTitles), isEmpty, reason: '$loc : ${pool.intersection(reserveTitles)}');
      }
    });

    test('zones en images : la liste de films de map.json, toutes remplies', () {
      // 26/11 (reprises 19-20) : 141 Storyboards, 140 placés (28 zones de 5), 1 en réserve ; plus aucune
      // zone « Bientôt » (une zone incomplète le resterait : elle ne se
      // conquerrait jamais).
      // 19/12 (2.2.0) : + 31 Storyboards de la tournée 10, validés par Damien le
      // 18/12, tous en réserve en attendant leurs zones de l'Île Prime Time :
      // 172, toujours 140 placés.
      // 20/12 : + 8 Storyboards repris (reprises 10d), validés par Damien le 20/12, en réserve eux aussi : 180.
      // 20/12 : + 6 Storyboards de la tournée 11 (Sabrina, Flash, The Artist, Amadeus, Ben-Hur, Le Pont de la rivière Kwaï), validés par Damien le 20/12, en réserve : 186.
      // 21/12 : + 11 Storyboards de la tournée 12 (7 repris : Arrow, À couteaux tirés, Hulk, Power Rangers, Sacré Graal, The Office, La vie est belle ; 4 nouveaux : Carrie, Les Griffes de la nuit, Lucifer, Poltergeist), validés par Damien le 21/12, en réserve : 197.
      expect(data.pictos, hasLength(197));
      final zones = data.map.zones.where((z) => z.isPictos).toList();
      expect(zones.where(data.isComingSoon), isEmpty);
      for (final z in zones.where((z) => !data.isComingSoon(z))) {
        expect(data.pictosByZone[z.id]!.map((p) => p.film), z.pictos, reason: z.nom);
        expect(data.riddlesOf(z.id).length, kPictosPerZone, reason: z.nom);
      }
      expect(data.riddlesOf(1).map((r) => (r as PictoZoneRiddle).picto.film),
          ['roilion', 'titanic', 'harry', 'jurassic', 'nemo']);
      expect(zones.expand((z) => data.pictosByZone[z.id]!).map((p) => p.film).toSet(), hasLength(140));
      // Sans liste dans map.json (v1), répartition stable dans l'ordre de pictos.json.
      final legacy = assignPictos([11, 22], data.pictos);
      expect(legacy[11]!.first.film, data.pictos[0].film);
      expect(legacy[22]!.first.film, data.pictos[5].film);
      for (final p in data.pictos) {
        expect(File('assets/pictos/${p.image}').existsSync(), isTrue, reason: p.image);
      }
    });

    test('îles : 6 lieux spéciaux', () {
      expect(data.islands.map((i) => i.id), containsAll(['defi', 'enigme', 'roue', 'arene', 'evenements', 'frise']));
    });

    test('masques : ids lisibles, zones aux bons endroits', () {
      final mask = IdMask.fromPng(File('assets/continent/continent_ids.png').readAsBytesSync());
      expect(mask.width, 896);
      expect(mask.height, 960);
      expect(mask.idAt(0, 0), 0); // mer
      expect(mask.idAt(-1, 5), 0);
      final known = data.map.zones.map((z) => z.id).toSet();
      final seen = <int>{};
      for (final v in mask.ids) {
        if (v != 0) seen.add(v);
      }
      expect(known.containsAll(seen), isTrue, reason: 'ids inconnus : ${seen.difference(known)}');
      // Chaque région a son gros plan et son masque au double du cadre.
      for (final r in data.map.regions.where((r) => !r.reserve)) {
        final m = IdMask.fromPng(File('assets/continent/r${r.id}_ids.png').readAsBytesSync());
        expect(m.width, closeTo(r.frame!.width * 2, 1.01), reason: 'r${r.id}');
        expect(m.height, closeTo(r.frame!.height * 2, 1.01), reason: 'r${r.id}');
        // Au moins la moitié des zones de la région est visible dans son masque.
        final inMask = <int>{for (final v in m.ids) if (v != 0) v};
        final zoneIds = r.zoneIds.toSet();
        expect(inMask.intersection(zoneIds).length * 2, greaterThanOrEqualTo(zoneIds.length), reason: 'r${r.id}');
      }
    });

    test('décodeur PNG : filtres Sub/Up/Average/Paeth', () {
      // PNG 3×2 en niveaux de gris, ligne 1 filtre Sub (1), ligne 2 filtre Paeth (4).
      final raw = Uint8List.fromList([1, 10, 5, 5, 4, 1, 1, 1]);
      final z = ZLibCodec().encode(raw);
      Uint8List chunk(String type, List<int> data) {
        final b = BytesBuilder();
        final len = ByteData(4)..setUint32(0, data.length);
        b.add(len.buffer.asUint8List());
        b.add(type.codeUnits);
        b.add(data);
        b.add([0, 0, 0, 0]); // CRC ignoré par le décodeur
        return b.toBytes();
      }

      final ihdr = ByteData(13)
        ..setUint32(0, 3)
        ..setUint32(4, 2)
        ..setUint8(8, 8)
        ..setUint8(9, 0);
      final png = BytesBuilder()
        ..add([137, 80, 78, 71, 13, 10, 26, 10])
        ..add(chunk('IHDR', ihdr.buffer.asUint8List()))
        ..add(chunk('IDAT', z))
        ..add(chunk('IEND', const []));
      final m = IdMask.fromPng(png.toBytes());
      expect(m.ids, [10, 15, 20, 11, 16, 21]);
    });
  });

  group('Règles d\'ouverture', () {
    late ContinentData data;
    setUpAll(() => data = _loadData());

    ContinentRules rulesWith(Map<String, int> results, {bool openAll = false}) => ContinentRules(
          map: data.map,
          riddleKeys: data.riddleKeys,
          statusOf: (k) => results[k] ?? RiddleStatus.todo,
          openAll: openAll,
        );

    void conquer(Map<String, int> results, int zoneId) {
      for (final k in data.riddleKeys[zoneId]!) {
        results[k] = RiddleStatus.found;
      }
    }

    /// L'ordre de départ franchi : zone de départ puis premières images conquises.
    void pastStart(Map<String, int> results) {
      conquer(results, data.map.startZone.id);
      conquer(results, data.map.premiereZone!.id);
    }

    test('ordre de départ : la zone 5 seule, puis la zone 1 seule, puis les règles', () {
      final start = data.map.startZone, first = data.map.premiereZone!;
      var rules = rulesWith({});
      expect(rules.stars, 0);
      // 70 zones écrites × 5 + 140 Storyboards (les mini-zones fun comptent dès que leur quiz existe).
      expect(rules.totalStars, 70 * 5 + 140);
      expect(rules.openRegions, {0});
      expect(rules.phase, StartPhase.depart);
      expect(rules.openZones, {start.id});
      expect(rules.recommendedZone()!.id, start.id);
      expect(rules.stateOf(data.map.zones.firstWhere((z) => z.regionId == 3).id), ZoneState.regionLocked);

      final results = <String, int>{};
      conquer(results, start.id);
      rules = rulesWith(results);
      expect(rules.phase, StartPhase.premiere);
      expect(rules.openZones, {first.id});
      expect(rules.recommendedZone(lastZoneId: start.id)!.id, first.id);

      conquer(results, first.id);
      rules = rulesWith(results);
      expect(rules.phase, StartPhase.free);
      expect(rules.openZones.length, greaterThan(1));
      // Règles normales : les portes du Cœur et les voisines des zones conquises.
      for (final g in ContinentRules.gatesFor(data.map)[0]!) {
        expect(rules.zoneAccessible(g), isTrue);
      }
      for (final v in [...start.neighbors, ...first.neighbors]) {
        final z = data.map.zoneById[v]!;
        if (rules.regionOpen(z.regionId) && !data.isComingSoon(z)) {
          expect(rules.zoneAccessible(v), isTrue, reason: z.nom);
        }
      }
    });

    test('une zone touchée reste ouverte', () {
      final results = <String, int>{};
      pastStart(results);
      final rules = rulesWith(results);
      final far = data.map.zonesOf(0).firstWhere((z) => z.isWritten && !rules.zoneAccessible(z.id));
      expect(rulesWith({...results, data.riddleKeys[far.id]!.first: RiddleStatus.failed}).openZones, contains(far.id));
    });

    test('les étoiles ouvrent les régions dans l\'ordre, aux seuils', () {
      final results = <String, int>{};
      pastStart(results);
      // 30 étoiles : la zone de départ, les premières images et 4 autres zones du Cœur.
      final heart = data.map.zonesOf(0).where((z) => z.isWritten && z.id != data.map.startZone.id).take(4).toList();
      for (final z in heart) {
        conquer(results, z.id);
      }
      final rules = rulesWith(results);
      expect(rules.stars, 30);
      expect(rules.openRegions, containsAll([0, 3])); // 2e rang : Baie des Projecteurs, seuil 30
      expect(rules.openRegions.contains(6), isFalse); // 3e rang : 60
      expect(rules.nextLockedRegion()!.region.id, 6);
      expect(rules.nextLockedRegion()!.missing, 30);
      // La région 3 s'ouvre par ses portes.
      final gates3 = ContinentRules.gatesFor(data.map)[3]!;
      expect(rules.openZones, containsAll(gates3));
    });

    test('zones « Bientôt » : fermées, sans étoiles possibles', () {
      // Depuis la v0.9 (140 Storyboards), toutes les zones en images sont
      // remplies : on retire les films de la dernière pour en refaire une.
      final last = data.map.zones.where((z) => z.isPictos).last;
      final retires = last.pictos!.toSet();
      final data2 = ContinentData(
          map: data.map,
          islands: data.islands,
          pictos: [for (final p in data.pictos) if (!retires.contains(p.film)) p]);
      final soon = data2.map.zones.firstWhere(data2.isComingSoon);
      expect(soon.id, last.id);
      final results = <String, int>{};
      pastStart(results);
      final rules = ContinentRules(
          map: data2.map,
          riddleKeys: data2.riddleKeys,
          statusOf: (k) => results[k] ?? RiddleStatus.todo,
          openAll: true);
      expect(rules.stateOf(soon.id), ZoneState.soon);
      expect(rules.zoneAccessible(soon.id), isFalse);
      expect(rules.riddleCount(soon.id), 0);
    });

    test('outil « tout ouvrir » : toutes les régions sauf la réserve', () {
      final rules = rulesWith({}, openAll: true);
      expect(rules.openRegions, {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10});
      expect(rules.openZones, hasLength(70 + 28)); // 70 écrites + 28 Storyboards (fun : « Bientôt »)
      expect(rules.stars, 0);
    });

    test('RecordEffect : la conquête de la zone de départ ouvre les premières images', () {
      final start = data.map.startZone;
      final results = <String, int>{};
      final keys = data.riddleKeys[start.id]!;
      for (final k in keys.take(4)) {
        results[k] = RiddleStatus.found;
      }
      final before = rulesWith(results);
      results[keys.last] = RiddleStatus.found;
      final after = rulesWith(results);
      final effect = RecordEffect.diff(before, after, start.id);
      expect(effect.zoneConquered, isTrue);
      expect(effect.starGained, isTrue);
      expect(effect.newZones, {data.map.premiereZone!.id});
    });
  });

  group('v0.4 : pub forcée, fin de région, reprise', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('pub forcée : jamais le premier jour, puis au moins 5 énigmes entre deux', () {
      final first = DateTime.utc(2026, 11, 26, 8);
      expect(
          ContinentAdPolicy.shouldShowAfterConquest(
              now: DateTime.utc(2026, 11, 26, 22), firstLaunchDay: first, riddlesFoundSinceLastAd: 40),
          isFalse);
      expect(
          ContinentAdPolicy.shouldShowAfterConquest(
              now: DateTime.utc(2026, 11, 27, 9), firstLaunchDay: first, riddlesFoundSinceLastAd: 5),
          isTrue);
      expect(
          ContinentAdPolicy.shouldShowAfterConquest(
              now: DateTime.utc(2026, 11, 27, 9), firstLaunchDay: first, riddlesFoundSinceLastAd: 4),
          isFalse);
    });

    test('compteur d\'énigmes depuis la dernière pub, région et récompenses sauvegardées', () async {
      final p = MapProgress();
      p.setStatus('1-1', RiddleStatus.failed);
      p.setStatus('1-1', RiddleStatus.found);
      p.setStatus('1-1', RiddleStatus.found); // déjà trouvée : ne compte pas deux fois
      p.setStatus('1-2', RiddleStatus.found);
      expect(p.riddlesSinceAd, 2);
      p.markForcedAdShown();
      expect(p.riddlesSinceAd, 0);
      p.setLastRegion(3);
      expect(p.claimRegionReward(3), isTrue);
      expect(p.claimRegionReward(3), isFalse);
      await p.flushSave();
      final q = MapProgress();
      await q.restore();
      expect(q.lastRegionId, 3);
      expect(q.rewardedRegions, {3});
      // Carte remise à zéro : les bulles du premier lancement reviennent.
      q.setCoachDone();
      await q.reset();
      expect(q.coachDone, isFalse);
      expect(q.lastRegionId, isNull);
      p.dispose();
      q.dispose();
    });

    test('région terminée à 100 % : toutes ses zones jouables, sans les « Bientôt »', () {
      final data = _loadData();
      final game = ContinentGame(MapProgress(), data: data);
      // La Lagune (région 7) : 5 zones écrites + 2 zones en images (sa mini-zone fun
      // n'a pas encore de quiz : « Bientôt », hors du compte).
      final lagoon = data.map.zonesOf(7).where((z) => data.riddlesOf(z.id).isNotEmpty).toList();
      expect(lagoon, hasLength(7));
      RecordEffect? last;
      for (final z in lagoon) {
        for (final r in data.riddlesOf(z.id)) {
          last = game.record(z, r, RiddleStatus.found);
        }
      }
      expect(game.rules.regionComplete(7), isTrue);
      expect(last!.completedRegions, {7});
      expect(game.rules.regionComplete(0), isFalse);
      game.progress.dispose();
    });
  });

  group('MapProgress', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('une énigme trouvée le reste ; sauvegarde et relecture', () async {
      final p = MapProgress();
      p.setStatus('1-1', RiddleStatus.failed);
      p.setStatus('1-1', RiddleStatus.found);
      p.setStatus('1-1', RiddleStatus.failed);
      expect(p.statusOf('1-1'), RiddleStatus.found);
      p.setBonus('1-3', true);
      p.setBonus('1-3', false); // un seul essai
      expect(p.bonusOf('1-3'), isTrue);
      p.markZonesNew([4, 5]);
      p.setCoachDone();
      expect(p.claimZoneReward(5), isTrue);
      expect(p.claimZoneReward(5), isFalse);
      await p.flushSave();
      final q = MapProgress();
      await q.restore();
      expect(q.statusOf('1-1'), RiddleStatus.found);
      expect(q.bonusOf('1-3'), isTrue);
      expect(q.newZones, {4, 5});
      expect(q.coachDone, isTrue);
      expect(q.rewardedZones, {5});
      p.dispose();
      q.dispose();
    });

    test('ContinentGame.record note les zones nouvellement ouvertes', () {
      final data = _loadData();
      final game = ContinentGame(MapProgress(), data: data);
      final start = data.map.startZone;
      final riddles = data.riddlesOf(start.id);
      RecordEffect? last;
      for (final r in riddles) {
        last = game.record(start, r, RiddleStatus.found);
      }
      expect(last!.zoneConquered, isTrue);
      expect(game.progress.newZones, {data.map.premiereZone!.id});
      expect(game.progress.lastZoneId, start.id);
      expect(game.nextUnsolved(start.id), isNull);
      game.progress.dispose();
    });
  });

  group('Bonus nom rouge', () {
    test('4 titres dont le bon, tirage stable', () {
      var found = 0;
      for (final w in kWorlds) {
        for (var i = 0; i < w.puzzles.length; i++) {
          final key = '${w.number}-${i + 1}';
          final bonus = RedNameBonus.forPuzzle(w.puzzles[i], key, 'fr');
          if (bonus == null) continue;
          found++;
          expect(bonus.choices, hasLength(4));
          // Distincts même affichés en capitales (la casse ne doit rien trahir).
          expect(bonus.choices.map((c) => c.toUpperCase()).toSet(), hasLength(4));
          expect(bonus.choices, contains(bonus.answer));
          expect(bonus.decoyName, isNotEmpty);
          final again = RedNameBonus.forPuzzle(w.puzzles[i], key, 'fr')!;
          expect(again.choices, bonus.choices);
        }
      }
      // 224 énigmes FR avec bonus au 26/11/2026 ; moins depuis le 02/12 (pas de
      // bonus quand le nom rouge contient sa réponse).
      expect(found, greaterThanOrEqualTo(120));
    });

    test('aucun bonus proposé ne contient sa réponse (retour de Damien, 02/12)', () {
      final data = _loadData();
      final counts = <String, int>{};
      final problems = <String>[];
      for (final loc in const ['fr', 'en']) {
        for (final w in kWorlds) {
          for (var i = 0; i < w.puzzles.length; i++) {
            final key = '${w.number}-${i + 1}';
            final bonus = RedNameBonus.forPuzzle(w.puzzles[i], key, loc, pool: data.filmPool(loc));
            if (bonus == null) continue;
            counts[loc] = (counts[loc] ?? 0) + 1;
            // La réponse (au moins 4 lettres) n'est pas écrite dans le nom
            // rouge, ni l'inverse ; ni un mot commun (voir answerInName).
            final kd = RedNameBonus.titleKey(bonus.decoyName), ka = RedNameBonus.titleKey(bonus.answer);
            if ((ka.length >= 4 && kd.contains(ka)) ||
                (kd.length >= 4 && ka.contains(kd)) ||
                RedNameBonus.answerInName(bonus.decoyName, bonus.answer)) {
              problems.add('$loc $key « ${bonus.decoyName} » → ${bonus.answer}');
            }
          }
        }
      }
      expect(problems, isEmpty);
      // Énigmes avec bonus au 02/12/2026, après le filtre : voir SUIVI-1B.md.
      expect(counts['fr'], greaterThanOrEqualTo(120), reason: '$counts');
      expect(counts['en'], greaterThanOrEqualTo(120), reason: '$counts');
      // printOnFailure n'affiche rien si tout passe : compteurs pour les notes.
      // ignore: avoid_print
      print('Bonus nom rouge (énigmes des mondes) : $counts');
    });

    test('nom rouge qui contient sa réponse : pas de bonus', () {
      for (final (decoy, film) in const [
        ('La méchante dans Divergente', 'Divergente'),
        ('Le "héros" de American History X', 'American History X'),
        ('John Wick', 'John Wick'),
        ("Un homme d'exception", "Un homme d'exception"),
        ('le Joker', 'Joker'),
        ('La reine des Visiteurs dans V', 'V'),
        ('Jim West', 'Wild Wild West'),
        ('Elwood Blues', 'The Blues Brothers'),
        ("Irène", "Fous d'Irène"),
      ]) {
        expect(RedNameBonus.answerInName(decoy, film), isTrue, reason: '$decoy → $film');
      }
      for (final (decoy, film) in const [
        ('Ed', 'Shaun of the Dead'),
        ('Jack Dawson (Titanic)', 'Gladiator'),
        ('Le gentil dans le film', 'Le Film de ma vie'),
        ('Maximus', 'Gladiator'),
      ]) {
        expect(RedNameBonus.answerInName(decoy, film), isFalse, reason: '$decoy → $film');
      }
    });

    test('aucune mauvaise réponse n\'est une bonne réponse (même acteur, même rôle)', () {
      final data = _loadData();
      final all = [...kTutorialPuzzles, for (final w in kWorlds) ...w.puzzles];
      bool sameName(String a, String b) {
        final x = normalizeAnswer(a), y = normalizeAnswer(b);
        if (x.isEmpty || y.isEmpty) return false;
        return x == y || (x.length >= 4 && y.contains(x)) || (y.length >= 4 && x.contains(y));
      }

      var checked = 0;
      final problems = <String>[];
      for (final loc in ['fr', 'en']) {
        for (final w in kWorlds) {
          for (var i = 0; i < w.puzzles.length; i++) {
            final p = w.puzzles[i];
            final key = '${w.number}-${i + 1}';
            final bonus = RedNameBonus.forPuzzle(p, key, loc, pool: data.filmPool(loc));
            if (bonus == null) continue;
            final person = [p.p1, p.p2].firstWhere((r) => r.decoyFor(loc).trim() == bonus.decoyName);
            final actor = person.actorFor(loc);
            // Bonnes réponses d'après la base : tous les films où cet acteur
            // joue ce personnage (comme leurre ailleurs, ou comme vrai rôle).
            final right = <String>{bonus.answer};
            for (final q in all) {
              for (final r in [q.p1, q.p2]) {
                if (r.actorFor(loc) != actor) continue;
                if (sameName(r.decoyFor(loc), bonus.decoyName) && r.decoyFilmFor(loc).isNotEmpty) {
                  right.add(r.decoyFilmFor(loc));
                }
                if (sameName(r.realFor(loc), bonus.decoyName)) right.add(q.titleFor(loc));
              }
            }
            final rightKeys = right.map(RedNameBonus.titleKey).toSet();
            for (final c in bonus.choices.where((c) => c != bonus.answer)) {
              if (rightKeys.contains(RedNameBonus.titleKey(c)) || right.any((r) => RedNameBonus.sameFranchise(r, c))) {
                problems.add('$loc $key « ${bonus.decoyName} » (${bonus.answer}) : $c');
              }
            }
            checked++;
          }
        }
      }
      expect(problems, isEmpty);
      expect(checked, greaterThan(280)); // 311 au 02/12 (sans les noms rouges qui contiennent leur réponse)
    });

    test('sagas et libellés : même film ou même saga reconnus', () {
      expect(RedNameBonus.sameFranchise('Mission : Impossible', 'MISSION IMPOSSIBLE'), isTrue);
      expect(RedNameBonus.sameFranchise('Top Gun', 'Top Gun : Maverick'), isTrue);
      expect(RedNameBonus.sameFranchise('Star Wars', 'STAR WARS 5'), isTrue);
      expect(RedNameBonus.sameFranchise('Thor', 'Avengers : Infinity War'), isTrue);
      expect(RedNameBonus.sameFranchise('Spider-Man', 'SPIDER-MAN 3'), isTrue);
      expect(RedNameBonus.sameFranchise('Doctor Strange', 'Spider-Man : No Way Home'), isTrue);
      expect(RedNameBonus.sameFranchise('Batman Begins', 'The Dark Knight'), isTrue);
      expect(RedNameBonus.sameFranchise('Casino Royale', 'SKYFALL'), isTrue);
      expect(RedNameBonus.sameFranchise('Le Parrain', 'Le Parrain, 2e partie'), isTrue);
      expect(RedNameBonus.sameFranchise('Le Seigneur des anneaux', 'Le Hobbit : Un voyage inattendu'), isTrue);
      expect(RedNameBonus.sameFranchise('Titanic', 'Gladiator'), isFalse);
      expect(RedNameBonus.sameFranchise('Alien', 'Avatar'), isFalse);
    });
  });
}

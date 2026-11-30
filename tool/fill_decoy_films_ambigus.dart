// Remplit, dans lib/data/puzzles_data.dart, les films d'origine des noms
// rouges marqués « sûr » dans docs/noms-rouges-films.csv mais laissés vides
// parce qu'« ambigus » : un autre film de la base où le même acteur joue le
// même rôle (suite, saga, autre libellé) pouvait sortir comme mauvaise
// réponse. Le bonus écarte maintenant ces films (RedNameBonus.sameFranchise),
// ils deviennent donc justes. Les cas « réserve » (film d'une énigme gardée en
// réserve du Continent) restent vides.
//
//   dart run tool/fill_decoy_films_ambigus.dart        (aperçu)
//   dart run tool/fill_decoy_films_ambigus.dart --write
import 'dart:convert';
import 'dart:io';

List<String> _parseLine(String line) {
  final out = <String>[];
  var cur = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') {
      if (quoted && i + 1 < line.length && line[i + 1] == '"') {
        cur.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (c == ';' && !quoted) {
      out.add(cur.toString());
      cur = StringBuffer();
    } else {
      cur.write(c);
    }
  }
  out.add(cur.toString());
  return out;
}

String _unescape(String s) => s.replaceAll(r"\'", "'").replaceAll(r'\\', r'\');
String _escape(String s) => s.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

class _Target {
  final int world; // 0 = tutoriel
  final int level;
  final String decoy;
  final String film;
  final String filmUs;
  bool done = false;
  _Target(this.world, this.level, this.decoy, this.film, this.filmUs);
}

void main(List<String> args) {
  final write = args.contains('--write');
  final csv = File('docs/noms-rouges-films.csv').readAsLinesSync();
  final targets = <_Target>[];
  for (final line in csv.skip(1)) {
    final f = _parseLine(line);
    if (f.length < 10) continue;
    final cert = f[8], remark = f[9];
    if (!cert.startsWith('sûr')) continue;
    if (!remark.contains('ambigu')) continue; // les « réserve » restent vides
    final world = f[0] == 'tutoriel' ? 0 : int.parse(f[0]);
    var us = f[7].trim();
    // Leurre US faux ou absent : pas de film US.
    if (remark.contains('LEURRE FAUX') || remark.contains('Pas de leurre US')) us = '';
    targets.add(_Target(world, int.parse(f[1]), f[4], f[6].trim(), us));
  }

  final path = 'lib/data/puzzles_data.dart';
  final lines = File(path).readAsLinesSync();
  final worldRe = RegExp(r'GameWorld\(number: (\d+),');
  final puzzleRe = RegExp(r'^\s*Puzzle\(');
  final decoyRe = RegExp(r"^\s*decoy: '((?:[^'\\]|\\.)*)',");
  final titleRe = RegExp(r"^\s*title(?:Us)?: '((?:[^'\\]|\\.)*)',");

  // Énigmes écrites présentes sur la carte (map.json : monde m, indices q).
  // Les autres sont en réserve : leur titre ne doit apparaître nulle part,
  // pas même comme film d'origine d'un nom rouge.
  final map = jsonDecode(File('assets/continent/map.json').readAsStringSync()) as Map<String, dynamic>;
  final active = <String>{
    for (final z in (map['zones'] as List).cast<Map<String, dynamic>>())
      if (z['type'] == 'écrit')
        for (final q in (z['q'] as List)) '${z['m']}-${(q as num).toInt() + 1}'
  };
  final reserveTitles = <String>{};
  {
    var w = 0, l = 0;
    for (final line in lines) {
      final wm = worldRe.firstMatch(line);
      if (wm != null) {
        w = int.parse(wm.group(1)!);
        l = 0;
      }
      if (puzzleRe.hasMatch(line)) l++;
      final tm = titleRe.firstMatch(line);
      if (tm != null && w > 0 && !active.contains('$w-$l')) reserveTitles.add(_key(_unescape(tm.group(1)!)));
    }
    final activeTitles = <String>{};
    w = 0;
    l = 0;
    for (final line in lines) {
      final wm = worldRe.firstMatch(line);
      if (wm != null) {
        w = int.parse(wm.group(1)!);
        l = 0;
      }
      if (puzzleRe.hasMatch(line)) l++;
      final tm = titleRe.firstMatch(line);
      if (tm != null && active.contains('$w-$l')) activeTitles.add(_key(_unescape(tm.group(1)!)));
    }
    reserveTitles.removeAll(activeTitles);
  }
  for (final t in targets) {
    if (reserveTitles.contains(_key(t.film)) || (t.filmUs.isNotEmpty && reserveTitles.contains(_key(t.filmUs)))) {
      stdout.writeln('RÉSERVE (laissé vide) ${t.world}-${t.level} « ${t.decoy} » → ${t.film}');
      t.done = true;
    }
  }

  var world = 0, level = 0;
  var changed = 0;
  for (var i = 0; i < lines.length; i++) {
    final wm = worldRe.firstMatch(lines[i]);
    if (wm != null) {
      world = int.parse(wm.group(1)!);
      level = 0;
    }
    if (puzzleRe.hasMatch(lines[i])) level++;
    final dm = decoyRe.firstMatch(lines[i]);
    if (dm == null) continue;
    final decoy = _unescape(dm.group(1)!);
    for (final t in targets) {
      if (t.done || t.world != world || t.level != level || t.decoy != decoy) continue;
      // Les deux lignes suivantes « decoyFilm » / « decoyFilmUs » (après decoyUs).
      for (var j = i + 1; j < i + 6 && j < lines.length; j++) {
        if (lines[j].trimLeft().startsWith("decoyFilm: ''") && t.film.isNotEmpty) {
          lines[j] = lines[j].replaceFirst("decoyFilm: ''", "decoyFilm: '${_escape(t.film)}'");
          changed++;
        } else if (lines[j].trimLeft().startsWith("decoyFilmUs: ''") && t.filmUs.isNotEmpty) {
          lines[j] = lines[j].replaceFirst("decoyFilmUs: ''", "decoyFilmUs: '${_escape(t.filmUs)}'");
          changed++;
        }
      }
      t.done = true;
      stdout.writeln('${t.world}-${t.level} « ${t.decoy} » → ${t.film} / ${t.filmUs}');
    }
  }
  for (final t in targets.where((t) => !t.done)) {
    stdout.writeln('INTROUVABLE ${t.world}-${t.level} « ${t.decoy} »');
  }
  stdout.writeln('${targets.length} cas, $changed champs remplis');
  if (write) {
    File(path).writeAsStringSync('${lines.join('\r\n')}\r\n');
    stdout.writeln('écrit : $path');
  }
}

/// Clé de comparaison d'un titre : minuscules, sans accents ni ponctuation.
String _key(String s) {
  const from = 'àâäéèêëîïôöùûüçœæ';
  const to = 'aaaeeeeiioouuucoa';
  var out = s.toLowerCase();
  for (var i = 0; i < from.length; i++) {
    out = out.replaceAll(from[i], to[i]);
  }
  return out.replaceAll(RegExp(r'[^a-z0-9]'), '');
}

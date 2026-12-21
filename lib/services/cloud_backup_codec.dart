// Copie de secours en ligne : la forme du document Firestore `backups/{uid}`.
//
// Firestore refuse toute liste placée directement dans une liste (« Nested arrays are not supported ») et, avec elle,
// le document entier : une seule valeur de ce genre faisait échouer toute la copie, en silence (relecture 2.2.0,
// constat 1). La partie locale (SharedPreferences) ne change pas de forme. Seul le document envoyé est rendu sain, par
// deux fonctions pures :
// - [encodeBackupForFirestore], juste avant l'envoi (CloudSyncService.backup) ;
// - [decodeBackupFromFirestore], juste après la lecture (CloudSyncService.restore), avant toute écriture locale.
// Testées dans test/cloud_backup_codec_test.dart.
import 'dart:convert';

/// Champs de `save` (jeu principal) envoyés en texte JSON sous une AUTRE clé : la grille en cours et les grilles mises
/// de côté, dont les tuiles et les essais sont des listes de listes. La clé d'origine est retirée du document : une
/// version d'avant (2.1.x) qui restaure ce document n'y voit aucune grille en cours, sans erreur.
const Map<String, String> kBackupJsonTextKeys = {
  'level': 'levelJson',
  'postponedLevels': 'postponedLevelsJson',
};

/// Filet de sécurité : toute autre liste qui contient directement une liste (grilles de l'event Halloween, ou un champ
/// ajouté plus tard) part sous la forme `{[kBackupNestedListKey]: "<texte JSON de la liste>"}`. Un objet, et non un
/// texte nu : rien de ce que tape le joueur (son pseudo) ne peut se faire passer pour ce marqueur.
const String kBackupNestedListKey = 'ptNestedListJson';

/// La copie locale ([SaveService.readAllForBackup]) telle qu'elle part dans Firestore. Ne modifie pas [local].
/// Une valeur impossible à écrire en texte JSON (jamais le cas d'une copie relue du disque) est laissée de côté plutôt
/// que de faire échouer toute la copie.
Map<String, dynamic> encodeBackupForFirestore(Map<String, dynamic> local) {
  final withText = <String, dynamic>{
    for (final e in local.entries) e.key: e.key == 'save' && e.value is Map ? _saveWithJsonText(e.value as Map) : e.value,
  };
  return _encodeMap(withText);
}

/// Le document lu dans Firestore, remis dans la forme de la copie locale. Ne modifie pas [document]. Sans effet sur un
/// document d'une version d'avant (ni texte JSON ni marqueur) et sur une copie déjà décodée. Un texte illisible donne
/// une valeur absente (pas de grille en cours), jamais une erreur.
Map<String, dynamic> decodeBackupFromFirestore(Map<String, dynamic> document) {
  final local = _decodeMap(document);
  final save = local['save'];
  if (save is Map<String, dynamic>) {
    for (final e in kBackupJsonTextKeys.entries) {
      if (!save.containsKey(e.value)) continue;
      final text = save.remove(e.value);
      if (text is! String) continue;
      try {
        save[e.key] = jsonDecode(text);
      } catch (_) {
        // Texte illisible : pas de grille en cours.
      }
    }
  }
  return local;
}

Map<String, dynamic> _saveWithJsonText(Map<dynamic, dynamic> save) {
  final out = <String, dynamic>{for (final e in save.entries) '${e.key}': e.value};
  for (final e in kBackupJsonTextKeys.entries) {
    if (!out.containsKey(e.key)) continue;
    final value = out.remove(e.key);
    try {
      out[e.value] = jsonEncode(value);
    } catch (_) {
      // Jamais le cas d'une sauvegarde relue du disque : la grille est laissée de côté.
    }
  }
  return out;
}

Map<String, dynamic> _encodeMap(Map<dynamic, dynamic> map) {
  final out = <String, dynamic>{};
  for (final e in map.entries) {
    try {
      out['${e.key}'] = _encodeNode(e.value);
    } catch (_) {
      // Valeur impossible à écrire en texte : laissée de côté, le reste de la copie part.
    }
  }
  return out;
}

Object? _encodeNode(Object? node) {
  if (node is Map) return _encodeMap(node);
  if (node is List) {
    // Une liste directement dans une liste : Firestore refuserait tout le document.
    if (node.any((e) => e is List)) return <String, dynamic>{kBackupNestedListKey: jsonEncode(node)};
    return [for (final e in node) _encodeNode(e)];
  }
  return node;
}

Map<String, dynamic> _decodeMap(Map<dynamic, dynamic> map) =>
    <String, dynamic>{for (final e in map.entries) '${e.key}': _decodeNode(e.value)};

Object? _decodeNode(Object? node) {
  if (node is Map) {
    if (node.length == 1 && node[kBackupNestedListKey] is String) {
      try {
        final list = jsonDecode(node[kBackupNestedListKey] as String);
        if (list is List) return list;
      } catch (_) {
        // Texte illisible : traité comme une valeur absente, ci-dessous.
      }
      // Jamais un objet là où le jeu attend une liste.
      return null;
    }
    return _decodeMap(node);
  }
  if (node is List) return [for (final e in node) _decodeNode(e)];
  return node;
}

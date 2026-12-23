import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Résultat d'une question de l'île Clint Eastwood.
enum ClintResult { first, second, missed }

/// Progression de l'île (2.2.0), dans SharedPreferences (clé [prefsKey]) :
/// le résultat de chaque question répondue. La question en cours est la
/// première sans résultat : on reprend toujours là où on s'était arrêté.
/// Ni pièce ni gain : le score est seulement le nombre de questions trouvées.
class ClintProgress extends ChangeNotifier {
  static const String prefsKey = 'clint_island_v1';

  /// Nombre de questions avant que [bindOrder] donne le vrai parcours (sous-titre de la carte au lancement).
  final int _fallbackTotal;
  ClintProgress({int total = 40}) : _fallbackTotal = total;

  /// Nombre de questions du parcours : celles du fichier dès que [bindOrder] a été appelé (pas de 40 en dur).
  int get total => _order.isNotEmpty ? _order.length : _fallbackTotal;

  /// Progression partagée entre la carte (sous-titre de l'île) et l'écran de
  /// l'île ; chargée une fois dans SharedPreferences.
  static final ClintProgress shared = ClintProgress();
  Future<void>? _loading;
  Future<void> ensureLoaded() => _loading ??= load();

  @visibleForTesting
  static void resetShared() {
    shared._results.clear();
    shared._loading = null;
  }

  final Map<String, ClintResult> _results = {};
  final List<String> _order = []; // ids dans l'ordre du parcours (pour « en cours »)

  /// Ids du parcours, dans l'ordre du fichier (à fournir avant de lire [current]).
  void bindOrder(List<String> ids) {
    _order
      ..clear()
      ..addAll(ids);
  }

  Map<String, ClintResult> get results => Map.unmodifiable(_results);
  ClintResult? resultOf(String id) => _results[id];

  /// Nombre de questions répondues (trouvées ou manquées), parmi celles du parcours quand il est connu.
  int get answered => _order.isEmpty ? _results.length : _order.where(_results.containsKey).length;

  /// Questions trouvées (au 1er ou au 2e essai) : le score sur [total].
  int get score => _results.values.where((r) => r != ClintResult.missed).length;
  int get firstTry => _results.values.where((r) => r == ClintResult.first).length;

  bool get started => _results.isNotEmpty;
  bool get finished => answered >= total;

  /// Index (à partir de 0) de la question en cours ; [total] si tout est fait.
  int get current {
    if (_order.isEmpty) return answered.clamp(0, total);
    for (var i = 0; i < _order.length; i++) {
      if (!_results.containsKey(_order[i])) return i;
    }
    return _order.length;
  }

  Future<void> record(String id, ClintResult result) async {
    if (_results.containsKey(id)) return;
    _results[id] = result;
    notifyListeners();
    await save();
  }

  /// Reprise à zéro (depuis l'écran de fin).
  Future<void> reset() async {
    _results.clear();
    notifyListeners();
    await save();
  }

  String toJson() => jsonEncode({'v': 1, 'r': {for (final e in _results.entries) e.key: e.value.name}});

  void loadFromJson(String? source) {
    _results.clear();
    if (source == null || source.isEmpty) return;
    try {
      final j = jsonDecode(source);
      final r = (j is Map ? j['r'] : null);
      if (r is Map) {
        for (final e in r.entries) {
          final v = ClintResult.values.where((x) => x.name == e.value).firstOrNull;
          if (v != null) _results['${e.key}'] = v;
        }
      }
    } catch (e) {
      debugPrint('Progression de l\'île Clint illisible : $e');
    }
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      loadFromJson(prefs.getString(prefsKey));
    } catch (e) {
      debugPrint('Progression de l\'île Clint : $e');
    }
    notifyListeners();
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, toJson());
    } catch (e) {
      debugPrint('Progression de l\'île Clint : $e');
    }
  }

  /// Lecture seule pour la carte (sous-titre de l'île) : sans écouteur.
  static Future<ClintProgress> read({int total = 40, List<String> order = const []}) async {
    final p = ClintProgress(total: total)..bindOrder(order);
    await p.load();
    return p;
  }
}

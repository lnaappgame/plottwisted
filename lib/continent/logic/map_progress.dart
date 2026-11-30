import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'continent_rules.dart';

/// Storyboard (QCM) commencé mais pas encore fini : pièges déjà touchés,
/// pièges retirés par le joker, indice déjà pris. Gardé tant que le
/// Storyboard n'est ni trouvé ni raté : ressortir puis revenir n'efface pas
/// une erreur, et ne fait pas payer deux fois un joker.
class PictoQcmState {
  /// Places (dans l'ordre du QCM) des pièges touchés.
  final List<int> hit;

  /// Places des pièges retirés par le joker « Retirer 2 pièges ».
  final List<int> cut;
  final bool hint;

  const PictoQcmState({this.hit = const [], this.cut = const [], this.hint = false});

  static const empty = PictoQcmState();

  bool get isEmpty => hit.isEmpty && cut.isEmpty && !hint;

  PictoQcmState copyWith({List<int>? hit, List<int>? cut, bool? hint}) =>
      PictoQcmState(hit: hit ?? this.hit, cut: cut ?? this.cut, hint: hint ?? this.hint);

  Map<String, dynamic> toJson() => {'h': hit, 'c': cut, 'i': hint};

  factory PictoQcmState.fromJson(Object? j) {
    if (j is! Map) return empty;
    List<int> ints(Object? v) => [
          for (final e in (v as List?) ?? const []) if (e is num) e.toInt()
        ];
    return PictoQcmState(hit: ints(j['h']), cut: ints(j['c']), hint: j['i'] == true);
  }
}

/// Progression sur le Continent, sauvegardée à part de la v1
/// (SharedPreferences, clé [storageKey]) :
/// - état de chaque énigme écrite (clé « monde-niveau ») et de chaque pictos
///   (clé « picto:film ») : à faire / trouvée / ratée / passée ;
/// - bonus « nom rouge » joué (réussi ou non), par énigme ;
/// - Storyboards commencés (QCM : pièges touchés, joker, indice) ;
/// - zones et régions « nouvelles » (ruban NOUVELLE tant qu'elles n'ont pas
///   été visitées), zones déjà récompensées, dernière zone jouée ;
/// - bulles d'aide du premier lancement déjà vues.
class MapProgress extends ChangeNotifier {
  static const storageKey = 'pt2_map_v1';

  final Map<String, int> _results = {};
  final Map<String, int> _attempts = {};
  final Map<String, bool> _bonus = {};
  final Map<String, PictoQcmState> _qcm = {};

  /// Mini-zones fun : questions ratées par case (la case passe alors à la
  /// question suivante de sa réserve).
  final Map<String, int> _funTurn = {};
  final Set<int> newZones = {};
  final Set<int> newRegions = {};
  final Set<int> rewardedZones = {};
  final Set<int> rewardedRegions = {};
  int? lastZoneId;
  bool coachDone = false;

  /// Dernier gros plan de région ouvert (reprise au lancement), null si le
  /// joueur est revenu sur le continent.
  int? lastRegionId;

  /// Énigmes trouvées depuis la dernière pub forcée (voir ContinentAdPolicy).
  int riddlesSinceAd = 0;

  /// Outil de test de la version interne : toutes les régions et zones
  /// ouvertes (aperçu), sans toucher aux étoiles.
  bool openAll = false;

  /// Reprise de la progression v1 déjà faite (voir applyV1Migration) : elle
  /// n'a lieu qu'une fois.
  bool v1Migrated = false;

  /// Nombre d'énigmes v1 reprises (0 : nouveau joueur).
  int v1Solved = 0;

  /// Message d'accueil de la reprise pas encore montré.
  bool v1WelcomePending = false;

  /// Incrémenté à chaque changement (sert à savoir quand recalculer les règles).
  int revision = 0;

  int statusOf(String key) => _results[key] ?? RiddleStatus.todo;
  int attemptsOf(String key) => _attempts[key] ?? 0;

  /// Bonus « nom rouge » de l'énigme : null s'il n'a pas été joué.
  bool? bonusOf(String key) => _bonus[key];
  int get bonusWon => _bonus.values.where((v) => v).length;

  /// Storyboard commencé (QCM) : vide s'il n'a pas été commencé, ou s'il a
  /// été fini (trouvé ou raté : un nouvel essai repart de zéro).
  PictoQcmState qcmOf(String key) => _qcm[key] ?? PictoQcmState.empty;

  void setQcm(String key, PictoQcmState state) {
    if (state.isEmpty) {
      if (_qcm.remove(key) == null) return;
    } else {
      _qcm[key] = state;
    }
    _changed();
  }

  /// Note le résultat d'une énigme. Une énigme trouvée le reste (une
  /// relecture ou un nouvel essai raté ne lui retire jamais son étoile).
  void setStatus(String key, int status, {int? attempts}) {
    final current = statusOf(key);
    if (current == RiddleStatus.found && status != RiddleStatus.found) return;
    if (current == status && attempts == null) return;
    if (status == RiddleStatus.found || status == RiddleStatus.failed) _qcm.remove(key);
    _results[key] = status;
    if (attempts != null) _attempts[key] = attempts;
    if (status == RiddleStatus.found && current != RiddleStatus.found) riddlesSinceAd++;
    _changed();
  }

  /// Mini-zone fun : nombre de questions ratées sur cette case.
  int funTurnOf(String key) => _funTurn[key] ?? 0;

  /// Question ratée sur une case fun : la prochaine visite en montre une autre.
  void advanceFunTurn(String key) {
    _funTurn[key] = funTurnOf(key) + 1;
    _qcm.remove(key);
    _changed();
  }

  /// Reprise v1 : ces énigmes deviennent trouvées, sans faire avancer le
  /// compteur de pubs (voir applyV1Migration).
  void importFoundKeys(Iterable<String> keys) {
    for (final key in keys) {
      _results[key] = RiddleStatus.found;
      _qcm.remove(key);
    }
    _changed();
  }

  /// Fin de la reprise v1 : notée une fois pour toutes.
  void finishV1Migration({required int solved, int? lastZone}) {
    v1Migrated = true;
    v1Solved = solved;
    v1WelcomePending = solved > 0;
    if (lastZone != null) lastZoneId = lastZone;
    riddlesSinceAd = 0;
    _changed();
  }

  /// Version web de test : la reprise v1 pourra être refaite (carte d'un
  /// ancien joueur). Jamais appelée dans le vrai jeu.
  void webTestAllowV1Migration() {
    v1Migrated = false;
    v1Solved = 0;
    _changed();
  }

  /// Message d'accueil de la reprise montré.
  void clearV1Welcome() {
    if (!v1WelcomePending) return;
    v1WelcomePending = false;
    _changed();
  }

  void setBonus(String key, bool won) {
    if (_bonus.containsKey(key)) return; // un seul essai
    _bonus[key] = won;
    _changed();
  }

  void setLastZone(int zoneId) {
    if (lastZoneId == zoneId) return;
    lastZoneId = zoneId;
    _changed();
  }

  void markZonesNew(Iterable<int> ids) {
    final before = newZones.length;
    newZones.addAll(ids);
    if (newZones.length != before) _changed();
  }

  void markRegionsNew(Iterable<int> ids) {
    final before = newRegions.length;
    newRegions.addAll(ids);
    if (newRegions.length != before) _changed();
  }

  void clearNewZone(int id) {
    if (newZones.remove(id)) _changed();
  }

  void clearNewRegion(int id) {
    if (newRegions.remove(id)) _changed();
  }

  void setLastRegion(int? regionId) {
    if (lastRegionId == regionId) return;
    lastRegionId = regionId;
    _changed();
  }

  /// Une pub forcée vient d'être montrée : le compteur repart de zéro.
  void markForcedAdShown() {
    riddlesSinceAd = 0;
    _changed();
  }

  /// Vrai la première fois seulement (récompense d'une région terminée).
  bool claimRegionReward(int regionId) {
    if (!rewardedRegions.add(regionId)) return false;
    _changed();
    return true;
  }

  /// Vrai la première fois seulement (récompense de conquête d'une zone).
  bool claimZoneReward(int zoneId) {
    if (!rewardedZones.add(zoneId)) return false;
    _changed();
    return true;
  }

  void setCoachDone() {
    if (coachDone) return;
    coachDone = true;
    _changed();
  }

  void setOpenAll(bool value) {
    if (openAll == value) return;
    openAll = value;
    _changed();
  }

  /// Efface toute la progression du Continent.
  Future<void> reset() async {
    _results.clear();
    _attempts.clear();
    _bonus.clear();
    _qcm.clear();
    _funTurn.clear();
    newZones.clear();
    newRegions.clear();
    rewardedZones.clear();
    rewardedRegions.clear();
    lastZoneId = null;
    lastRegionId = null;
    riddlesSinceAd = 0;
    openAll = false;
    // Carte remise à zéro : les bulles du premier lancement reviennent.
    coachDone = false;
    // La v1 est remise à zéro en même temps (Réglages) : plus rien à reprendre,
    // la reprise reste faite.
    v1Solved = 0;
    v1WelcomePending = false;
    _changed();
    await flushSave();
  }

  // ─── Sauvegarde (même principe que GameState : écriture différée de 600 ms) ───
  Timer? _saveDebounce;

  void _changed() {
    revision++;
    notifyListeners();
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 600), flushSave);
  }

  Future<void> flushSave() async {
    _saveDebounce?.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(toJson()));
    } catch (_) {
      // Jamais bloquant.
    }
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'results': _results,
        'attempts': _attempts,
        'bonus': _bonus,
        'qcm': {for (final e in _qcm.entries) e.key: e.value.toJson()},
        'funTurn': _funTurn,
        'newZones': newZones.toList(),
        'newRegions': newRegions.toList(),
        'rewardedZones': rewardedZones.toList(),
        'rewardedRegions': rewardedRegions.toList(),
        'lastZone': lastZoneId,
        'lastRegion': lastRegionId,
        'riddlesSinceAd': riddlesSinceAd,
        'coachDone': coachDone,
        'openAll': openAll,
        'v1Migrated': v1Migrated,
        'v1Solved': v1Solved,
        'v1Welcome': v1WelcomePending,
      };

  void applyJson(Map<String, dynamic> j) {
    _results
      ..clear()
      ..addAll({
        for (final e in ((j['results'] as Map?) ?? const {}).entries)
          if (e.value is num) e.key as String: (e.value as num).toInt()
      });
    _attempts
      ..clear()
      ..addAll({
        for (final e in ((j['attempts'] as Map?) ?? const {}).entries)
          if (e.value is num) e.key as String: (e.value as num).toInt()
      });
    _bonus
      ..clear()
      ..addAll({
        for (final e in ((j['bonus'] as Map?) ?? const {}).entries)
          if (e.value is bool) e.key as String: e.value as bool
      });
    _qcm
      ..clear()
      ..addAll({
        for (final e in ((j['qcm'] as Map?) ?? const {}).entries)
          if (PictoQcmState.fromJson(e.value) case final s when !s.isEmpty) e.key as String: s
      });
    _funTurn
      ..clear()
      ..addAll({
        for (final e in ((j['funTurn'] as Map?) ?? const {}).entries)
          if (e.value is num) e.key as String: (e.value as num).toInt()
      });
    Set<int> ints(Object? v) => {for (final e in (v as List?) ?? const []) if (e is num) e.toInt()};
    newZones
      ..clear()
      ..addAll(ints(j['newZones']));
    newRegions
      ..clear()
      ..addAll(ints(j['newRegions']));
    rewardedZones
      ..clear()
      ..addAll(ints(j['rewardedZones']));
    rewardedRegions
      ..clear()
      ..addAll(ints(j['rewardedRegions']));
    lastZoneId = (j['lastZone'] as num?)?.toInt();
    lastRegionId = (j['lastRegion'] as num?)?.toInt();
    riddlesSinceAd = (j['riddlesSinceAd'] as num?)?.toInt() ?? 0;
    coachDone = j['coachDone'] == true;
    openAll = j['openAll'] == true;
    v1Migrated = j['v1Migrated'] == true;
    v1Solved = (j['v1Solved'] as num?)?.toInt() ?? 0;
    v1WelcomePending = j['v1Welcome'] == true;
    revision++;
  }

  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null) return;
      applyJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Sauvegarde illisible : on repart de zéro plutôt que de planter.
    }
  }

  /// Après une restauration Google : tout l'état en mémoire reprend la
  /// sauvegarde du disque. Sans carte sur le disque (sauvegarde venue d'une
  /// v1), la carte repart vide et la reprise v1 n'est pas encore faite.
  Future<void> reloadFromSave() async {
    _saveDebounce?.cancel();
    applyJson(const <String, dynamic>{});
    await restore();
    notifyListeners();
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    super.dispose();
  }
}

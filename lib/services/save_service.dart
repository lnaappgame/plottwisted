import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../continent/logic/map_progress.dart';
import 'welcome_offer.dart';

/// Sauvegarde locale de la progression (monde/niveau/jokers), pour que le
/// joueur retrouve exactement où il en était même après avoir complètement
/// fermé l'application. Ne persiste pas la grille en cours d'un puzzle
/// précis (lettres déjà placées) : à la réouverture, le niveau en cours
/// redémarre "propre", mais la progression (monde, niveau, jokers, paliers,
/// couleurs déjà rencontrées) est intacte.
class SaveService {
  static const _key = 'cine_devinette_save_v1';
  static const _settingsKey = 'cine_devinette_settings_v1';
  static const _enigmeKey = 'cine_devinette_enigme_v1';
  static const _defiKey = 'cine_devinette_defi_v1';
  static const _multiplayerKey = 'cine_devinette_multiplayer_v1';
  static const _streakKey = 'cine_devinette_streak_v1';

  Future<void> save(Map<String, dynamic> data) => _write(_key, data);
  Future<Map<String, dynamic>?> load() => _read(_key);

  Future<void> saveSettings(Map<String, dynamic> data) => _write(_settingsKey, data);
  Future<Map<String, dynamic>?> loadSettings() => _read(_settingsKey);

  Future<void> saveEnigme(Map<String, dynamic> data) => _write(_enigmeKey, data);
  Future<Map<String, dynamic>?> loadEnigme() => _read(_enigmeKey);

  Future<void> saveDefi(Map<String, dynamic> data) => _write(_defiKey, data);
  Future<Map<String, dynamic>?> loadDefi() => _read(_defiKey);

  Future<void> saveMultiplayer(Map<String, dynamic> data) => _write(_multiplayerKey, data);
  Future<Map<String, dynamic>?> loadMultiplayer() => _read(_multiplayerKey);

  Future<void> saveStreak(Map<String, dynamic> data) => _write(_streakKey, data);
  Future<Map<String, dynamic>?> loadStreak() => _read(_streakKey);

  // Énigme du jour (2.2.0) : sa série (distincte de la série de connexion
  // ci-dessus) et la réponse du joueur au rappel. Voir DailyRiddleState.
  static const _dailyKey = 'cine_devinette_daily_v1';
  Future<void> saveDaily(Map<String, dynamic> data) => _write(_dailyKey, data);
  Future<Map<String, dynamic>?> loadDaily() => _read(_dailyKey);

  // Classement sur l'avancée (1.0.16) : participation, dernier envoi,
  // interrupteur en cache. Volontairement hors de la sauvegarde cloud : il
  // dépend de l'identifiant Firebase de CE téléphone ; un document retrouvé
  // en ligne est repris à l'ouverture du classement (voir ProgressLeaderboard).
  static const _progressLeaderboardKey = 'cine_devinette_progress_leaderboard_v1';
  Future<void> saveProgressLeaderboard(Map<String, dynamic> data) => _write(_progressLeaderboardKey, data);
  Future<Map<String, dynamic>?> loadProgressLeaderboard() => _read(_progressLeaderboardKey);

  // ─── Sauvegarde/restauration groupée (voir CloudSyncService) — un seul
  // document Firestore contenant une copie de toutes les clés locales, pour
  // retrouver sa progression sur un nouvel appareil. ───
  static const Map<String, String> _toutesLesCles = {
    'save': _key,
    'settings': _settingsKey,
    'enigme': _enigmeKey,
    'defi': _defiKey,
    'multiplayer': _multiplayerKey,
    'streak': _streakKey,
    // Continent (étude de migration § 4.4) : la progression sur la carte. Une
    // v1 qui restaure cette sauvegarde ignore cette clé.
    'map': MapProgress.storageKey,
    // Énigme du jour (2.2.0) : la série et le rappel. Les versions d'avant
    // ignorent cette clé.
    'daily': _dailyKey,
    // Offre de bienvenue (2.2.0) : montrée quand, et achetée. Chez Apple, le pack est un consommable : il ne revient
    // jamais par « Restaurer les achats », et cette section est la seule trace de l'achat sur un autre téléphone.
    // Fusionnée à la restauration, jamais écrasée (voir [mergeWelcomeOffer]). Les versions d'avant l'ignorent.
    'offer': WelcomeOffer.storageKey,
  };

  /// L'état de l'offre de bienvenue après une restauration : celui de ce téléphone [local] et celui de la copie
  /// [remote] réunis. Un achat n'est jamais oublié (`owned` vrai d'un côté ou de l'autre) et l'offre ne repart pas de
  /// zéro (`shownAt` : la date la plus ancienne des deux). Une copie sans cette section (version d'avant, ou joueur
  /// qui n'a jamais vu l'offre) laisse l'état de ce téléphone tel quel : sur iPhone, l'oublier ferait reproposer, et
  /// payer une 2e fois, un pack déjà acheté ici. En contrepartie, un autre compte lié sur ce téléphone hérite au pire
  /// d'une offre « déjà vue » ou « déjà achetée » : elle ne lui est pas proposée, il ne paie rien.
  static Map<String, dynamic> mergeWelcomeOffer(Map<String, dynamic>? local, Object? remote) {
    int? at(Object? m) => m is Map && m['shownAt'] is num ? (m['shownAt'] as num).toInt() : null;
    bool owned(Object? m) => m is Map && m['owned'] == true;
    final times = [at(local), at(remote)].whereType<int>();
    return {
      ...?local,
      'v': 1,
      'shownAt': times.isEmpty ? null : times.reduce((a, b) => a < b ? a : b),
      'owned': owned(local) || owned(remote),
    };
  }

  /// Les stocks de jokers de la partie (`save`), tels qu'ils sont sauvegardés.
  static const jokerStockKeys = [
    'revealCount',
    'eliminateCount',
    'actorCount',
    'characterCount',
    'hintCount',
    'revealWordCount',
    'redJokerCount',
    'skipJokerCount',
  ];

  /// La partie restaurée [remote], avec pour chaque joker le plus grand des deux stocks (ce téléphone [local] ou la
  /// copie). Décision de PT prime du 22/12 : la restauration remplace la partie de ce téléphone sans confirmation, et
  /// des jokers achetés ici (packs, offre de bienvenue, qui ne se rachète pas) ne doivent pas disparaître. Tout le
  /// reste vient de la copie.
  static Map<String, dynamic> mergeJokerStocks(Map<String, dynamic>? local, Map<dynamic, dynamic> remote) {
    final out = <String, dynamic>{for (final e in remote.entries) '${e.key}': e.value};
    if (local == null) return out;
    for (final k in jokerStockKeys) {
      final here = local[k];
      final there = out[k];
      if (here is int && (there is! int || here > there)) out[k] = here;
    }
    return out;
  }

  Future<Map<String, dynamic>> readAllForBackup() async {
    final result = <String, dynamic>{};
    for (final entry in _toutesLesCles.entries) {
      final data = await _read(entry.value);
      if (data != null) result[entry.key] = data;
    }
    return result;
  }

  Future<void> writeAllFromBackup(Map<String, dynamic> backup) async {
    for (final entry in _toutesLesCles.entries) {
      final data = backup[entry.key];
      if (entry.key == 'offer') {
        final local = await _read(entry.value);
        if (data is Map || local != null) await _write(entry.value, mergeWelcomeOffer(local, data));
        continue;
      }
      if (entry.key == 'save' && data is Map) {
        await _write(entry.value, mergeJokerStocks(await _read(entry.value), data));
        continue;
      }
      if (data is Map) {
        await _write(entry.value, Map<String, dynamic>.from(data));
      }
    }
    // Copie sans énigme du jour (écrite par une version d'avant, ou par un joueur qui n'en a jamais trouvé) : la
    // série de ce téléphone est effacée. Sinon elle passait dans le compte restauré, puis partait dans sa copie en
    // ligne à la sauvegarde suivante (relecture 2.2.0, constat 3).
    if (backup['daily'] is! Map) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_dailyKey);
    }
    // Sauvegarde venue d'une v1 (sans carte) : la carte de cet appareil ne
    // correspond plus à la progression restaurée. Elle est effacée, puis
    // recalculée par la reprise (voir runV1Reprise).
    if (backup['map'] is! Map) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(MapProgress.storageKey);
    }
  }

  Future<void> _write(String key, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(data));
  }

  Future<Map<String, dynamic>?> _read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}

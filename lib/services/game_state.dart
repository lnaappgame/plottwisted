import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../data/puzzles_data.dart';
import '../models/daily_wheel.dart';
import '../models/joker.dart';
import '../models/puzzle.dart';
import 'ad_service.dart';
import 'analytics_service.dart';
import 'advent_calendar.dart';
import 'app_settings.dart';
import 'consent_flow.dart';
import 'halloween_event.dart';
import 'save_service.dart';
import 'welcome_jokers.dart';

/// Traduit pour l'affichage un libellé de joker renvoyé par
/// [GameState.grantMinorJoker]/[GameState.grantMajorJoker] (toujours en
/// français en interne — ce sont ces valeurs précises que leurs switch
/// utilisent pour savoir quel compteur incrémenter, donc jamais changées).
String jokerLabelFor(String frLabel, String locale) {
  if (locale != 'en') return frLabel;
  const map = {
    'Révéler': 'Reveal',
    'Éliminer': 'Eliminate',
    'Personnage': 'Character',
    'Personnage (rouge)': 'Character (red)',
    'Acteur': 'Actor',
    'Indice': 'Hint',
    'Révéler un mot': 'Reveal a word',
  };
  return map[frLabel] ?? frLabel;
}

String normalize(String input) {
  const withAccents = 'ÀÂÄÉÈÊËÎÏÔÖÙÛÜÇàâäéèêëîïôöùûüç';
  const withoutAccents = 'AAAEEEEIIOOUUUCaaaeeeeiioouuuc';
  var result = input.toUpperCase();
  var withAccentsUpper = withAccents.toUpperCase();
  for (var i = 0; i < withAccentsUpper.length; i++) {
    result = result.replaceAll(withAccentsUpper[i], withoutAccents[i].toUpperCase());
  }
  return result;
}

class GameState extends ChangeNotifier implements TitleGrid {
  final AdService adService;
  final SaveService saveService;
  final AnalyticsService analytics;
  final AppSettings settings;
  final Random _rng = Random();

  /// Temps de jeu au premier plan (secondes), pour `tutorial_complete {seconds}`.
  final int Function() _playSeconds;

  GameState(
      {required this.adService,
      required this.saveService,
      required this.settings,
      AnalyticsService? analytics,
      int Function()? playSeconds})
      : analytics = analytics ?? AnalyticsService(),
        _playSeconds = playSeconds ?? (() => ForegroundClock.instance.seconds) {
    settings.addListener(_onSettingsChanged);
  }

  // Langue du contenu affiché (pitch, en-tête, noms, réponse). Elle suit le
  // réglage dès qu'il change (voir _onSettingsChanged) : laisser le niveau en
  // cours dans l'ancienne langue donnait un écran mi-français mi-anglais.
  String locale = 'fr';

  void _onSettingsChanged() {
    final next = settings.locale;
    if (next == locale) return;
    if (!puzzleLoaded) {
      locale = next;
      return;
    }
    // Même réponse dans les deux langues (ou niveau déjà trouvé, grille plus
    // affichée) : on garde la grille commencée et on ne change que les textes.
    if (hasPendingSolve || normalize(currentPuzzle.answerFor(locale)) == normalize(currentPuzzle.answerFor(next))) {
      locale = next;
      p1Colors = _shownColors('p1', p1Colors);
      p2Colors = _shownColors('p2', p2Colors);
      if (hintRevealed) revealedHintText = _hintText();
      notifyListeners();
      return;
    }
    // Sinon, nouvelle grille dans la nouvelle langue. Les jokers joués sur les
    // noms et l'indice restent acquis ; ceux joués sur les lettres de
    // l'ancienne réponse ne peuvent pas être reportés.
    final keptP1 = p1Colors, keptP2 = p2Colors, keptHint = hintRevealed;
    final keptStart = levelStartTime, keptAds = adsWatchedThisLevel, keptRedAd = redJokerAdWatchedThisLevel;
    final keptJokers = jokersUsed;
    _quietLoad = true; // même niveau dans l'autre langue : pas un nouveau départ
    loadPuzzle();
    _quietLoad = false;
    jokersUsed = keptJokers;
    p1Colors = _shownColors('p1', keptP1);
    p2Colors = _shownColors('p2', keptP2);
    hintRevealed = keptHint;
    if (keptHint) revealedHintText = _hintText();
    levelStartTime = keptStart;
    adsWatchedThisLevel = keptAds;
    redJokerAdWatchedThisLevel = keptRedAd;
    notifyListeners();
  }

  // ─── Sauvegarde ───
  // Toute mutation d'état passe par notifyListeners() : on en profite pour
  // déclencher une sauvegarde débounced (au plus une écriture disque toutes
  // les 600ms), plutôt que d'ajouter un appel de sauvegarde à chaque endroit
  // qui modifie l'état.
  Timer? _saveDebounce;
  bool _restoring = false;

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (_restoring) return;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 600), flushSave);
  }

  Future<void> flushSave() async {
    _saveDebounce?.cancel();
    await saveService.save(toJson());
  }

  // Navigation v1 écrite sur le disque : la copie figée pendant le mode énigme
  // seule (voir [_v1Nav]), sinon l'état courant.
  Map<String, dynamic> toJson() => {
        'worldIndex': v1WorldIndex,
        'currentLevelNumber': _v1Nav?.currentLevelNumber ?? currentLevelNumber,
        'remainingLevels': v1RemainingLevels,
        'revealCount': revealCount,
        'eliminateCount': eliminateCount,
        'actorCount': actorCount,
        'characterCount': characterCount,
        'hintCount': hintCount,
        'revealWordCount': revealWordCount,
        'redJokerCount': redJokerCount,
        'skipJokerCount': skipJokerCount,
        'minorMilestoneCount': minorMilestoneCount,
        'majorMilestoneCount': majorMilestoneCount,
        'colorsSeen': colorsSeen.toList(),
        'orangeIntroShown': orangeIntroShown,
        'violetIntroShown': violetIntroShown,
        'gameStarted': _v1Nav?.gameStarted ?? gameStarted,
        'isAdFree': adService.isAdFree,
        'adFreeUntil': adService.adFreeUntil?.toIso8601String(),
        'worldChoiceReserve': worldChoiceReserve,
        'worldChoiceFrontier': _worldChoiceFrontier,
        'worldChoicesExhausted': _worldChoicesExhausted,
        'worldsPlayedHistory': v1WorldsPlayed.toList(),
        'allWorldsCompleted': allWorldsCompleted,
        'allWorldsCompletedAtMax': _allWorldsCompletedAtMax,
        'solvedPending': v1SolvedPending,
        'revealWordNerfExplained': revealWordNerfExplained,
        'level': _v1Nav != null ? _v1Nav!.level : _levelJson(),
        'postponedLevels': _postponedLevels,
        'wheelFreeSpinDay': wheelFreeSpinDay,
        'wheelAdSpinDay': wheelAdSpinDay,
        'halloween': halloween.toJson(),
        'advent': advent.toJson(),
      };

  // ─── Events (Halloween, calendrier de l'Avent) ───
  // Leur état vit dans la même sauvegarde (et la même sauvegarde cloud) que
  // le jeu principal, dont ils alimentent le stock de jokers.
  late final HalloweenEvent halloween = HalloweenEvent(this);
  late final AdventCalendar advent = AdventCalendar(this);

  /// Appelé par [halloween] et [advent] à chaque changement (sauvegarde +
  /// affichage).
  void eventChanged() => notifyListeners();

  // ─── Niveau en cours ───
  // Sauvegardé avec le reste : rouvrir l'app en plein niveau retrouve la
  // grille, les lettres éliminées, les noms recolorés et l'indice. Sans ça,
  // les jokers joués sur le niveau étaient perdus à la fermeture de l'app.
  // Lu au démarrage, appliqué au premier chargement de ce même niveau.
  Map<String, dynamic>? _savedLevel;

  // Niveaux laissés de côté par « Passer, j'y reviendrai », avec leur état au
  // moment où le joueur les a quittés (même format que [_levelJson], indexé
  // par 'monde-niveau'). Sans ça, un joker joué sur un niveau passé (un mot
  // révélé, un nom recoloré...) était perdu quand le joueur y revenait.
  Map<String, Map<String, dynamic>> _postponedLevels = {};

  Map<String, dynamic>? _levelJson() {
    if (!puzzleLoaded) return _savedLevel; // pas encore rechargé : on garde l'état lu au démarrage
    if (hasPendingSolve) return null;
    return {
      'key': '$worldIndex-$currentLevelNumber',
      'answer': slots.map((s) => s.char).join(),
      'pool': [
        for (final t in pool) [t.letter, t.used, t.eliminated, t.consumed]
      ],
      'guess': guess,
      'lockedSlots': lockedSlots.toList(),
      'lockedWords': lockedWords.toList(),
      'p1Colors': [for (final c in p1Colors) c.name],
      'p2Colors': [for (final c in p2Colors) c.name],
      'hintRevealed': hintRevealed,
      'failStreak': failStreak,
      'adsWatched': adsWatchedThisLevel,
      'redAdWatched': redJokerAdWatchedThisLevel,
      'attempts': attemptRows,
      'jokersUsed': [for (final k in jokersUsed) k.name],
    };
  }

  void _applySavedLevel(Map<String, dynamic> saved) {
    List<NameColor>? colorsOf(Object? value) {
      final names = (value as List?)?.whereType<String>().toList();
      if (names == null || names.isEmpty) return null;
      final byName = NameColor.values.asNameMap();
      if (names.any((n) => !byName.containsKey(n))) return null;
      return [for (final n in names) byName[n]!];
    }

    p1Colors = _shownColors('p1', colorsOf(saved['p1Colors']) ?? p1Colors);
    p2Colors = _shownColors('p2', colorsOf(saved['p2Colors']) ?? p2Colors);
    if (saved['hintRevealed'] == true) {
      hintRevealed = true;
      revealedHintText = _hintText();
    }
    failStreak = saved['failStreak'] as int? ?? failStreak;
    adsWatchedThisLevel = saved['adsWatched'] as int? ?? adsWatchedThisLevel;
    redJokerAdWatchedThisLevel = saved['redAdWatched'] as bool? ?? redJokerAdWatchedThisLevel;
    final byName = JokerKind.values.asNameMap();
    jokersUsed = [
      for (final n in (saved['jokersUsed'] as List?) ?? const [])
        if (byName[n] case final kind?) kind
    ];

    // La grille n'est reprise que si la réponse n'a pas changé entre-temps
    // (autre langue, contenu corrigé par une mise à jour).
    if (saved['answer'] != slots.map((s) => s.char).join()) return;
    try {
      final savedPool = [
        for (final t in saved['pool'] as List)
          LetterTile(
              letter: (t as List)[0] as String,
              used: t[1] as bool,
              eliminated: t[2] as bool,
              consumed: t[3] as bool)
      ];
      final savedGuess = [for (final g in saved['guess'] as List) g as int?];
      if (savedGuess.length != slots.length) return;
      if (savedGuess.any((g) => g != null && (g < 0 || g >= savedPool.length))) return;
      final savedLockedSlots = (saved['lockedSlots'] as List).cast<int>().toSet();
      final savedLockedWords = (saved['lockedWords'] as List).cast<int>().toSet();
      final savedAttempts = [
        for (final row in (saved['attempts'] as List?) ?? const []) [for (final ok in row as List) ok == true]
      ];
      attemptRows = savedAttempts;
      pool = savedPool;
      guess = savedGuess;
      lockedSlots = savedLockedSlots;
      lockedWords = {...savedLockedWords, ..._punctuationOnlyWords()};
      cursorIndex = _firstEmptySlotFrom(0);
    } catch (_) {
      // Sauvegarde illisible : on garde la grille neuve.
    }
  }

  /// Recharge l'état depuis la sauvegarde locale, après une restauration
  /// cloud : sans ça, la sauvegarde automatique à la fermeture de l'app
  /// réécrivait l'ancien état encore en mémoire par-dessus les données
  /// restaurées. Le niveau en cours est rechargé à l'entrée dans le jeu.
  Future<void> reloadFromSave() async {
    _saveDebounce?.cancel(); // une sauvegarde déjà programmée écrirait l'ancien état
    puzzleLoaded = false;
    await restore();
    notifyListeners();
  }

  /// Charge la sauvegarde existante, s'il y en a une. À appeler au
  /// démarrage, avant que l'UI ne soit affichée (ou via [reloadFromSave]).
  Future<void> restore() async {
    // Une sauvegarde relue (lancement, restauration Google) remplace tout : la
    // copie v1 figée d'un mode énigme seule ne vaut plus.
    _v1Nav = null;
    singleMode = false;
    final data = await saveService.load();
    if (data == null) return;
    _restoring = true;
    worldIndex = data['worldIndex'] as int? ?? worldIndex;
    currentLevelNumber = data['currentLevelNumber'] as int? ?? currentLevelNumber;
    remainingLevels = (data['remainingLevels'] as List?)?.cast<int>() ?? remainingLevels;
    revealCount = data['revealCount'] as int? ?? revealCount;
    eliminateCount = data['eliminateCount'] as int? ?? eliminateCount;
    actorCount = data['actorCount'] as int? ?? actorCount;
    characterCount = data['characterCount'] as int? ?? characterCount;
    hintCount = data['hintCount'] as int? ?? hintCount;
    revealWordCount = data['revealWordCount'] as int? ?? revealWordCount;
    redJokerCount = data['redJokerCount'] as int? ?? redJokerCount;
    skipJokerCount = data['skipJokerCount'] as int? ?? skipJokerCount;
    minorMilestoneCount = data['minorMilestoneCount'] as int? ?? minorMilestoneCount;
    majorMilestoneCount = data['majorMilestoneCount'] as int? ?? majorMilestoneCount;
    final savedColors = (data['colorsSeen'] as List?)?.cast<String>();
    if (savedColors != null) {
      colorsSeen
        ..clear()
        ..addAll(savedColors);
    }
    orangeIntroShown = data['orangeIntroShown'] as bool? ?? orangeIntroShown;
    violetIntroShown = data['violetIntroShown'] as bool? ?? violetIntroShown;
    gameStarted = data['gameStarted'] as bool? ?? gameStarted;
    adService.isAdFree = data['isAdFree'] as bool? ?? adService.isAdFree;
    final savedAdFreeUntil = data['adFreeUntil'] as String?;
    if (savedAdFreeUntil != null) adService.adFreeUntil = DateTime.tryParse(savedAdFreeUntil);
    worldChoiceReserve = data['worldChoiceReserve'] as int?;
    _worldChoiceFrontier = data['worldChoiceFrontier'] as int? ?? _worldChoiceFrontier;
    _worldChoicesExhausted = data['worldChoicesExhausted'] as bool? ?? _worldChoicesExhausted;
    allWorldsCompleted = data['allWorldsCompleted'] as bool? ?? allWorldsCompleted;
    _allWorldsCompletedAtMax = data['allWorldsCompletedAtMax'] as int? ?? _allWorldsCompletedAtMax;
    final savedWorldsPlayed = (data['worldsPlayedHistory'] as List?)?.cast<int>();
    if (savedWorldsPlayed != null) {
      worldsPlayedHistory = savedWorldsPlayed.toSet();
    } else if (worldIndex > 0) {
      // Sauvegarde antérieure à ce compteur : un joueur déjà avancé ne doit
      // pas se retrouver traité comme un nouveau joueur (paliers pubs
      // réduites) — on reconstitue un historique linéaire équivalent à sa
      // progression actuelle plutôt que de repartir de zéro.
      worldsPlayedHistory = List.generate(worldIndex, (i) => i + 1).toSet();
    }
    // Filet de sécurité : une sauvegarde corrompue, ou une mise à jour de
    // contenu qui renumérote/retire un monde ou réduit son nombre de
    // niveaux, ne doit jamais planter l'app au démarrage (currentWorld /
    // loadPuzzle indexent sans autre vérification) — on retombe sur le
    // tout début plutôt que de laisser worldIndex/currentLevelNumber
    // pointer dans le vide.
    final worldExiste = worldIndex == 0 || kWorlds.any((w) => w.number == worldIndex);
    final niveauxDuMonde = worldExiste ? currentWorld.puzzles.length : 0;
    if (!worldExiste || currentLevelNumber < 1 || currentLevelNumber > niveauxDuMonde) {
      worldIndex = 0;
      currentLevelNumber = 1;
      remainingLevels = List.generate(kTutorialPuzzles.length, (i) => i + 1);
    }
    // puzzleLoaded reste faux : le niveau en cours sera rechargé à l'entrée
    // dans le jeu, puis complété par son état sauvegardé (voir _savedLevel).
    // Sauf s'il avait déjà été trouvé sans que « SUIVANT » soit touché :
    // on le recharge ici (avant tout affichage) pour que l'écran de jeu
    // rouvre directement sa page de révélation (voir hasPendingSolve).
    _solvedPendingKey = data['solvedPending'] as String?;
    revealWordNerfExplained = data['revealWordNerfExplained'] as bool? ?? revealWordNerfExplained;
    final savedLevel = data['level'];
    _savedLevel = savedLevel is Map ? savedLevel.cast<String, dynamic>() : null;
    final savedPostponed = data['postponedLevels'];
    _postponedLevels = savedPostponed is Map
        ? {
            for (final e in savedPostponed.entries)
              if (e.value is Map) e.key as String: (e.value as Map).cast<String, dynamic>()
          }
        : {};
    wheelFreeSpinDay = data['wheelFreeSpinDay'] as String?;
    wheelAdSpinDay = data['wheelAdSpinDay'] as String?;
    halloween.restore(data['halloween']);
    advent.restore(data['advent']);
    final migrated = _unblockAfterNewWorlds();
    if (hasPendingSolve) {
      _quietLoad = true; // rechargé pour sa page de révélation : pas un nouveau départ
      loadPuzzle();
      _quietLoad = false;
    }
    _restoring = false;
    if (migrated) await flushSave();
  }

  /// Débloque les joueurs touchés par l'ancien calcul du monde suivant
  /// (corrigé le 13/11/2026) : ayant fini tout le contenu d'une version, ils
  /// se retrouvaient, après une mise à jour ajoutant des mondes, soit à
  /// REJOUER un monde déjà fini, soit sur la page « prochainement » sans que
  /// les nouveaux mondes leur soient proposés. On les renvoie à l'écran de
  /// choix, qui propose désormais les deux mondes après le plus haut ouvert.
  /// Retourne vrai si la sauvegarde a été modifiée.
  bool _unblockAfterNewWorlds() {
    if (!allWorldsCompleted || worldIndex == 0) return false;
    if (_highestWorldPlayed >= _maxWorldNumber) return false; // rien de neuf
    final replaying = worldIndex <= _allWorldsCompletedAtMax; // monde fini rejoué
    final blocked = _maxWorldNumber <= _allWorldsCompletedAtMax; // « prochainement » à tort
    if (!replaying && !blocked) return false;
    allWorldsCompleted = false;
    _worldChoicesExhausted = false;
    worldChoiceReserve = null;
    remainingLevels = [];
    _solvedPendingKey = null;
    _savedLevel = null;
    _postponedLevels = {};
    puzzleLoaded = false;
    return true;
  }

  /// Plus aucun monde à proposer alors qu'aucun niveau ne reste : tout le
  /// contenu est fini. Sans notification (appelé pendant la construction de
  /// l'écran de jeu) ; la page « prochainement » lit ces champs directement.
  void markAllContentCompleted() {
    allWorldsCompleted = true;
    _allWorldsCompletedAtMax = _maxWorldNumber;
    flushSave();
  }

  /// Ajoute les jokers d'un [JokerGrant] (achat boutique, récompense, etc.).
  void grantJokers({
    int reveal = 0,
    int eliminate = 0,
    int actor = 0,
    int character = 0,
    int hint = 0,
    int redJoker = 0,
    int skip = 0,
  }) {
    revealCount += reveal;
    eliminateCount += eliminate;
    actorCount += actor;
    characterCount += character;
    hintCount += hint;
    redJokerCount += redJoker;
    skipJokerCount += skip;
    notifyListeners();
  }

  // ─── Navigation ───
  int worldIndex = 0;
  List<int> remainingLevels = [];
  int currentLevelNumber = 1;
  late Puzzle currentPuzzle;

  // Mondes réels (hors tutoriel) déjà joués au moins une fois — sert à faire
  // varier la fréquence des pubs forcées selon l'ancienneté du joueur (voir
  // [mustShowForcedAd]). Un Set plutôt qu'un simple compteur : robuste si un
  // monde est un jour rejouable sans compter une deuxième fois.
  Set<int> worldsPlayedHistory = {};
  int get worldsPlayedCount => worldsPlayedHistory.length;

  GameWorld get currentWorld => worldIndex == 0
      ? GameWorld(number: 0, categoryLabel: 'Tutoriel', categoryLabelUs: 'Tutorial', puzzles: kTutorialPuzzles)
      // orElse en filet de sécurité : ne doit normalement jamais servir
      // (voir la validation dans restore()), mais un monde inexistant ne
      // doit jamais planter l'app plutôt que de simplement mal s'afficher.
      : kWorlds.firstWhere((w) => w.number == worldIndex, orElse: () => kWorlds.first);
  bool get inTutorial => worldIndex == 0;

  String get difficultyLabel => inTutorial ? 'Tutoriel' : (kDifficultyPattern[currentLevelNumber] ?? '');
  String difficultyLabelFor(String loc) =>
      loc == 'en' ? (inTutorial ? 'Tutorial' : (kDifficultyPatternUs[currentLevelNumber] ?? '')) : difficultyLabel;
  String get levelTitle =>
      singleMode && singleTitle != null ? singleTitle! : 'Monde ${currentWorld.number}-$currentLevelNumber';
  String levelTitleFor(String loc) {
    if (singleMode && singleTitle != null) return loc == 'en' ? (singleTitleUs ?? singleTitle!) : singleTitle!;
    return loc == 'en' ? 'World ${currentWorld.number}-$currentLevelNumber' : levelTitle;
  }

  // ─── Mode « énigme seule » (Continent) ───
  // La carte lance une énigme précise (monde, niveau) sans passer par le
  // parcours de mondes de la v1 : ni enterWorld(), ni choix du monde suivant,
  // ni advanceAfterSolve(). Jokers, pubs récompensées et révélation restent
  // ceux de la v1. Non sauvegardé : au lancement, l'app repart de la carte.
  bool singleMode = false;
  String? singleTitle;
  String? singleTitleUs;

  // ─── Navigation v1 figée (étude de migration § 4.2) ───
  // Le mode énigme seule réutilise les champs de navigation de la v1 (monde,
  // niveau, file, révélation en attente, grille). Pour que la sauvegarde v1
  // reste intacte, une copie en est prise à l'entrée dans ce mode : [toJson]
  // écrit cette copie, et [leaveSingle] la remet en place. Une v1 (build de
  // secours, téléphone resté en v1, restauration Google), la reprise sur la
  // carte et le classement relisent donc toujours la vraie progression v1.
  _V1Nav? _v1Nav;

  /// Navigation v1 telle qu'elle est sauvegardée (jamais celle d'une énigme
  /// jouée sur la carte).
  int get v1WorldIndex => _v1Nav?.worldIndex ?? worldIndex;
  int get v1CurrentLevel => _v1Nav?.currentLevelNumber ?? currentLevelNumber;
  List<int> get v1RemainingLevels => _v1Nav?.remainingLevels ?? remainingLevels;
  Set<int> get v1WorldsPlayed => _v1Nav?.worldsPlayed ?? worldsPlayedHistory;
  String? get v1SolvedPending => _v1Nav != null ? _v1Nav!.solvedPending : _solvedPendingKey;
  bool get v1HasPendingSolve {
    final nav = _v1Nav;
    if (nav == null) return hasPendingSolve;
    return nav.solvedPending != null && nav.solvedPending == '${nav.worldIndex}-${nav.currentLevelNumber}';
  }

  /// Version web de test : une fausse partie v1 (les [worldsDone] premiers
  /// mondes finis, puis [levelsInNext] niveaux du suivant), pour montrer la
  /// carte d'un ancien joueur. Jamais appelée dans le vrai jeu.
  Future<void> webTestSetV1Progress({int worldsDone = 12, int levelsInNext = 2}) async {
    final numbers = [for (final w in kWorlds) w.number]..sort();
    final next = numbers[worldsDone];
    _v1Nav = null;
    singleMode = false;
    worldsPlayedHistory = {...numbers.take(worldsDone), next};
    worldIndex = next;
    currentLevelNumber = levelsInNext + 1;
    remainingLevels = [for (var l = levelsInNext + 1; l <= 10; l++) l];
    _solvedPendingKey = null;
    _savedLevel = null;
    puzzleLoaded = false;
    gameStarted = true;
    await flushSave();
    notifyListeners();
  }

  /// Reprise v1 sur la carte (étude § 4.1, règle 4) : la grille du niveau v1
  /// en cours (lettres posées, jokers joués) est aussi rangée avec les niveaux
  /// mis de côté, pour que l'énigme de la carte de même clé la retrouve. La
  /// grille v1 elle-même reste en place.
  void shareV1GridWithMap() {
    final saved = _savedLevel;
    final key = saved?['key'];
    if (saved == null || key is! String) return;
    _postponedLevels.putIfAbsent(key, () => Map.of(saved));
  }

  /// Charge l'énigme [level] du monde [world] en mode énigme seule. Si
  /// [alreadySolved], l'écran de jeu rouvre directement sa révélation
  /// (relecture d'une énigme déjà trouvée).
  void startSingle(int world, int level, {String? title, String? titleUs, bool alreadySolved = false}) {
    stashSingle();
    // Première énigme de la carte depuis la navigation v1 : on la fige.
    _v1Nav ??= _V1Nav(
      worldIndex: worldIndex,
      currentLevelNumber: currentLevelNumber,
      remainingLevels: List.of(remainingLevels),
      solvedPending: _solvedPendingKey,
      level: _levelJson(),
      worldsPlayed: Set.of(worldsPlayedHistory),
      gameStarted: gameStarted,
    );
    singleMode = true;
    singleTitle = title;
    singleTitleUs = titleUs;
    gameStarted = true;
    worldIndex = world;
    currentLevelNumber = level;
    remainingLevels = [level];
    _solvedPendingKey = alreadySolved ? '$world-$level' : null;
    loadPuzzle();
  }

  /// Garde l'état de l'énigme seule en cours (lettres posées, noms recolorés,
  /// indice) pour le lui rendre si le joueur y revient.
  void stashSingle() {
    if (!singleMode || !puzzleLoaded) return;
    final state = _levelJson();
    if (state != null) _postponedLevels[state['key'] as String] = state;
  }

  /// Révélation quittée (« Énigme suivante » ou « Retour à la carte ») : la
  /// révélation n'est plus en attente.
  void finishSingle() {
    _solvedPendingKey = null;
    notifyListeners();
  }

  /// Retour à la carte : l'énigme en cours est mise de côté, et la navigation
  /// v1 figée reprend sa place.
  void leaveSingle() {
    stashSingle();
    singleMode = false;
    final nav = _v1Nav;
    if (nav != null) {
      _v1Nav = null;
      worldIndex = nav.worldIndex;
      currentLevelNumber = nav.currentLevelNumber;
      remainingLevels = List.of(nav.remainingLevels);
      _solvedPendingKey = nav.solvedPending;
      worldsPlayedHistory = Set.of(nav.worldsPlayed);
      gameStarted = nav.gameStarted;
      // La grille v1 sera rechargée au prochain chargement de son niveau.
      _savedLevel = nav.level;
      puzzleLoaded = false;
    }
    notifyListeners();
  }

  // ─── Grille de réponse ───
  List<AnswerSlot> slots = [];
  List<int?> guess = [];
  List<LetterTile> pool = [];
  List<List<int>> wordRanges = [];
  Set<int> lockedWords = {};
  // Cases remplies par un joker (Révéler, ou Révéler un mot sur une réponse
  // à un seul mot) : verrouillées individuellement, indépendamment du
  // verrouillage par mot complet — une lettre gagnée via joker reste visible
  // jusqu'à la fin du niveau, même après une mauvaise réponse.
  Set<int> lockedSlots = {};
  int cursorIndex = -1;

  // ─── Couleurs des noms du pitch ───
  // Pour chaque nom, ses deux dernières couleurs (couleur de départ, puis une
  // par joker utilisé, la plus ancienne étant chassée au-delà de deux) : le
  // pitch affiche les deux, et la plus récente fait foi pour toutes les
  // règles (joker rouge sur un orange, "déjà de cette couleur"...).
  List<NameColor> p1Colors = [NameColor.red];
  List<NameColor> p2Colors = [NameColor.red];
  NameColor get p1State => p1Colors.last;
  NameColor get p2State => p2Colors.last;
  NameColor? activeNameJoker; // joker "Acteur" ou "Personnage" armé

  // ─── Jokers ───
  // Mineurs : Révéler / Éliminer / Personnage. Majeurs : Acteur / Indice /
  // Révéler un mot (paliers de récompense — voir grantMinorJoker/grantMajorJoker).
  int revealCount = 0;
  int eliminateCount = 0;
  int actorCount = 0;
  int characterCount = 0;
  int hintCount = 0;
  int revealWordCount = 0;
  bool hintRevealed = false;

  // Joker rouge : débloque un nom ORANGE en le faisant passer en rouge (les
  // jokers classiques Acteur/Personnage prennent ensuite le relais, comme
  // pour n'importe quel nom rouge). Trois façons de l'obtenir : pub garantie
  // (1 fois par niveau concerné), top 10% mondial de L'énigme de la semaine,
  // ou achat en boutique. Le violet, lui, se débloque déjà normalement avec
  // les jokers classiques — aucun traitement spécial nécessaire.
  int redJokerCount = 0;
  bool redJokerAdWatchedThisLevel = false; // remis à zéro à chaque nouveau niveau, non persisté

  // Joker "Passer définitivement" (achat boutique uniquement) : résout le
  // niveau en cours comme si le joueur avait trouvé la réponse lui-même.
  int skipJokerCount = 0;

  int minorMilestoneCount = 0; // cycle Révéler → Éliminer → Personnage au palier niveau 5 ET fin de monde
  int majorMilestoneCount = 0; // cycle Acteur → Indice → Révéler un mot au palier fin de monde
  int adsWatchedThisLevel = 0; // 80/20 mineur/majeur la 1ère pub du niveau, 60/40 ensuite

  // ─── Pub ───
  DateTime levelStartTime = DateTime.now();
  Duration lastSolveDuration = Duration.zero;

  // ─── Partage façon Wordle ───
  // Une ligne par validation (un booléen par mot du titre : juste ou non) et
  // les jokers joués sur le niveau, dans l'ordre. Sauvegardés avec le niveau.
  List<List<bool>> attemptRows = [];
  List<JokerKind> jokersUsed = [];
  bool solvedWithSkip = false;

  /// Niveau trouvé du premier coup, sans joker, hors tutoriel et après le
  /// premier monde : un bon moment pour la demande d'avis store.
  bool get isHappySolve =>
      !inTutorial && worldIndex >= 2 && attemptRows.length == 1 && jokersUsed.isEmpty && !solvedWithSkip;

  /// Le niveau 1-5 vient d'être terminé (1.0.16) : autre bon moment pour la
  /// demande d'avis store, en plus de l'énigme trouvée du premier coup et des
  /// 3 jours de suite. Le plafond (2 par installation) et le tutoriel sont
  /// gérés par [AppSettings.consumeReviewRequestPending].
  bool get isLevel15End => !inTutorial && worldIndex == 1 && currentLevelNumber == 5;

  // ─── Tutoriel ───
  bool orangeIntroShown = false;
  bool violetIntroShown = false;
  bool orangeIntroPending = false;
  bool violetIntroPending = false;
  final Set<String> colorsSeen = {'green', 'red', 'blue'};

  // ─── Notifications ponctuelles à consommer par l'UI ───
  String? pendingMinorJokerLabel;
  String? revealedHintText; // texte de l'indice affiché en permanence sous le pitch

  // ─── Échecs ───
  int failStreak = 0;
  bool adCloseExplained = false; // affiche le toast d'explication une seule fois

  // « Révéler un mot » sur un titre d'un seul mot ne dévoile qu'un tiers des
  // lettres : le joueur en est prévenu (avec possibilité d'annuler) la
  // première fois seulement.
  bool revealWordNerfExplained = false;

  /// Titre d'un seul mot : « Révéler un mot » n'en dévoile qu'environ un tiers.
  bool get revealWordIsNerfed => wordRanges.length == 1;

  /// Nombre de lettres que « Révéler un mot » dévoilerait sur un titre d'un seul mot.
  int get revealWordNerfCount {
    if (wordRanges.length != 1) return 0;
    final n = wordRanges[0].where((i) => !slots[i].isAuto && !lockedSlots.contains(i)).length;
    return n == 0 ? 0 : max(1, (n / 3).ceil());
  }

  void markRevealWordNerfExplained() {
    revealWordNerfExplained = true;
    notifyListeners();
  }

  /// Conseil sur le mode de saisie (tuiles ou clavier) : une seule fois, à la
  /// première tuile touchée à partir du niveau 4 du tutoriel (ou du 1-1 si
  /// le tutoriel a été sauté ; tout de suite pour un joueur déjà plus loin).
  bool get inputModeTipDue => !settings.inputModeTipShown && !(inTutorial && currentLevelNumber < 4);

  // ─── Reprise de partie ───
  // gameStarted : une partie a déjà été lancée au moins une fois (permet à
  // "JOUER" de reprendre là où le joueur en était plutôt que de repartir du
  // tutoriel à chaque retour au menu). puzzleLoaded : un puzzle est
  // actuellement chargé (permet à l'écran de jeu de savoir s'il doit
  // ré-afficher l'écran d'annonce de monde ou reprendre directement).
  bool gameStarted = false;
  bool puzzleLoaded = false;

  // Niveau trouvé (bonne réponse ou joker « Passer ») dont la page de
  // révélation n'a pas encore été quittée par « SUIVANT ». Sauvegardé tout de
  // suite : si le joueur quitte entre-temps (accueil ou fermeture de l'app),
  // il retrouve cette révélation au lieu de devoir refaire le niveau.
  String? _solvedPendingKey;

  bool get hasPendingSolve => _solvedPendingKey != null && _solvedPendingKey == '$worldIndex-$currentLevelNumber';

  void _markSolved() {
    _solvedPendingKey = '$worldIndex-$currentLevelNumber';
    flushSave(); // sans attendre le délai de sauvegarde habituel
    onLevelSolved?.call();
  }

  /// Appelé à chaque niveau trouvé (bonne réponse ou joker « Passer
  /// définitivement ») : le classement sur l'avancée y met à jour le score
  /// (voir ProgressLeaderboard.onLevelSolved, branché dans main.dart).
  void Function()? onLevelSolved;

  void enterWorld(int number) {
    gameStarted = true;
    puzzleLoaded = false;
    worldIndex = number;
    if (number != 0) worldsPlayedHistory.add(number);
    _postponedLevels = {}; // ceux du monde précédent ne reviendront plus
    final world = currentWorld;
    remainingLevels = List.generate(world.puzzles.length, (i) => i + 1);
    currentLevelNumber = remainingLevels.first;
  }

  // ─── Choix du monde suivant ───
  // Le monde 1 est toujours imposé. Ensuite, à chaque fin de monde, le
  // joueur choisit entre le monde "en réserve" (proposé la dernière fois
  // mais pas choisi) et le monde suivant jamais encore proposé — celui-ci
  // avance de 1 à chaque choix, qu'il soit choisi ou non.
  int? worldChoiceReserve;
  int _worldChoiceFrontier = 4; // prochain monde "neuf" après le tout premier choix
  bool _worldChoicesExhausted = false;

  // Vrai une fois que le joueur a terminé le dernier niveau du dernier monde
  // disponible ; _allWorldsCompletedAtMax fige le nombre de mondes qui
  // existaient à cet instant précis. Sert à afficher la page "prochainement"
  // (voir [shouldShowComingSoonPage]) et, si une future mise à jour ajoute
  // des mondes au-delà de ce nombre, à débloquer automatiquement à la fois
  // cette page ET [worldChoiceOptions] (sinon un joueur ayant déjà tout fini
  // resterait coincé pour toujours malgré le nouveau contenu).
  bool allWorldsCompleted = false;
  int _allWorldsCompletedAtMax = 0;

  int get _maxWorldNumber => kWorlds.map((w) => w.number).fold(0, max);

  /// Le plus haut monde déjà ouvert (terminé ou en cours). C'est lui, et non
  /// le dernier monde joué ([worldIndex]), qui sert de point de départ quand
  /// une mise à jour ajoute des mondes : avec la réserve, le dernier monde
  /// joué est souvent un monde laissé de côté plus tôt (ex. 28 alors que 30
  /// est fini), et partir de lui reproposait des mondes déjà faits
  /// (signalé le 13/11/2026 après la 1.0.13). Seuls les mondes présents dans
  /// cette version comptent : une sauvegarde venue d'une version plus récente
  /// (iPhone en retard sur Android) ne doit pas faire croire au bout du jeu.
  int get _highestWorldPlayed {
    final maxN = _maxWorldNumber;
    return worldsPlayedHistory.where((n) => n <= maxN).fold(worldIndex, max);
  }

  /// Vrai si le joueur a déjà fini tout le contenu disponible et qu'aucune
  /// mise à jour n'a depuis ajouté de nouveaux mondes.
  bool get shouldShowComingSoonPage => allWorldsCompleted && _maxWorldNumber <= _allWorldsCompletedAtMax;

  /// Les 1 ou 2 mondes à proposer au joueur. Vide si le contenu touche à sa
  /// fin (plus aucun monde à proposer).
  ///
  /// worldChoiceReserve == null signifie "premier choix jamais fait" : les 2
  /// mondes proposés sont alors ceux qui suivent directement le monde qu'on
  /// vient de terminer (worldIndex), et non 2/3 en dur — indispensable pour
  /// une sauvegarde existante qui atteint ce mécanisme en cours de partie
  /// (ex. monde 15 déjà en cours) plutôt que juste après le monde 1.
  List<int> get worldChoiceOptions {
    final maxN = _maxWorldNumber;
    final highest = _highestWorldPlayed;
    if (_worldChoicesExhausted) {
      // Du nouveau contenu est arrivé depuis (au-delà du plus haut monde
      // ouvert) : on redonne une chance au mécanisme de choix plutôt que de
      // rester bloqué. Y compris si la mise à jour est arrivée PENDANT le
      // dernier monde (allWorldsCompleted encore faux) : sans ça, les
      // nouveaux mondes n'étaient jamais proposés.
      if (maxN <= highest) return [];
      _worldChoicesExhausted = false;
    }
    // Une réserve déjà jouée n'en est plus une (sauvegardes faites avec
    // l'ancien calcul, qui pouvait mettre en réserve un monde déjà fini).
    if (worldChoiceReserve != null && worldsPlayedHistory.contains(worldChoiceReserve)) {
      worldChoiceReserve = null;
    }
    if (worldChoiceReserve == null) {
      return [highest + 1, highest + 2].where((n) => n <= maxN).toList();
    }
    final options = <int>[];
    if (worldChoiceReserve! <= maxN) options.add(worldChoiceReserve!);
    if (_worldChoiceFrontier <= maxN && _worldChoiceFrontier != worldChoiceReserve) {
      options.add(_worldChoiceFrontier);
    }
    return options;
  }

  /// Applique le choix du joueur et démarre le monde choisi.
  void chooseNextWorld(int chosen) {
    final options = worldChoiceOptions;
    final wasBootstrap = worldChoiceReserve == null;
    final base = _highestWorldPlayed; // même point de départ que worldChoiceOptions
    final notChosen = options.where((w) => w != chosen).toList();
    if (notChosen.isEmpty) {
      // Il ne restait qu'un seul monde à proposer et il vient d'être choisi :
      // plus rien en réserve pour la prochaine fois.
      worldChoiceReserve = null;
      _worldChoicesExhausted = true;
    } else {
      worldChoiceReserve = notChosen.first;
    }
    if (wasBootstrap) {
      _worldChoiceFrontier = base + 3; // après les 2 mondes déjà proposés
    } else {
      _worldChoiceFrontier++;
    }
    // Choisir un monde, c'est qu'il reste du contenu : l'indicateur « tout
    // fini » d'une ancienne fin de contenu ne doit pas survivre (il restait
    // vrai pour toujours chez les joueurs arrivés au bout une fois).
    allWorldsCompleted = false;
    enterWorld(chosen);
  }

  /// Efface la progression (monde, niveau, paliers) pour repartir de zéro —
  /// action destructive déclenchée depuis les paramètres, après double
  /// confirmation côté UI. Le stock de jokers est GARDÉ (décision de PT prime
  /// du 22/12) : il peut venir d'un achat (packs, offre de bienvenue, qui ne
  /// se rachète pas), et une remise à zéro ne doit jamais effacer un achat.
  /// Le « sans pub » (adService) et l'offre achetée ne sont pas touchés ici.
  Future<void> resetProgress() async {
    _saveDebounce?.cancel();
    _v1Nav = null;
    singleMode = false;
    worldIndex = 0;
    remainingLevels = [];
    currentLevelNumber = 1;
    minorMilestoneCount = 0;
    majorMilestoneCount = 0;
    colorsSeen
      ..clear()
      ..addAll({'green', 'red', 'blue'});
    orangeIntroShown = false;
    violetIntroShown = false;
    gameStarted = false;
    puzzleLoaded = false;
    _solvedPendingKey = null;
    _savedLevel = null;
    _postponedLevels = {};
    halloween.reset();
    advent.reset();
    worldChoiceReserve = null;
    _worldChoiceFrontier = 4;
    _worldChoicesExhausted = false;
    allWorldsCompleted = false;
    _allWorldsCompletedAtMax = 0;
    worldsPlayedHistory = {};
    adsWatchedThisLevel = 0;
    await flushSave();
    notifyListeners();
  }

  /// Filet de sécurité : un nom vide dans la langue du joueur (contenu pas
  /// encore traduit) laisserait un trou dans le pitch ; il est alors montré
  /// en bleu, l'acteur, toujours renseigné.
  List<NameColor> _shownColors(String slot, List<NameColor> colors) {
    final person = slot == 'p1' ? currentPuzzle.p1 : currentPuzzle.p2;
    if (slot == 'p2' && !currentPuzzle.hasP2) return colors;
    final shown = <NameColor>[];
    for (final c in colors) {
      final visible = person.displayFor(c, locale).trim().isEmpty ? NameColor.blue : c;
      if (!shown.contains(visible)) shown.add(visible);
    }
    return shown;
  }

  void loadPuzzle() {
    puzzleLoaded = true;
    locale = settings.locale;
    final world = currentWorld;
    currentPuzzle = world.puzzles[currentLevelNumber - 1];
    p1Colors = _shownColors('p1', [currentPuzzle.p1InitialColor]);
    p2Colors = _shownColors('p2', [currentPuzzle.p2InitialColor]);
    activeNameJoker = null;
    lockedWords = {};
    lockedSlots = {};
    failStreak = 0;
    hintRevealed = false;
    revealedHintText = null;
    adsWatchedThisLevel = 0;
    redJokerAdWatchedThisLevel = false;
    levelStartTime = DateTime.now();
    attemptRows = [];
    jokersUsed = [];
    solvedWithSkip = false;

    // Pub forcée : l'interstitielle est préchargée au lancement et après
    // chaque affichage (voir AdService.preload). Filet : si ce niveau en
    // déclenchera une à sa résolution et qu'aucune n'est prête (chargement
    // échoué), on en redemande une, le temps de la partie suffit largement.
    if (mustShowForcedAd) adService.prepareForcedAd();

    if (!orangeIntroShown && (p1State == NameColor.orange || p2State == NameColor.orange)) {
      orangeIntroShown = true;
      orangeIntroPending = true;
      colorsSeen.add('orange');
    }
    if (!violetIntroShown && (p1State == NameColor.violet || p2State == NameColor.violet)) {
      violetIntroShown = true;
      violetIntroPending = true;
      colorsSeen.add('violet');
    }

    final titleClean = normalize(currentPuzzle.answerFor(locale));
    slots = titleClean.split('').map((c) => AnswerSlot.fromChar(c)).toList();
    guess = List<int?>.filled(slots.length, null);

    wordRanges = [];
    List<int> current = [];
    for (var i = 0; i < slots.length; i++) {
      if (slots[i].isSpace) {
        if (current.isNotEmpty) wordRanges.add(current);
        current = [];
      } else {
        current.add(i);
      }
    }
    if (current.isNotEmpty) wordRanges.add(current);
    lockedWords = _punctuationOnlyWords();

    final correctLetters = <String>[];
    final correctDigits = <String>[];
    for (final s in slots) {
      if (s.isSpace || s.isAuto) continue;
      if (s.isDigit)
        correctDigits.add(s.char);
      else
        correctLetters.add(s.char);
    }
    final hasLetters = correctLetters.isNotEmpty;
    final hasDigits = correctDigits.isNotEmpty;

    final letterTiles = <String>[];
    if (hasLetters) {
      final used = correctLetters.toSet();
      final alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('').where((l) => !used.contains(l)).toList()..shuffle(_rng);
      final decoysNeeded = max(5, 16 - correctLetters.length);
      letterTiles.addAll(correctLetters);
      letterTiles.addAll(alphabet.take(decoysNeeded));
    }
    final digitTiles = <String>[];
    if (hasDigits) {
      final usedD = correctDigits.toSet();
      final digitAlphabet = '0123456789'.split('').where((d) => !usedD.contains(d)).toList()..shuffle(_rng);
      digitTiles.addAll(correctDigits);
      digitTiles.addAll(digitAlphabet.take(min(2, digitAlphabet.length)));
    }

    final all = hasLetters ? [...letterTiles, ...digitTiles] : digitTiles;
    all.shuffle(_rng);
    pool = all.map((l) => LetterTile(letter: l)).toList();

    cursorIndex = _firstEmptySlotFrom(0);
    final key = '$worldIndex-$currentLevelNumber';
    final saved = _savedLevel;
    _savedLevel = null;
    final postponed = _postponedLevels.remove(key);
    if (saved != null && saved['key'] == key) {
      _applySavedLevel(saved);
    } else if (postponed != null) {
      _applySavedLevel(postponed);
    }
    if (!_quietLoad) _measureLevelStart();
    notifyListeners();
  }

  // ─── Mesure (1.0.16, B4) : début de niveau, premier lancement ───

  bool _quietLoad = false;
  String? _lastLoggedStart;

  /// Étapes du premier lancement, dans l'ordre (le nom part dans `step_name`).
  static const kOnboardingSteps = <int, String>{
    1: 'launch',
    2: 'puzzle_1_shown',
    3: 'first_letter',
    4: 'first_success',
    5: 'puzzle_2_shown',
    6: 'puzzle_3_shown',
    7: 'puzzle_4_shown',
  };

  /// `level_start` à chaque niveau chargé (une fois par niveau et par
  /// lancement), et l'étape « énigme affichée » du premier lancement.
  void _measureLevelStart() {
    final key = '$worldIndex-$currentLevelNumber';
    if (_lastLoggedStart != key) {
      _lastLoggedStart = key;
      analytics.logLevelStart(world: worldIndex, level: currentLevelNumber);
    }
    if (inTutorial) {
      const shown = {1: 2, 2: 5, 3: 6, 4: 7};
      final step = shown[currentLevelNumber];
      if (step != null) _onboardingStep(step);
    }
  }

  void _onboardingStep(int step) {
    if (!settings.onboardingActive || !settings.markOnboardingStep(step)) return;
    analytics.logTutorialStep(step: step, stepName: kOnboardingSteps[step] ?? 'step_$step');
  }

  /// Premier lancement : début du tutoriel (`tutorial_begin` + 1re étape).
  void startOnboardingMeasure() {
    if (!settings.onboardingActive || settings.onboardingStep >= 1) return;
    settings.markOnboardingStep(1);
    // Le seul joker visible de l'énigme 0-1 doit servir : un « Révéler une
    // lettre » offert (un nouveau joueur n'en a aucun).
    if (revealCount < 1) grantJokers(reveal: 1);
    analytics.logTutorialBegin();
    analytics.logTutorialStep(step: 1, stepName: kOnboardingSteps[1]!);
  }

  /// Fin du tutoriel du premier lancement : `tutorial_complete {seconds}`, les
  /// pubs redeviennent possibles. Sans effet pour un joueur existant.
  void _completeOnboarding() {
    if (!settings.onboardingActive) return;
    analytics.logTutorialComplete(seconds: _playSeconds());
    settings.endOnboarding();
    adService.adsHeld = false;
    _creditWelcomeJokers();
  }

  /// Les jokers de bienvenue crédités à la fin du tutoriel (null : aucun, réglage à 0 ou joueur qui n'a pas fait
  /// le tutoriel du premier lancement). Lu par l'écran de fin de tutoriel pour écrire sa ligne « Cadeau ».
  WelcomeJokers? welcomeGift;

  /// Cadeau de bienvenue d'un joueur NEUF, une seule fois : le premier lancement ne se termine qu'une fois
  /// (`settings.onboardingActive` retombe à faux), et un joueur qui reprend une partie ou vient de la 1.0.x n'y
  /// passe jamais. Le nombre de chaque joker vient de Remote Config (voir WelcomeJokers, valeur embarquée 1/1/1).
  void _creditWelcomeJokers() {
    final gift = WelcomeJokers.current;
    if (gift.isEmpty) {
      welcomeGift = null;
      return;
    }
    welcomeGift = gift;
    grantJokers(reveal: gift.reveal, eliminate: gift.eliminate, character: gift.character);
    analytics.logWelcomeJokers(reveal: gift.reveal, eliminate: gift.eliminate, character: gift.character);
  }

  /// « J'ai déjà joué » : le joueur sort du tutoriel pour le monde 1. Sans
  /// effet hors premier lancement.
  void skipOnboarding() {
    if (!settings.onboardingActive) return;
    if (puzzleLoaded && !hasPendingSolve) {
      analytics.logLevelAbandon(
          world: worldIndex,
          level: currentLevelNumber,
          seconds: DateTime.now().difference(levelStartTime).inSeconds,
          reason: 'skip_tutorial');
    }
    analytics.logTutorialSkip(seconds: _playSeconds());
    settings.endOnboarding();
    adService.adsHeld = false;
    enterWorld(1);
    notifyListeners();
  }

  /// Première énigme du premier lancement (0-1) : règle du vert sur une ligne
  /// et un seul joker visible.
  bool get inOnboardingIntro => settings.onboardingActive && inTutorial && currentLevelNumber == 1;

  /// Règle du niveau en cours à afficher dans l'écran (1 = vert, 2 = bleu,
  /// 3 = rouge) pendant le premier lancement ; null sinon (dernier niveau du
  /// tutoriel, ou joueur existant : fenêtres habituelles).
  int? get onboardingRuleLevel =>
      settings.onboardingActive && inTutorial && currentLevelNumber >= 1 && currentLevelNumber <= 3
          ? currentLevelNumber
          : null;

  /// Le joueur a déjà réussi au moins une énigme (règle C7 : la fenêtre de
  /// consentement n'attend alors pas une première réussite).
  bool get hasWonAPuzzle => worldIndex > 0 || currentLevelNumber > 1 || hasPendingSolve;

  bool consumeOrangeIntroPending() {
    if (!orangeIntroPending) return false;
    orangeIntroPending = false;
    return true;
  }

  bool consumeVioletIntroPending() {
    if (!violetIntroPending) return false;
    violetIntroPending = false;
    return true;
  }

  int _firstEmptySlotFrom(int start) {
    final n = slots.length;
    for (var step = 0; step < n; step++) {
      final i = (start + step) % n;
      if (!slots[i].isSpace && !slots[i].isAuto && guess[i] == null) return i;
    }
    return -1;
  }

  /// Les « mots » faits seulement de ponctuation (« : », « & », le séparateur
  /// titre · réponse bonus) : rien à y trouver. Verrouillés dès le chargement,
  /// pour que le joker « Révéler un mot » ne se dépense jamais dessus, et
  /// absents des lignes de tentative partagées.
  Set<int> _punctuationOnlyWords() => {
        for (var w = 0; w < wordRanges.length; w++)
          if (wordRanges[w].every((i) => slots[i].isAuto)) w
      };

  /// Ce que désigne la réponse bonus du niveau en cours (« l'enfant star »),
  /// ou null pour une devinette ordinaire.
  String? get extraAnswerCaption {
    if (!puzzleLoaded || currentPuzzle.extraAnswerFor(locale).isEmpty) return null;
    final label = currentWorld.extraLabelFor(locale);
    return label.isEmpty ? null : label;
  }

  bool _isSlotLocked(int i) {
    if (lockedSlots.contains(i)) return true;
    final w = wordRanges.indexWhere((r) => r.contains(i));
    return w != -1 && lockedWords.contains(w);
  }

  // ─── Pitch : couleurs et interaction ───
  /// Couleurs affichées pour ce nom, la plus récente d'abord (deux au plus).
  List<NameColor> displayedColors(String slotKey) => (slotKey == 'p1' ? p1Colors : p2Colors).reversed.toList();

  String displayFor(String slotKey, NameColor color) {
    final person = slotKey == 'p1' ? currentPuzzle.p1 : currentPuzzle.p2;
    return person.displayFor(color, locale);
  }

  /// true si p1 ou p2 est actuellement orange — condition d'apparition du
  /// bouton "joker rouge" (débloque ce nom en le faisant passer en rouge).
  bool get currentPuzzleHasOrange => p1State == NameColor.orange || p2State == NameColor.orange;

  void selectNameJoker(NameColor color) {
    if (color == NameColor.blue && actorCount <= 0) return;
    if (color == NameColor.green && characterCount <= 0) return;
    if (color == NameColor.red && redJokerCount <= 0) return;
    activeNameJoker = activeNameJoker == color ? null : color;
    notifyListeners();
  }

  /// Retourne un message d'erreur si le clic est invalide, sinon null.
  String? onNameTap(String slotKey) {
    if (activeNameJoker == null) return "Choisis d'abord le joker Acteur ou Personnage";
    final current = slotKey == 'p1' ? p1State : p2State;
    if (current == activeNameJoker) return "Ce nom est déjà de cette couleur";
    if (activeNameJoker == NameColor.red && current != NameColor.orange) {
      return "Le joker rouge ne fonctionne que sur un nom orange";
    }
    final colors = slotKey == 'p1' ? p1Colors : p2Colors;
    colors.add(activeNameJoker!);
    if (colors.length > 2) colors.removeAt(0);
    if (activeNameJoker == NameColor.blue) {
      actorCount--;
    } else if (activeNameJoker == NameColor.red) {
      redJokerCount--;
    } else {
      characterCount--;
    }
    jokersUsed.add(JokerKind.fromNameColor(activeNameJoker!)!);
    activeNameJoker = null;
    if (!orangeIntroShown && (p1State == NameColor.orange || p2State == NameColor.orange)) {
      orangeIntroShown = true;
      colorsSeen.add('orange');
    }
    if (!violetIntroShown && (p1State == NameColor.violet || p2State == NameColor.violet)) {
      violetIntroShown = true;
      colorsSeen.add('violet');
    }
    notifyListeners();
    return null;
  }

  // ─── Saisie ───
  void onBlankTap(int i) {
    if (_isSlotLocked(i)) return;
    final tileId = guess[i];
    if (tileId != null) {
      // La case était remplie : le joueur l'efface. Une seule suppression,
      // le curseur reste sur cette case ; plusieurs suppressions à des
      // positions différentes, on revient à la première case vide depuis le
      // début de la réponse plutôt que de rester sur la dernière touchée.
      pool[tileId].used = false;
      guess[i] = null;
      cursorIndex = _firstEmptySlotFrom(0);
    } else {
      // La case était déjà vide : le joueur choisit explicitement où taper
      // la prochaine lettre (pas forcément la première case vide — il doit
      // pouvoir remplir n'importe quelle case dans l'ordre qu'il veut, y
      // compris pour défausser une lettre en la plaçant plus loin). On
      // respecte ce choix tel quel, sans le rediriger.
      cursorIndex = i;
    }
    notifyListeners();
  }

  void onLetterTap(LetterTile tile) {
    final idx = pool.indexOf(tile);
    if (tile.used || tile.eliminated) return;
    var target = cursorIndex;
    if (target == -1 || slots[target].isSpace || guess[target] != null || _isSlotLocked(target)) {
      target = _firstEmptySlotFrom(0);
    }
    if (target == -1) return;
    guess[target] = idx;
    tile.used = true;
    cursorIndex = _firstEmptySlotFrom(target + 1);
    if (inTutorial && currentLevelNumber == 1) _onboardingStep(3);
    notifyListeners();
  }

  void clearLastLetter() {
    for (var i = slots.length - 1; i >= 0; i--) {
      if (slots[i].isSpace || slots[i].isAuto || _isSlotLocked(i)) continue;
      if (guess[i] != null) {
        pool[guess[i]!].used = false;
        guess[i] = null;
        cursorIndex = i;
        notifyListeners();
        return;
      }
    }
  }

  /// Toutes les cases de la réponse sont remplies (prête à valider).
  bool get gridFull => puzzleLoaded && slots.isNotEmpty && _allFilled;

  bool get _allFilled =>
      List.generate(slots.length, (i) => slots[i].isSpace || slots[i].isAuto || guess[i] != null).every((v) => v);

  /// Résultat de la validation : "incomplete", "wrong" (au moins un mot
  /// faux), ou "solved".
  String validate() {
    if (!_allFilled) return 'incomplete';

    for (var w = 0; w < wordRanges.length; w++) {
      if (lockedWords.contains(w)) continue;
      final range = wordRanges[w];
      final attempt = range.map((i) => slots[i].isAuto ? slots[i].char : pool[guess[i]!].letter).join();
      final correct = range.map((i) => slots[i].char).join();
      if (attempt == correct) {
        lockedWords.add(w);
        for (final i in range) {
          if (!slots[i].isAuto) pool[guess[i]!].consumed = true;
        }
      }
    }

    final punctuation = _punctuationOnlyWords();
    attemptRows.add([
      for (var w = 0; w < wordRanges.length; w++)
        if (!punctuation.contains(w)) lockedWords.contains(w)
    ]);
    final allLocked = List.generate(wordRanges.length, (w) => lockedWords.contains(w)).every((v) => v);
    if (allLocked) {
      failStreak = 0;
      lastSolveDuration = DateTime.now().difference(levelStartTime);
      notifyListeners();
      _markSolved();
      analytics.logLevelCompleted(world: currentWorld.number, level: currentLevelNumber, difficulty: difficultyLabel);
      if (inTutorial && currentLevelNumber == 1) _onboardingStep(4);
      return 'solved';
    }

    for (var w = 0; w < wordRanges.length; w++) {
      if (lockedWords.contains(w)) continue;
      for (final i in wordRanges[w]) {
        // Une lettre gagnée via joker (Révéler, ou Révéler un mot sur une
        // réponse à un seul mot) reste affichée même après une mauvaise
        // réponse — seules les lettres placées par le joueur sont effacées.
        if (slots[i].isAuto || lockedSlots.contains(i)) continue;
        final tileId = guess[i];
        if (tileId != null) pool[tileId].used = false;
        guess[i] = null;
      }
    }
    cursorIndex = _firstEmptySlotFrom(0);
    failStreak++;
    notifyListeners();
    return 'wrong';
  }

  // ─── Jokers utilitaires ───
  // Chaque joker renvoie ce qu'il a touché (cases, lettres), pour que
  // l'écran puisse y diriger son animation.

  /// Retourne la case révélée, ou null si le joker n'a pas été utilisé.
  int? useRevealJoker() {
    if (revealCount <= 0) return null;
    final emptyIdx = [
      for (var i = 0; i < slots.length; i++)
        if (!slots[i].isSpace && !slots[i].isAuto && guess[i] == null) i
    ];
    if (emptyIdx.isEmpty) return null;
    final target = emptyIdx[_rng.nextInt(emptyIdx.length)];
    final correctChar = slots[target].char;
    final tileIdx = pool.indexWhere((t) => t.letter == correctChar && !t.used && !t.eliminated);
    if (tileIdx == -1) return null;
    guess[target] = tileIdx;
    pool[tileIdx].used = true;
    lockedSlots.add(target);
    revealCount--;
    jokersUsed.add(JokerKind.reveal);
    if (inTutorial && currentLevelNumber == 1) _onboardingStep(3);
    notifyListeners();
    return target;
  }

  /// Retourne les lettres éliminées (indices dans [pool]), vide si aucune.
  List<int> useEliminateJoker() {
    if (eliminateCount <= 0) return const [];
    final correctChars = slots.where((s) => !s.isSpace).map((s) => s.char).toSet();
    final wrongTiles = <int>[];
    for (var i = 0; i < pool.length; i++) {
      final t = pool[i];
      if (!correctChars.contains(t.letter) && !t.eliminated && !t.used) wrongTiles.add(i);
    }
    if (wrongTiles.isEmpty) return const []; // rien à éliminer : le joker n'est pas consommé
    wrongTiles.shuffle(_rng);
    final eliminated = wrongTiles.take(3).toList();
    for (final i in eliminated) {
      pool[i].eliminated = true;
    }
    eliminateCount--;
    jokersUsed.add(JokerKind.eliminate);
    notifyListeners();
    return eliminated;
  }

  /// Retourne le texte de l'indice si utilisable, sinon null.
  String? useHintJoker() {
    if (hintCount <= 0 || hintRevealed) return null;
    hintCount--;
    jokersUsed.add(JokerKind.hint);
    hintRevealed = true;
    revealedHintText = _hintText();
    notifyListeners();
    return revealedHintText;
  }

  String _hintText() {
    final hint = currentPuzzle.extraHintFor(locale);
    return hint.isNotEmpty
        ? hint
        : (locale == 'en'
            ? 'No extra hint available for this puzzle.'
            : 'Pas de complément disponible pour cette devinette.');
  }

  /// Révèle un mot entier de la réponse (jusqu'à 40% du nombre total de
  /// lettres à trouver, mot verrouillé comme s'il avait été validé). Si la
  /// réponse ne compte qu'un seul mot, révèle environ un tiers de ses
  /// lettres au hasard à la place (sans le verrouiller).
  /// Retourne les cases révélées, vide si le joker n'a pas été consommé.
  List<int> useRevealWordJoker() {
    if (revealWordCount <= 0) return const [];
    final totalLetters = slots.where((s) => !s.isSpace && !s.isAuto).length;
    if (totalLetters == 0 || wordRanges.isEmpty) return const [];

    if (wordRanges.length == 1) {
      // Éligible même si déjà rempli par le joueur (juste ou faux) : la
      // lettre du joueur doit être remplacée, pas seulement les cases vides.
      final revealable = wordRanges[0].where((i) => !slots[i].isAuto && !lockedSlots.contains(i)).toList();
      if (revealable.isEmpty) return const [];
      revealable.shuffle(_rng);
      final howMany = max(1, (revealable.length / 3).ceil());
      final revealed = <int>[];
      for (final i in revealable.take(howMany)) {
        final correctChar = slots[i].char;
        if (guess[i] != null && pool[guess[i]!].letter == correctChar) {
          lockedSlots.add(i); // déjà la bonne lettre : rien à remplacer
          revealed.add(i);
          continue;
        }
        final tileIdx = pool.indexWhere((t) => t.letter == correctChar && !t.used && !t.eliminated);
        // Aucune tuile de rechange dispo (ex: le joueur a déjà placé toutes
        // les copies de cette lettre ailleurs) : on laisse la case telle
        // quelle plutôt que de libérer sa tuile actuelle sans remplaçante,
        // ce qui la ferait apparaître deux fois à la fois (case + pool).
        if (tileIdx == -1) continue;
        if (guess[i] != null) pool[guess[i]!].used = false; // libère seulement maintenant qu'un remplacement existe
        guess[i] = tileIdx;
        pool[tileIdx].used = true;
        lockedSlots.add(i);
        revealed.add(i);
      }
      if (revealed.isNotEmpty) {
        revealWordCount--;
        jokersUsed.add(JokerKind.revealWord);
      }
      notifyListeners();
      return revealed;
    }

    final eligible = <int>[];
    for (var w = 0; w < wordRanges.length; w++) {
      if (lockedWords.contains(w)) continue;
      if (wordRanges[w].length <= totalLetters * 0.4) eligible.add(w);
    }
    int targetWord;
    if (eligible.isNotEmpty) {
      targetWord = eligible[_rng.nextInt(eligible.length)];
    } else {
      final unlocked = [
        for (var w = 0; w < wordRanges.length; w++)
          if (!lockedWords.contains(w)) w
      ];
      if (unlocked.isEmpty) return const [];
      unlocked.sort((a, b) => wordRanges[a].length.compareTo(wordRanges[b].length));
      targetWord = unlocked.first;
    }

    var motEntierementRevele = true;
    for (final i in wordRanges[targetWord]) {
      if (slots[i].isAuto || lockedSlots.contains(i)) continue;
      final correctChar = slots[i].char;
      if (guess[i] != null && pool[guess[i]!].letter == correctChar) continue; // déjà la bonne lettre
      final tileIdx = pool.indexWhere((t) => t.letter == correctChar && !t.used && !t.eliminated);
      // Aucune tuile de rechange dispo (ex: le joueur a déjà placé toutes les
      // copies de cette lettre ailleurs) : on laisse la case telle quelle —
      // sans quoi on libérerait sa tuile actuelle sans remplaçante (case
      // vide + tuile pourtant affichée deux fois) — et on ne verrouille pas
      // un mot dont une case resterait vide à jamais.
      if (tileIdx == -1) {
        motEntierementRevele = false;
        continue;
      }
      if (guess[i] != null) pool[guess[i]!].used = false; // libère seulement maintenant qu'un remplacement existe
      guess[i] = tileIdx;
      pool[tileIdx].used = true;
      pool[tileIdx].consumed = true;
    }
    if (motEntierementRevele) {
      lockedWords.add(targetWord);
      revealWordCount--;
      jokersUsed.add(JokerKind.revealWord);
    }
    notifyListeners();
    return motEntierementRevele
        ? [
            for (final i in wordRanges[targetWord])
              if (!slots[i].isAuto) i
          ]
        : const [];
  }

  // ─── Paliers de récompense ───
  String grantMinorJoker() {
    final rotation = ['Révéler', 'Éliminer', 'Personnage'];
    final label = rotation[minorMilestoneCount % 3];
    switch (label) {
      case 'Révéler':
        revealCount++;
        break;
      case 'Éliminer':
        eliminateCount++;
        break;
      case 'Personnage':
        characterCount++;
        break;
    }
    minorMilestoneCount++;
    return label;
  }

  String grantMajorJoker() {
    final rotation = ['Acteur', 'Indice', 'Révéler un mot'];
    final label = rotation[majorMilestoneCount % 3];
    switch (label) {
      case 'Acteur':
        actorCount++;
        break;
      case 'Indice':
        hintCount++;
        break;
      case 'Révéler un mot':
        revealWordCount++;
        break;
    }
    majorMilestoneCount++;
    return label;
  }

  /// Récompense "jour 1" de L'énigme de la semaine : un joker de chacun des
  /// six types (au lieu d'une rotation), sans faire progresser les compteurs
  /// de paliers de la campagne principale.
  void grantOneOfEachJokerType() {
    revealCount++;
    eliminateCount++;
    characterCount++;
    actorCount++;
    hintCount++;
    revealWordCount++;
    notifyListeners();
  }

  /// Accorde un joker de chaque sorte listée (une sorte répétée compte
  /// plusieurs fois), sans toucher aux paliers de la campagne principale.
  void grantJokerKinds(List<JokerKind> kinds) {
    for (final kind in kinds) {
      _addJoker(kind, 1);
    }
    notifyListeners();
  }

  static const kMinorJokers = [JokerKind.reveal, JokerKind.eliminate, JokerKind.character];
  static const kMajorJokers = [JokerKind.actor, JokerKind.hint, JokerKind.revealWord];

  /// À partir de ce stock, un joker devient deux fois moins probable au tirage.
  static const kJokerAbundantStock = 5;

  /// Chances de chaque joker au sein de sa catégorie (mineurs ou majeurs) :
  /// 1/3 chacun ; un joker déjà possédé en [kJokerAbundantStock] exemplaires
  /// ou plus tombe à 1/6, la part libérée revenant aux autres jokers de la
  /// même catégorie (la répartition mineurs/majeurs ne bouge pas). Ex. 5
  /// Personnage : Personnage 1/6, Révéler et Éliminer 5/12 chacun.
  Map<JokerKind, double> jokerOddsWithin(List<JokerKind> kinds) {
    final abundant = {for (final k in kinds) if (countOf(k) >= kJokerAbundantStock) k};
    final base = 1 / kinds.length;
    if (abundant.isEmpty || abundant.length == kinds.length) return {for (final k in kinds) k: base};
    final halved = base / 2;
    final others = (1 - halved * abundant.length) / (kinds.length - abundant.length);
    return {for (final k in kinds) k: abundant.contains(k) ? halved : others};
  }

  /// Tire et accorde un joker mineur ou majeur selon [jokerOddsWithin].
  JokerKind grantRandomJoker({required bool minor}) => grantRandomJokerAmong(minor ? kMinorJokers : kMajorJokers);

  /// Tire et accorde un joker parmi [kinds] selon [jokerOddsWithin].
  JokerKind grantRandomJokerAmong(List<JokerKind> kinds) {
    final odds = jokerOddsWithin(kinds);
    var roll = _rng.nextDouble();
    var kind = odds.keys.last;
    for (final entry in odds.entries) {
      if (roll < entry.value) {
        kind = entry.key;
        break;
      }
      roll -= entry.value;
    }
    _addJoker(kind, 1);
    notifyListeners();
    return kind;
  }

  /// Pub du bouton « Gagner un joker » : 80 % de chances de gagner un joker
  /// mineur, 20 % un majeur pour la 1re pub regardée sur ce niveau, puis
  /// 60 %/40 % (voir [adsWatchedThisLevel], remis à zéro à chaque niveau).
  JokerKind grantWeightedRandomJoker() {
    final minorChance = adsWatchedThisLevel == 0 ? 0.8 : 0.6;
    adsWatchedThisLevel++;
    return grantRandomJoker(minor: _rng.nextDouble() < minorChance);
  }

  void _addJoker(JokerKind kind, int n) {
    switch (kind) {
      case JokerKind.reveal:
        revealCount += n;
      case JokerKind.eliminate:
        eliminateCount += n;
      case JokerKind.actor:
        actorCount += n;
      case JokerKind.character:
        characterCount += n;
      case JokerKind.hint:
        hintCount += n;
      case JokerKind.revealWord:
        revealWordCount += n;
      case JokerKind.red:
        redJokerCount += n;
    }
  }

  /// true si le bouton "regarder une pub pour un joker rouge" doit être
  /// proposé : le niveau a un nom orange, le joueur n'a aucun joker rouge en
  /// stock, et n'a pas déjà utilisé cette pub garantie sur ce niveau (limite
  /// d'une fois par niveau concerné — les autres façons d'en obtenir sont le
  /// top 10% mondial de L'énigme de la semaine et la boutique).
  bool get peutRegarderPubJokerRouge => currentPuzzleHasOrange && redJokerCount <= 0 && !redJokerAdWatchedThisLevel;

  /// Pub garantie (100% de chances) pour 1 joker rouge — jamais aléatoire,
  /// contrairement à [grantWeightedRandomJoker].
  void grantRedJokerFromAd() {
    if (!peutRegarderPubJokerRouge) return;
    redJokerCount++;
    redJokerAdWatchedThisLevel = true;
    notifyListeners();
  }

  // ─── Bobine du jour ───
  // Un tour gratuit par jour (minuit à l'heure du téléphone du joueur), puis
  // un seul relancement de plus contre une pub. Jours notés 'aaaa-mm-jj'.
  String? wheelFreeSpinDay;
  String? wheelAdSpinDay;

  /// Horloge de la bobine et des events (Halloween, calendrier de l'Avent),
  /// remplaçable dans les tests.
  DateTime Function() clock = DateTime.now;

  String get _todayKey {
    final d = clock();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  bool get wheelFreeSpinAvailable => wheelFreeSpinDay != _todayKey;
  bool get wheelAdSpinAvailable => !wheelFreeSpinAvailable && wheelAdSpinDay != _todayKey;

  /// Lance la bobine (tour gratuit, ou relancement après une pub si
  /// [afterAd]) : tire une case de [kWheelSegments], accorde ses jokers et
  /// retourne son index. Null si ce tour n'est plus disponible aujourd'hui.
  int? spinWheel({bool afterAd = false, double? roll}) {
    if (afterAd ? !wheelAdSpinAvailable : !wheelFreeSpinAvailable) return null;
    final index = wheelSegmentFor(roll ?? _rng.nextDouble());
    for (final kind in kWheelSegments[index].jokers) {
      _addJoker(kind, 1);
    }
    if (afterAd) {
      wheelAdSpinDay = _todayKey;
    } else {
      wheelFreeSpinDay = _todayKey;
    }
    notifyListeners();
    analytics.logWheelSpin(afterAd: afterAd, segment: index);
    return index;
  }

  int countOf(JokerKind kind) => switch (kind) {
        JokerKind.reveal => revealCount,
        JokerKind.eliminate => eliminateCount,
        JokerKind.actor => actorCount,
        JokerKind.character => characterCount,
        JokerKind.hint => hintCount,
        JokerKind.revealWord => revealWordCount,
        JokerKind.red => redJokerCount,
      };

  // ─── Progression entre niveaux ───
  /// true si une pub forcée doit être montrée avant le niveau suivant.
  ///
  /// La fréquence s'assouplit pour les nouveaux joueurs, le temps qu'ils
  /// découvrent le jeu, puis revient progressivement à la normale :
  ///  - 1er monde joué : aucune pub forcée (seules les pubs volontaires
  ///    restent proposées).
  ///  - 2e à 4e monde joué : pubs après les niveaux 5 et 10 seulement.
  ///  - 5e à 7e monde joué : pubs après les niveaux 3, 6 et 10.
  ///  - 8e monde joué et au-delà : pubs après les niveaux 3, 5, 8 et 10.
  ///
  /// Plus de pub forcée pour un niveau qui a pris plus de 60 s (bundle
  /// 1.0.10) : regarder une pub pour un joker suffisait à dépasser ce temps,
  /// et le joueur enchaînait alors pub volontaire et pub forcée.
  bool get mustShowForcedAd {
    if (inTutorial) return false;
    final n = worldsPlayedCount;
    if (n <= 1) {
      return false;
    } else if (n <= 4) {
      return currentLevelNumber == 5 || currentLevelNumber == 10;
    } else if (n <= 7) {
      const adAfterPositions = {3, 6, 10};
      return adAfterPositions.contains(currentLevelNumber);
    } else {
      const adAfterPositions = {3, 5, 8, 10};
      return adAfterPositions.contains(currentLevelNumber);
    }
  }

  /// Avance après une résolution réussie. Retourne un statut :
  /// "next-level", "world-choice:<worldNumber>:<majorLabel>:<minorLabel>",
  /// "all-content-complete:<worldNumber>:<majorLabel>:<minorLabel>",
  /// "tutorial-final-transition", "tutorial-complete".
  String advanceAfterSolve() {
    _solvedPendingKey = null;
    final solvedLevel = currentLevelNumber;
    final wasTutorial = inTutorial;
    final completedWorldNumber = worldIndex;

    if (!wasTutorial && solvedLevel == 5) pendingMinorJokerLabel = grantMinorJoker();

    // Filet de sécurité : si le joueur revient sur le tout dernier niveau
    // déjà résolu lors d'une session précédente (remainingLevels déjà vidée,
    // mais currentLevelNumber inchangé puisque rien ne le fait avancer une
    // fois le contenu épuisé — voir loadPuzzle()), removeAt(0) planterait.
    if (remainingLevels.isNotEmpty) remainingLevels.removeAt(0);

    // Le tutoriel compte désormais 4 niveaux (voir kTutorialPuzzles) : après
    // le niveau 0-3, transition vers le dernier niveau (0-4), sans indice ni
    // aide, pour tester ce que le joueur a retenu.
    if (wasTutorial && solvedLevel == 3 && remainingLevels.isNotEmpty) {
      currentLevelNumber = remainingLevels.first; // prêt pour le niveau 0-4
      return 'tutorial-final-transition';
    }
    if (wasTutorial && remainingLevels.isEmpty) {
      _completeOnboarding();
      return 'tutorial-complete';
    }
    if (remainingLevels.isEmpty) {
      String majorLabel = '';
      String minorLabel = '';
      if (!wasTutorial) {
        majorLabel = grantMajorJoker();
        minorLabel = grantMinorJoker();
      }
      if (worldChoiceOptions.isEmpty) {
        allWorldsCompleted = true;
        _allWorldsCompletedAtMax = _maxWorldNumber;
        // Aucun appel ultérieur (loadPuzzle(), enterWorld()...) ne suivra ce
        // statut côté écran — contrairement aux autres branches, c'est donc
        // ICI qu'il faut déclencher la sauvegarde, sans quoi ce indicateur ne
        // survivrait jamais à un redémarrage de l'app.
        notifyListeners();
        analytics.logAllContentCompleted(worldCount: _allWorldsCompletedAtMax);
        return 'all-content-complete:$completedWorldNumber:$majorLabel:$minorLabel';
      }
      return 'world-choice:$completedWorldNumber:$majorLabel:$minorLabel';
    }
    currentLevelNumber = remainingLevels.first;
    return 'next-level';
  }

  /// Vrai si "passer, revenir plus tard" a un sens : hors tutoriel (parcours
  /// guidé à ordre fixe) et s'il reste au moins un autre niveau dans le monde.
  bool get canPostponeLevel => !inTutorial && remainingLevels.length > 1;

  /// Le joueur choisit de laisser ce niveau de côté ; il repasse en fin de
  /// file. Son état (jokers joués, lettres placées) est mis de côté avec lui
  /// et rendu quand il y revient (voir [_postponedLevels]).
  void skipCurrentLevel() {
    if (!canPostponeLevel) return;
    final state = _levelJson();
    if (state != null) _postponedLevels[state['key'] as String] = state;
    analytics.logLevelAbandon(
        world: worldIndex,
        level: currentLevelNumber,
        seconds: DateTime.now().difference(levelStartTime).inSeconds,
        reason: 'postpone');
    remainingLevels.add(remainingLevels.removeAt(0));
    currentLevelNumber = remainingLevels.first;
    loadPuzzle();
  }

  /// Joker "Passer définitivement" : le niveau est résolu exactement comme
  /// par une bonne réponse (l'écran enchaîne ensuite surbrillance verte,
  /// révélation et niveau suivant). Faux si aucun joker en stock.
  bool solveWithSkipJoker() {
    if (skipJokerCount <= 0 || inTutorial) return false;
    skipJokerCount--;
    solvedWithSkip = true;
    lockedWords = {for (var w = 0; w < wordRanges.length; w++) w};
    failStreak = 0;
    lastSolveDuration = DateTime.now().difference(levelStartTime);
    notifyListeners();
    _markSolved();
    analytics.logSkipJokerUsed(world: currentWorld.number, level: currentLevelNumber);
    return true;
  }

  @override
  void dispose() {
    settings.removeListener(_onSettingsChanged);
    _saveDebounce?.cancel();
    super.dispose();
  }
}

/// Copie de la navigation v1 prise à l'entrée dans le mode énigme seule du
/// Continent (voir [GameState._v1Nav]).
class _V1Nav {
  final int worldIndex;
  final int currentLevelNumber;
  final List<int> remainingLevels;
  final String? solvedPending;
  final Map<String, dynamic>? level;
  final Set<int> worldsPlayed;
  final bool gameStarted;

  const _V1Nav({
    required this.worldIndex,
    required this.currentLevelNumber,
    required this.remainingLevels,
    required this.solvedPending,
    required this.level,
    required this.worldsPlayed,
    required this.gameStarted,
  });
}

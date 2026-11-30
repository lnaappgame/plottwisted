# PT 2 « Continent » — version jouable v0 (cahier des charges de PT prime, 25/11/2026)

Dossier : `C:\Users\Neophilis\Documents\plot-twisted-2`, branche `continent`. C'est une COPIE locale de Plot Twisted
(cine-devinette à 70df418, base 1.0.15), sans remote. On ne touche JAMAIS à `Documents\cine-devinette`.
Commits locaux permis dans cette copie (filet de sécurité) ; aucun push (il n'y a pas de remote), rien sur les stores.

## Le but (consignes de Damien, le propriétaire)
Transformer cette copie en « Plot Twisted 2 » : la page d'accueil devient une grande carte illustrée (le Continent),
découpée en 8 régions, elles-mêmes découpées en zones. Une zone = 5 énigmes. On veut une version jouable « comme une
version finale », installée sur le téléphone de test, qu'on optimisera ensuite point par point.
- **La page d'énigme reste celle de PT** : même mécanique, les 6 jokers (+ rouge, + passer), la pub, la révélation.
  On adapte seulement le fond (et la mise en page si nécessaire). On « dilue » PT dans la carte.
- **Les zones spéciales** (multijoueur, défi du jour, énigme de la semaine, roue, événements à venir) sont des lieux
  de la carte (îles) avec des INDICATEURS CLASSIQUES de jeu mobile qui guident le joueur : pastille rouge avec « ! »
  ou un nombre quand il y a quelque chose à faire, ruban « NOUVEAU », compte à rebours (« nouvelle énigme dans 2 j »),
  halo qui pulse, flèche/main qui montre la prochaine zone conseillée, bulles d'aide au premier lancement.
- **Bonus « nom rouge »** (très apprécié par Damien) : après une énigme réussie dont un nom est un leurre rouge
  avec un film d'origine connu (`PersonRef.decoyFilm`), proposer « Sauras-tu deviner de quel film vient le nom
  rouge « X » ? » (4 titres, 1 essai) ; réussi = ruban/étoile bonus.
- Le continent doit pouvoir s'AGRANDIR plus tard (nouvelles zones, nouvelles régions, un continent voisin à
  débloquer) : données de carte dans des fichiers, pas en dur dans le code.

## Ce qui existe déjà (études du 25/11)
### Appli Flutter (cette copie)
- `lib/main.dart` : `_RootNavigatorState` = machine à états `_Screen { intro, home, game }` (l.342, build l.469).
  Services en ligne lancés après la vidéo d'intro dans `_initBackgroundServices` (l.178) : Firebase, analytics
  coupées, Crashlytics, App Check, consentement (`adService.requestConsentAndPrepareAds()`), TCF, MobileAds, notifications.
  Seul dart-define existant : `REAL_ADS` (ad_service.dart:100). Pas de Remote Config.
- `GameScreen({required onBackToMenu})` (game_screen.dart:45) : AUCUN paramètre d'énigme, tout vient du
  `GameState` global (`worldIndex`, `currentLevelNumber`, `remainingLevels`, `currentPuzzle`). `_onValidate` (l.466)
  → `game.validate()` ('incomplete'|'wrong'|'solved') → `_showSolvedThenReveal` (l.446) → `ResultOverlay(onNext: _onNextLevel)`.
  `_onNextLevel` (l.491) → `advanceAfterSolve()` (next-level, world-choice…, all-content-complete…, tutorial…).
  Pub forcée : `showForcedAd()` dans `_onNextLevel` (l.536) si `game.mustShowForcedAd` ; pubs récompensées l.278, l.354, l.388.
- Jokers : `models/joker.dart` (`JokerKind`), stocks dans `GameState` (`revealCount`, `eliminateCount`, `actorCount`,
  `characterCount`, `hintCount`, `revealWordCount`, `redJokerCount`, `skipJokerCount`).
- Données : `lib/data/puzzles_data.dart` → `kTutorialPuzzles` (4) + `kWorlds` (35 `GameWorld` × 10 `Puzzle`).
  Énigme = (numéro de monde, niveau 1-10). Difficulté par position (`kDifficultyPattern`) : 1-5 et 6-10 forment
  naturellement deux zones de 5. `PersonRef` : real, actor, decoy, decoyFilm, sameRoleActor, sameRoleFilm, violet (+ …Us).
- Sauvegarde : `SaveService` (SharedPreferences, `cine_devinette_save_v1` = `GameState.toJson`, l.116), + clés
  settings/enigme/defi/multiplayer/streak. Aucun ensemble « énigmes résolues », aucune étoile.
- Écrans réutilisables : `DefiScreen` (défi du jour, local), `EnigmeScreen` (énigme de la semaine, classement Firestore),
  `MultiplayerScreen` (Firestore), dialogues Settings / Shop / Instructions / `DailyWheelDialog`, profil.
- Thème : `theme/app_theme.dart` (fond 0xFF0C0906, or C9A24B / F0CF7A, cramoisi 7A1F2B ; polices google_fonts à
  l'exécution : Bebas Neue, Libre Franklin, Lexend). Fond de la page d'énigme : `SciFiScaffold`/`SciFiBackground` (peint).
- Android : `android/app/build.gradle.kts` ; `PT_TEST_BUILD=1` (variable d'environnement Gradle) → applicationId
  `com.example.cine_devinette`, libellé « PT test ». `google-services.json` connaît CET identifiant (un autre ferait
  échouer le build). `key.properties` absent de la copie → la signature release n'existe pas ici.
- ~43 tests dans `test/` (certains supposent le flux actuel : game_scroll_test, world_choice_test…).

### Carte (déjà exportée dans `assets/continent/` par PT prime)
- `continent.jpg` (1792×1920), `r0.jpg`…`r7.jpg` (≈2080×2304, gros plans des régions), masques 8 bits
  `continent_ids.png` (896×960) et `r<id>_ids.png` (cadre de la région ×2) : valeur du pixel = id de zone, 0 = mer.
- `map.json` : `repere` [896, 960] (repère projeté), `inclinaison` 15, `ordre` [0,3,6,2,5,4,1,7],
  `seuils` [0,30,55,85,120,160,205,255], `regions[]` {id, nom, couleur, reserve, x, y (vue de dessus), ex, ey (étiquette,
  repère projeté), v (régions voisines), zones, cadre [x0,y0,x1,y1] (repère projeté, régions 0-7)},
  `zones[]` {id, nom, monde, type ('écrit' | 'pictos' | 'réserve'), r, x, y (vue de dessus), ex, ey, v (voisines),
  m (index de monde = numéro du `GameWorld`), h (moitié 1|2), q (indices 0-9 des énigmes du monde)}.
  90 zones : 70 écrites (2 par monde), 8 pictos (une par région), 12 de réserve (régions 8-9 « Terres inconnues », brume).
- Conversions : étiquette sur le continent en px image = `ex * W / 896` ; dans une région = `(ex - x0) / (x1 - x0) * W`.
  Toucher → id de zone : lire le masque au point (continent : repère ×1 ; région : (x - x0) × 2, (y - y0) × 2).
- `assets/pictos/` : 100 images composées (`<film>.jpg`) + `pictos.json` [{film, pid, fmt ('H4' histoire en 4 cases,
  'EQ' équation A + B = ?, 'OC' ombres, 'AA'), titre, titreUs, texte (description des cases), image}].
- Le prototype web (référence de comportement, à NE PAS modifier) :
  `C:\Users\Neophilis\Documents\cine-devinette\build\pt-continent-fooocus\explorer\jouable3q_f1\index.html`
  (et `tool/jouable3q_template.html`). Règles à reprendre :
  - 1 ★ par énigme trouvée, 5 ★ = zone conquise. Région ouverte si non réserve ET (★ totales ≥ seuil de son rang dans
    `ordre` OU une de ses zones déjà touchée/conquise).
  - Zone jouable si sa région est ouverte et : déjà touchée, OU porte d'entrée (les 2 zones écrites les plus proches,
    vue de dessus, du centre de la région précédente dans `ordre` ; pour le Cœur : les 2 plus proches de « Blockbusters · 1 »),
    OU une voisine conquise, OU une voisine pictos qui touche elle-même une zone conquise, OU (île sans voisine) la moitié
    des autres zones écrites de sa région conquises.
  - Visuels : réserve = brume blanche floue ; région fermée = voile sombre ; zone fermée dans une région ouverte = voile
    plus léger et nom caché ; conquise = teinte de la région ; ouverte = léger voile chaud + liseré doré ; « nouvelle »
    = liseré doré épais. Frontières fines entre zones, plus marquées entre régions.
  - Vue inclinée 15° (perspective), pan/pincer, entrée dans une région = zoom vers son cadre puis fondu vers le gros plan.
  - Saisie tolérante (pour les pictos) : minuscules, sans accents (œ→oe, æ→ae, ß→ss), ponctuation → espace, retirer UN
    article initial (le, la, les, l, un, une, des, the, a, an), retirer les espaces ; accepter titre FR et US (avec « & »
    → « et » / « and » / rien) ; exact, ou distance de Levenshtein 1 si ≥ 6 caractères.

## À faire (v0)
1. **Drapeau `INTERNAL_BUILD`** (`bool.fromEnvironment`) : ne pas lancer `_initBackgroundServices` (ni Firebase, ni
   consentement, ni pubs, ni notifications). Injecter un `NoAdService extends AdService` : pub récompensée = accordée tout
   de suite (pour tester les jokers), pub forcée = rien. Masquer la sauvegarde Google. Multijoueur et classement : lieux
   visibles sur la carte mais « Bientôt dans la version de test » (le backend est celui de la vraie PT : ne RIEN y écrire).
2. **Android** : avec `PT_TEST_BUILD=1`, libellé « PT 2 Continent » (garder l'applicationId `com.example.cine_devinette`).
   Release : si `key.properties` manque, signer avec la clé debug (APK interne uniquement). Ne copier aucune clé.
3. **Données de carte** : `pubspec.yaml` (assets/continent/, assets/pictos/), chargeur `map.json`, décodage des masques
   en octets bruts une fois, `MapProgress` (SharedPreferences `pt2_map_v1`) : énigmes trouvées/ratées par clé
   « monde-niveau », pictos trouvés par film, zones « nouvelles », bonus nom rouge, premier lancement. Règles d'ouverture
   ci-dessus, dans une classe pure testable. 8 zones pictos JOUABLES : 5 pictos chacune (répartition stable, dans
   l'ordre de `pictos.json`) ; les 60 autres pictos restent en réserve (prochaines zones) — le noter dans le code.
   Les étoiles des pictos comptent (5 par zone pictos).
4. **Écran Continent** (remplace l'accueil après l'intro) : image + calque d'états peint au pixel depuis le masque
   (recalculé quand la progression change), étiquettes de régions (nom, « x/y ★ », barre, « 🔒 à N ★ »), inclinaison 15°,
   pan/pincer, toucher une région ouverte → écran Région. Barre du haut : ★ totales, % du continent, jokers, boutons
   réglages / boutique / aide (dialogues existants), profil.
5. **Îles / lieux spéciaux** autour du continent, avec leurs indicateurs : Phare du Défi (→ `DefiScreen`, pastille « ! »
   si le défi du jour n'est pas fait), Île de l'Énigme de la semaine (→ `EnigmeScreen`, pastille si non résolue,
   compte à rebours sinon), Roue du jour (→ `DailyWheelDialog`, pastille si disponible), Arène (multijoueur, « bientôt »
   en interne), Archipel des événements et Îles de la Frise (« bientôt », cadenas). Halo qui pulse sur ce qui attend le joueur.
6. **Écran Région** : gros plan `r<id>.jpg` + calque, étiquettes de zones (nom, « ★ n/5 », rubans NOUVELLE / 🔒),
   flèche qui pulse vers la zone conseillée (ouverte, non conquise, la plus proche de la dernière jouée), retour au continent.
   Toucher une zone ouverte → fiche de zone (5 énigmes : à faire / trouvée ★ / ratée, bouton Jouer).
7. **Énigme écrite** : mode « énigme seule » dans `GameState` (`startSingle(world, level)` : worldIndex,
   currentLevelNumber, remainingLevels = [level], gameStarted, loadPuzzle, drapeau singleMode ; NE PAS passer par
   `enterWorld`). `GameScreen` reçoit des paramètres optionnels (monde, niveau, rappel de fin) : en mode seul, pas de
   `WorldIntroOverlay`, et `_onNextLevel` rend la main (résultat : trouvée/ratée/passée, essais, jokers) au lieu du choix de
   monde. Jokers, pubs récompensées, révélation : inchangés. Fond : remplacer `SciFiBackground` en mode seul par le gros
   plan de la région, flouté et assombri (vignette), le reste de la page identique. Bouton de la révélation : « Énigme
   suivante » (suivante non trouvée de la zone) ou « Retour à la carte » si la zone est finie. Garder un crochet pour la
   pub forcée (même fréquence que la v1, sans effet en interne).
8. **Bonus nom rouge** : après une énigme trouvée dont p1 ou p2 a un `decoy` ET un `decoyFilm` (FR ; `…Us` en anglais),
   carte bonus avec 4 titres (le bon + 3 autres films de la base, au hasard stable), 1 essai, ruban sur l'énigme si réussi.
   (Seulement ~75 leurres sur 394 ont un decoyFilm : c'est normal, on complétera le contenu plus tard.)
9. **Énigme en pictos** : écran avec l'image (zoomable), saisie tolérante (règles ci-dessus, FR + US), 3 essais ;
   joker Indice = afficher `texte` (consomme `hintCount`) ; joker Révéler = donner la réponse (consomme `revealCount`,
   l'énigme compte comme ratée-révélée, pas d'étoile) ; révélation avec titre + `texte`.
   **Remplacé le 26/11 (Damien : « c'est un QCM »)** : plus de saisie. Sous l'image, 4 réponses à toucher (bon titre +
   3 pièges de `assets/pictos/pieges.json`, titre FR ou US selon la langue, ordre mélangé mais stable). 2 essais : bonne
   réponse au 1er ou 2e toucher = 1 ★ (comme les énigmes écrites, une erreur ne retire pas l'étoile) ; piège touché =
   barré en rouge « Piège ! » ; 2e piège = ratée (pas d'étoile, à retenter). Jokers : 🎬 Indice (`texte`) et ✂️ Retirer
   2 pièges (stock Éliminer, laisse 2 réponses). Pièges touchés, joker et indice gardés dans `MapProgress` (clé `qcm`)
   tant que le Storyboard n'est pas fini. Contrôle des pièges : `test/continent_pieges_test.dart`.
   **v0.7 (26/11 soir)** : 128 Storyboards ; chaque film garde sa zone d'un export à l'autre (`PICTOS_GARDER`), une
   zone incomplète reste « Bientôt » (5 ★ pour la conquérir) ; `texteUs` (description des cases en anglais) ; jokers
   fixés en bas de l'écran, image réduite pour que les 4 réponses tiennent au-dessus (`docs/captures-v07`).
10. **Premier lancement** : quelques bulles d'aide (toucher une région ; une zone = 5 énigmes ; les étoiles ouvrent de
    nouvelles régions ; les îles = défis), puis le dialogue d'instructions existant. Le tutoriel de la v1 (4 énigmes)
    peut rester accessible depuis l'aide.
11. **Tests** : unitaires pour la saisie tolérante, les règles d'ouverture (`MapProgress`), le chargement de `map.json` ;
    les tests existants doivent passer, sauf ceux que le nouveau flux rend caducs (les adapter ou les marquer, et le dire).
12. **APK et téléphone** : voir « Règles du studio ». APK release avec `PT_TEST_BUILD=1` et
    `--dart-define=INTERNAL_BUILD=true`, contrôle aapt (paquet com.example.cine_devinette, libellé), installation sur le
    OnePlus, lancement, captures (carte, région, fiche de zone, énigme, picto, bonus, îles).

## Règles du studio (obligatoires)
- Verrous dans `C:\Users\Neophilis\Documents\cine-devinette\captures-stores\reseaux\outils\` :
  `VERROU-gradle.txt`, `VERROU-gpu.txt`, `VERROU-telephone-test.txt`. Prise en noclobber (`set -C; echo "PT prime (agent PT2) — $(date +%H:%M) — quoi" > fichier`),
  seulement si le fichier n'existe pas ; supprimé dès la fin, même en cas d'échec. Un build Gradle ne démarre que si
  VERROU-gradle est libre ET (VERROU-gpu libre OU ≥ 25 Go de mémoire validée libres). Si c'est pris : attendre et réessayer
  toutes les 5 minutes (une autre session construit la 1.0.0 du Jardin ce soir, prioritaire).
- Jamais `gradlew --stop`, jamais `taskkill /IM` (processus partagés), seulement son propre PID.
- Tests : `timeout 600 flutter test … > fichier 2>&1`, jamais d'attente de flux dans un testWidgets.
- Avant un build : afficher `pwd` et vérifier `name:` de pubspec.yaml ; après : date de l'APK + `aapt dump badging`
  (`ls -d /c/Android/build-tools/* | tail -1`/aapt.exe).
- Téléphone de test : OnePlus 9, toujours `adb -s a08208ab`. Prendre VERROU-telephone-test.txt (15 min max). Avant de lancer quoi
  que ce soit : `adb -s a08208ab shell dumpsys power | grep mLastUserActivityTime` — si l'activité date de moins de
  120 000 ms, quelqu'un tient le téléphone : installer seulement (`install -r`), ne rien lancer. Ne jamais ouvrir les comptes
  Google, Instagram ou TikTok du téléphone. Si `install -r` échoue pour une signature différente (ancienne « PT test ») :
  NE PAS désinstaller, s'arrêter et le signaler. Captures : `adb exec-out screencap -p > f.png` ; coordonnées par `uiautomator dump`.
- Ne jamais toucher à `Documents\cine-devinette` (sauf lire), ni à Firebase/AdMob/stores, ni au compte Google.
- Écrire les gros fichiers avec l'outil d'écriture, pas en heredoc (antislashs et apostrophes cassent le shell).

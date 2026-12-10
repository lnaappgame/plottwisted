# Mode Soirée : compte rendu de la phase 1 (21/11/2026)

Branche `soiree`, partie de `b016b7c`. Rien n'a été poussé. `main`, `noel-avent` et la version de `pubspec.yaml` (1.0.15+21) n'ont pas bougé.
Spec suivie : `notes/pt-mode-soiree-2026-11-21.md` (v2, décisions de Damien).

## Ce qui est fait

### Moteur de partie, en Dart pur (`lib/soiree/`)
- **Configuration** : Famille ou Amis, nombre de joueurs (2 à 30), 2 à 4 équipes (nom et couleur), et un maître du jeu (MJ) dédié ou tournant. Le MJ dédié n'est proposé que si le nombre de joueurs est impair. Il faut au moins un joueur par équipe, plus le MJ dédié. La configuration se sérialise en JSON (pour le salon de la phase 2).
- **Machine à états** : configuration → manche 1 → manche 2 → manche 3 → finale → fin. Chaque manche s'ouvre sur un carton d'annonce (règles et scores).
- **Couche transport abstraite** (`PartyTransport`) : le moteur envoie et reçoit des actions (buzz, validation ✓/✗ avec bonus, choix A/B/C/D, fin des 10 s, lancer de dés, proposition de titre, question suivante, passer…). Il n'applique que les actions qui lui reviennent, dans l'ordre. Chaque action porte un horodatage de l'**horloge commune** (`PartyClock`) et l'identifiant de son émetteur, et se convertit en JSON. Les manches minutées calculent tout à partir de ces horodatages, jamais de l'heure de l'appareil qui applique l'action. Plusieurs téléphones qui rejouent le même journal d'actions obtiennent donc le même état. Phase 1 : `LocalPartyTransport`, sur un seul appareil.
- **Tirage déterministe** : une graine par partie (la même pour tout le salon en phase 2). La revanche reprend la même configuration avec une nouvelle graine.

### Règles des manches (`party_rounds.dart`, `party_rules.dart`)
| Manche | Ce qui est codé |
|---|---|
| 1. Le Pitch | Un mot de plus toutes les 0,7 s (un nom de personnage compte pour un mot). 3 points dans le premier tiers du pitch, 2 dans le deuxième, 1 ensuite. Bonus +1 si le pitch affiche un nom rouge avec son `decoyFilm` et que l'équipe donne ce film. Le pitch se fige au buzz. En cas d'erreur, l'équipe est bloquée sur ce pitch, la main passe et le pitch reprend là où il s'était arrêté. « Personne ne trouve » permet de passer. |
| 2. Choix absurde | Une question par équipe à tour de rôle, 2 par équipe. Lecteur : le MJ dédié, ou un joueur d'une autre équipe. La rotation garantit que le lecteur n'est jamais dans l'équipe interrogée et que chaque équipe lit autant de questions que les autres. Écran du lecteur : la question, les 4 réponses, la bonne réponse derrière un appui long. Puis 4 gros boutons A B C D pour l'équipe interrogée. 2 points par bonne réponse. |
| 3. Ping-pong | 10 s par tour, validées ✓ ou ✗. Une équipe qui sèche (✗ ou temps écoulé, avec 0,8 s de grâce pour le validateur) sort du thème. Quand il ne reste qu'une équipe en jeu, le point (3) va à la **dernière équipe qui a bien répondu**. Si personne n'a encore bien répondu, la dernière équipe en jeu tente sa chance. Le MJ peut arrêter le thème (liste épuisée) : la même règle s'applique. La liste de référence s'affiche à la fin du thème. |
| Finale « Double twist » | 3 pitchs piégés affichés en entier. Les équipes buzzent pour le titre (5 points). L'équipe qui l'a trouvé a la main pour le twist : l'acteur caché derrière le nom rouge, ou le film d'où vient ce nom (5 points). En cas d'erreur, elle est bloquée et les autres équipes peuvent buzzer. |
| Finale aux dés (moteur seulement) | 2 dés de 1 à 6 (valeurs tirées par l'appareil qui lance, transmises dans l'action). Lettres d'avance = arrondi(score × total des dés ÷ 10), plafonnées à (lettres du titre ÷ 2) − 1. Compte à rebours de 3 s, puis une lettre de plus par seconde pour tout le monde, dans un ordre commun tiré de la graine. Une mauvaise proposition bloque l'équipe 3 s. La première équipe qui trouve gagne la partie et passe première au classement, quel que soit son score. Saisie tolérante : accents, casse, ponctuation, espaces, article de tête (le, la, les, l', un, une, des, the, a, an), et « & » = « et » = « and ». |

**Plus d'équipes, plus de questions** : 6, 8 ou 10 pitchs en manche 1, et 2, 3 ou 4 thèmes en manche 3, pour 2, 3 ou 4 équipes. La manche 2 suit (2 questions par équipe).

### Écrans, sur un seul téléphone
- Accueil : bouton « 🎉 MODE SOIRÉE » sous « Multijoueur », derrière `kSoireeModeEnabled` (`lib/soiree/party_config.dart`). **La constante vaut `true` sur la branche** pour le test web ; il faudra la remettre à `false` si la branche est fusionnée avant la 1.0.17.
- Configuration : court texte d'introduction ; Famille ou Amis, avec le texte d'explication de chacun ; joueurs (− / +) ; 2, 3 ou 4 équipes avec un nom modifiable et une pastille de couleur ; question sur le MJ si le nombre de joueurs est impair, sinon explication du rôle tournant ; message d'erreur si la configuration n'est pas jouable.
- Partie : buzzers sur l'écran partagé. Ils réagissent dès que le doigt touche l'écran, et deux équipes peuvent appuyer en même temps. À 2 équipes, un buzzer par moitié (celui du haut retourné pour l'équipe d'en face). À 3 ou 4 équipes, un par coin (3 équipes : deux en haut, un en bas sur toute la largeur). Le bandeau des scores reste toujours visible. La réponse est cachée derrière un appui long pour le MJ. Une croix permet de quitter, avec confirmation (le bouton retour aussi).
- Fin : podium (égalités au même rang), « REVANCHE ? », « Partager » (texte du classement avec médailles et lien `…/go/?s=p-soiree`, via `ShareService`), « ACCUEIL ».
- **Aucune pub** : les écrans du mode n'appellent jamais `AdService`.
- Effets sonores (juste ou faux) et vibration au buzz, selon les réglages du joueur.
- Tous les textes sont en FR et en EN (`partyXxx` et `homeParty` dans les ARB, régénérés avec `flutter gen-l10n`).

### Contenu d'essai (`lib/data/soiree_data.dart`), une soirée
- **Manche 1** : 15 énigmes de la base, désignées par monde et titre (rien n'est recopié). Famille : 7 dessins animés du monde 24 (Toy Story, La Reine des neiges, Zootopie, Le Roi lion, Ratatouille, Kung Fu Panda, Monstres et Cie). Amis : 8 pitchs à nom rouge avec `decoyFilm` (mondes 32, 33 et 35 : Top Gun : Maverick, Forrest Gump, Le Cinquième Élément, Speed, Casino Royale, Kill Bill, Ghost, Sister Act). En famille, les manches 1 à 3 affichent les vrais noms (en vert) : pas de nom rouge, donc pas de bonus.
- **Finale** : 6 pitchs piégés (Famille : Wonka, E.T., Les 101 Dalmatiens ; Amis : Oppenheimer, Bullet Train, Napoléon). Le twist reste pour la finale, même en famille.
- **Manche 2** : 8 questions, toutes `aRemplacer: true`, avec un badge « Question d'essai » sur l'écran du lecteur. Ce ne sont pas encore des « choix absurdes ». Ce sont des faits sûrs tirés de la base (par exemple le film d'où vient un nom rouge, ou « Scar est l'oncle de Simba ») : aucun titre québécois, aucune traduction étrangère. Chaque question a un champ `source`.
- **Manche 3** : trois thèmes avec une liste de référence :
  - les films avec Tom Cruise, 41 films de 1983 à 2025 ; ses tout premiers rôles (Endless Love, Taps, Losin' It, All the Right Moves) ne sont pas repris ;
  - les longs métrages Pixar, de Toy Story à Elio (2025) ;
  - les films Harry Potter et Les Animaux fantastiques (11 films).

  Les 4 thèmes de Damien (« le héros est chauve », « prénom en J », « le héros meurt », « le méchant gagne ») sont marqués `aCompleter: true`, sans liste. Ils restent jouables, mais ne passent qu'après les thèmes complets (le cas d'une partie à 4 équipes). **Les listes Tom Cruise et Pixar sont à revérifier sur Allociné et IMDb avant la sortie.**
- Chaque question porte une étiquette `family`. En mode Famille, les questions étiquetées passent en premier ; en mode Amis, les autres.

### Mesure (`AnalyticsService`, même consentement que le reste)
- `party_start` {mode: `single` | `connected`, teams, players, family: 0/1}. Firebase n'accepte pas les booléens, d'où 0/1, comme `wheel_spin`.
- `party_round` {round: 1, 2, 3, ou 4 pour la finale, seconds}.
- `party_end` {seconds, rematch: 0/1}. Il part en quittant l'écran de fin : 1 avec « Revanche ? », 0 avec Accueil ou retour. Une partie abandonnée en cours n'envoie pas `party_end`.
- `share` {content: `party_score`}.
- `party_join` {via} reste pour la phase 2.

### Contrôles
- `flutter analyze` : aucune alerte dans les fichiers créés ou modifiés. Le total (2 201) est celui de la base de départ : les `withOpacity` existants et les erreurs connues de `tool/export_xlsx.dart`.
- `flutter test` : **361 tests, tous verts**, dont 41 nouveaux :
  - `test/soiree_engine_test.dart` (37) : points de chaque manche, rotation du MJ, règle de la dernière équipe au ping-pong, enchaînement des manches de 2 à 4 équipes, formule des lettres d'avance, course aux dés, tolérance de saisie, contenu, JSON des actions ;
  - `test/soiree_screen_test.dart` (3) : partie complète à 2 équipes puis revanche, 4 équipes en anglais avec MJ dédié, configuration ; tout à 360 × 640 avec le texte agrandi, sans débordement ;
  - 1 test du partage dans `test/share_service_test.dart`.
- Construction web faite ; aucune construction Android ni iOS, aucun Gradle. Avant la construction : `pwd` = le worktree, `name: cine_devinette`, verrous Gradle et GPU libres.
- Essai dans le navigateur, au format téléphone : accueil, Mode Soirée, configuration (Amis, 3 équipes), manche 1. Le buzz, la validation et le bonus marchent (1 + 1 = 2 points, avec la fiche de réponse).

## Fichiers
- Moteur : `lib/soiree/party_config.dart`, `party_clock.dart`, `party_actions.dart`, `party_transport.dart`, `party_rules.dart`, `party_content.dart`, `party_rounds.dart`, `party_engine.dart`.
- Contenu : `lib/data/soiree_data.dart`.
- Écrans : `lib/screens/soiree_setup_screen.dart`, `lib/screens/soiree_party_screen.dart`, `lib/widgets/soiree_widgets.dart`, et l'entrée dans `lib/screens/home_screen.dart`.
- Services : `lib/services/analytics_service.dart` (4 évènements), `lib/services/share_service.dart` (`sourceParty`, `partyRanking`).
- Textes : `lib/l10n/app_fr.arb`, `app_en.arb` et les fichiers générés.
- Tests : `test/soiree_engine_test.dart`, `test/soiree_screen_test.dart`, `test/share_service_test.dart`.

## Comment jouer (web)
- Build : `C:\Users\Neophilis\Documents\cine-devinette\.claude\worktrees\agent-a650cf163b3a2a1ee\build\web`. Le dossier `build/` n'est pas versionné. Si le worktree disparaît, refaire `flutter build web` sur la branche `soiree`.
- Servir le dossier en local, par exemple :
  `dart run C:/Users/Neophilis/Documents/cine-devinette/captures-stores/reseaux/outils/range_server.dart <dossier build/web> 8947`
  puis ouvrir `http://localhost:8947/`, de préférence dans une fenêtre au format téléphone.
- Pour le publier sous un sous-dossier (GitHub Pages), reconstruire avec `--base-href /plottwisted/soiree/` (par exemple).
- Accueil → « 🎉 MODE SOIRÉE » → configuration → « LANCER LA SOIRÉE ». Sur ordinateur, un clic vaut un toucher, et l'appui long (réponse cachée) se fait en gardant le bouton de la souris enfoncé.
- Au premier chargement web, les émojis peuvent s'afficher en carrés pendant quelques secondes, le temps que la police d'émojis arrive. C'est le cas dans tout le jeu, pas seulement dans ce mode.

## Choix à valider par PT prime ou Damien
- Le nombre de questions par manche (ci-dessus) et la vitesse du pitch (0,7 s par mot) sont réglables dans `PartyRules`.
- Au ping-pong, une équipe qui sèche sort du thème : à 3 ou 4 équipes, les autres continuent jusqu'à ce qu'il n'en reste qu'une.
- La finale « Double twist » s'ajoute aux scores (5 + 5) : ce n'est pas une victoire directe. Seule la finale aux dés donne la victoire directe.
- Pas de vidéo facultative à la fin pour l'instant : aucune pub du tout.

## Ce qui reste pour la phase 2 (mode connecté)
- **Transport Firestore** (`FirestorePartyTransport`, qui implémente `PartyTransport`) :
  - un document de salon (`PartyConfig.toJson()`, code de 4 lettres, hôte, membres et rôles : équipe ou MJ) ;
  - une sous-collection d'actions en journal ordonné (numéro de séquence attribué en transaction), que chaque téléphone rejoue ;
  - le premier buzz écrit l'emporte ; les points se calculent sur l'horodatage `at`.

  Le moteur ne change pas.
- **Horloge** : calculer `SystemPartyClock.offsetMs` à partir de l'heure du serveur (écrire un `serverTimestamp`, le relire, prendre la médiane de quelques mesures).
- **Règles Firestore** à coller dans la console, avec l'accord de Damien :
  - lecture et écriture réservées aux membres du salon (authentification anonyme) ;
  - actions en ajout seul, avec `by == request.auth.uid` ;
  - validations ✓/✗ réservées au MJ ou à une autre équipe ;
  - nettoyage des vieux salons (TTL).
- **Rejoindre** : code de 4 lettres et QR code (QR à afficher ; scan par lien profond `…/go/?salon=CODE` ou par un lecteur, ce qui veut dire une nouvelle dépendance et l'autorisation caméra), et l'évènement `party_join` {via: code | qr}. Un joueur qui n'a pas l'appli doit l'installer : c'est le levier de diffusion.
- **Écrans connectés** :
  - lobby ;
  - buzzer plein écran sur chaque téléphone ;
  - touches A-D sur les téléphones de l'équipe interrogée et question sur celui du lecteur ;
  - **finale aux dés** : lancer animé, saisie au clavier, lettres révélées par équipe (le moteur `DiceFinal` est prêt et testé ; l'indice affiché est pour l'instant le pitch, à remplacer par un texte de type « énigme de la semaine ») ;
  - gestion des déconnexions, de l'hôte qui part et des arrivées en cours de partie ;
  - test à plusieurs téléphones.

## Ce qui reste pour la phase 3 (contenu)
- 5 soirées et le pack de Noël (18/12), au rythme jeudi, vendredi, samedi. Il faudra un mécanisme de choix de la soirée : pour l'instant, une seule soirée est codée en dur (`kSoireeEssai`).
- La vraie manche 2, écrite et sourcée par Cowork (titres québécois, traductions, faits incongrus, avec trois fausses réponses crédibles), pour remplacer toutes les questions `aRemplacer`.
- Les listes de référence des thèmes de Damien, et la relecture des listes Tom Cruise et Pixar.
- L'étiquette « famille » à vérifier aussi pour la version anglaise quand le film US diffère du film FR (c'est le cas de certaines énigmes de la base, par exemple au monde 18).
- La relecture de Damien, puis la sortie en 1.0.17 le 11/12 (`kSoireeModeEnabled` à vérifier à ce moment-là).

# Mode Soirée : compte rendu de la phase 3, le contenu et les 3 soirées + Noël (21/11/2026)

Branche `soiree` (worktree `agent-a650cf163b3a2a1ee`), à la suite de la phase 2 (`c2c3dc0`). Rien n'a été poussé. `main`, `noel-avent` et la version de `pubspec.yaml` n'ont pas bougé. Aucun build (ni Android, ni iOS, ni web, ni Gradle) : seulement `flutter test` et `flutter analyze`. `kSoireeModeEnabled` reste à `true` sur la branche.
Règles Firestore : **aucun changement** (`firestore.rules` n'a pas été touché ; le champ `content` du salon existait déjà, limité à 40 caractères, et les ids de soirée en font moins de 10).

Commits :
- contenu : manches 2 et 3 sourcées, 3 soirées + Noël, répliques de nanars, énigme de la finale ;
- écrans : choix de la soirée, contenu du salon, lancer de dés animé ;
- ce compte rendu.

## Ce qui est fait

### Manche 2, « Choix absurde » (40 questions)
- Les 30 questions M2-01 à M2-30 et les 10 de Noël N2-01 à N2-10 sont dans `lib/data/soiree_banks_data.dart`, générées depuis `notes/pt-banc-essai/cowork-soiree-contenu.md` (texte et sources repris tels quels ; la bonne réponse est en A dans les données, comme chez Cowork).
- **Mélange identique sur tous les téléphones** : `answerOrder(seed, id, n)` (dans `party_content.dart`) donne l'ordre d'affichage à partir de la graine de la partie et de l'id de la question, avec un petit générateur maison (xorshift32 sur un hachage FNV de l'id), sans le `Random` de Dart ni aucun hasard local, donc le même sur iPhone, Android et web. `resolveChoice(..., seed:)` l'applique.
- Tests : la bonne réponse tombe sur A, B, C et D selon les questions ; deux moteurs avec la même graine donnent le même ordre (et les mêmes lettres correctes) ; une autre graine, un autre ordre ; l'ordre est toujours une permutation et la bonne réponse reste la bonne.
- La correction M2-04 « Les Incroyable » (sans s) est gardée telle quelle.

### Manche 3, « Ping-pong » (20 thèmes)
- Les 15 thèmes M3-01 à M3-15 et les 5 de Noël N3-01 à N3-05, avec leurs listes de référence (au moins 8 entrées chacune), dans le même fichier. Les listes de Cowork n'ont ni année ni titre anglais : elles sont affichées telles quelles (`RefFilm.fr`), notes entre parenthèses comprises.
- **N3-05** (acteurs du Père Noël) : drapeau `byActor`, intitulé « À vous ! Citez un acteur ! » à la place de « Citez un film ! ».
- La mention « Liste indicative : c'est le maître du jeu (ou l'équipe adverse) qui tranche » reste en tête de chaque liste (déjà en phase 2).
- **Thèmes qui révèlent une fin** (M3-05 « le héros meurt », M3-06 « le méchant gagne ») : drapeau `adultsOnly`, jamais proposés en mode Famille, même pour compléter (Cowork : amis seulement).
- Corrections de la contre-vérification prises en compte (N3-01 : fiche Pathé Home, NF-2, M3-03, M3-14) ; un test les vérifie.

### Répliques de nanars
- R-01 à R-15 ajoutées dans `soiree_pause_messages.dart` avec film, année et source (page Nanarland, ou AlloCiné pour R-15). Texte exact, fautes et lettres étirées comprises.
- Famille : les 12 marquées « famille » (jamais R-10, R-14, R-15) ; Amis : les 15. Elles s'affichent chez les équipes qui ne voient plus les lettres.
- Anglais : la VO pour R-01 (donnée par Nanarland), la traduction littérale de Cowork pour les autres (ce n'est pas la réplique d'origine).

### Les 3 soirées et Noël (`lib/data/soirees_data.dart`)
| Soirée | Pitchs Famille | Pitchs Amis | Manche 2 | Manche 3 | Finale aux dés | Double twist |
|---|---|---|---|---|---|---|
| 1 : Avant-première | 10 | 10 | 10 (5 famille, 5 amis) | 5 thèmes | Jack Sparrow (famille), Les Dents de la mer (amis) | 2 famille + 3 amis |
| 2 : Salle comble | 10 | 10 | 10 (5 + 5) | 5 thèmes | Barbie, Apocalypse Now | 2 + 3 |
| 3 : Clap de fin | 10 | 10 | 10 (6 + 4) | 5 thèmes | Katniss Everdeen, Sueurs froides | 1 + 3 |
| Noël | 10 (tous famille) | les mêmes | 10 (N2) | 5 (N3) | NF-1 ou NF-2 selon la graine | 3 |

- **4 équipes** : 10 pitchs, 8 questions de manche 2, 4 thèmes, dans chaque soirée et chaque public (un test le vérifie pour les 4 soirées en Famille comme en Amis).
- Pitchs Famille : monde 24 (animation) en premier, puis des films tous publics des mondes 2, 7, 12, 22, 27 ; vrais noms. Pitchs Amis : mondes 31 à 35, nom rouge et `decoyFilm`, donc bonus du nom rouge sur tous (un test le vérifie).
- Finale aux dés : une énigme de type « énigme de la semaine » par public et par soirée, tirée de `kEnigmes` (texte et sujet de la base de PT, versions anglaises comprises). Pour Noël, NF-1 et NF-2 de Cowork. Elle remplace le premier pitch piégé. Le plan de partie choisit : mode connecté = énigme de la finale, un seul téléphone = « Double twist » avec 3 pitchs piégés.
- **Aucune question ne se répète d'une soirée à l'autre** : test sur les pitchs (finales comprises), les questions, les thèmes et les énigmes de finale.
- **Noël verrouillé jusqu'au 18/12/2026**, date locale (`unlockAt: DateTime(2026, 12, 18)`), visible avec « Disponible le 18 décembre » (« Available on December 18 » en anglais). Forcer le déverrouillage : `kSoireeUnlockAll = true` (dans `soirees_data.dart`), ou injecter la date (`SoireeSetupScreen(now: ...)`, `isSoireeUnlocked(s, now: ...)`).
- **Règle rouge ou violet** : `resolvePitch` donne aussi l'acteur caché derrière un nom violet (sans film d'origine, donc sans bonus). Aucun des pitchs choisis n'est violet : c'est prêt si Damien en veut, et testé sur la base.

### Choix de la soirée
- Écran de configuration : une section « LA SOIRÉE » avec les 4 soirées (nom, phrase, cadenas pour Noël). Le choix est transmis au salon (`PartyRoomSession.create(content:)`) : le champ `content` porte l'id (`soiree-1`, `soiree-2`, `soiree-3`, `noel`), et chaque téléphone joue le contenu de `soireeForRoom(room.content)`. Les anciens salons (`essai`) gardent la soirée d'essai ; un id inconnu retombe sur la soirée 1.
- Un seul téléphone : la soirée choisie est passée à l'écran de partie.

### Lancer de dés animé
- `lib/widgets/party_dice.dart` : deux dés, faces qui défilent 1,2 s (au plus 1,5 s) puis s'arrêtent sur les valeurs du journal de partie. Purement visuel : le hasard de l'animation n'entre jamais dans la partie.

## Nombre de tests
`flutter test` : **413 tests, tous verts** (395 en fin de phase 2, soit 18 nouveaux : 14 sur le contenu des soirées dans `test/soiree_content_test.dart`, 1 sur les répliques de nanars, 3 sur l'écran : choix de la soirée en deux cas, et lancer de dés). `flutter analyze` : aucune erreur ni alerte dans `lib` et `test` ; les seules erreurs du projet sont celles, déjà présentes, de `tool/export_xlsx.dart` (paquet `excel` absent).

## Ce qui reste
- **Lien profond** (App Links Android et Universal Links iOS) : le QR mène toujours au store. Non fait, à la demande.
- **Image de score à partager** : toujours le texte seul. Non fait, à la demande.
- Reprise par l'hôte après un plantage (déjà noté en phase 2).
- Version anglaise du contenu de Cowork : voir « Contenu manquant ».
- `kSoireeModeEnabled` à vérifier avant toute fusion dans une version des stores (sortie prévue en 1.0.17).
- Pas de nouvelle chaîne publiée côté stores ni côté confidentialité : rien à changer depuis la phase 2.

## Contenu manquant (rien n'a été comblé ni inventé)
1. **Anglais** : le fichier de Cowork est en français seulement (titres québécois, titres allemands et japonais retraduits en français, listes de références sans titres anglais). En anglais, les questions de manche 2, les noms des thèmes, les listes de manche 3 et NF-1 / NF-2 s'affichent donc en français ; il n'y a pas de titre québécois à traduire pour un joueur anglophone. Les pitchs, les énigmes de la base de PT, les messages de la pause et les noms de soirée sont bien bilingues. Un salon dont l'hôte est anglophone joue Noël avec une énigme de finale en français : à traiter avant de proposer Noël en anglais (ou de masquer Noël en anglais).
2. **Années et titres anglais des listes de manche 3** : aucune année n'est affichée (le fichier n'en donne pas).
3. **Manche 2 en famille à 4 équipes** : il y a 16 questions « famille » pour 14 « amis » en tout. Les soirées 1 et 2 ont 5 questions de chaque public, la soirée 3 en a 6 « famille » et 4 « amis » ; or 4 équipes jouent 8 questions. Une soirée en Famille à 4 équipes joue donc 5 ou 6 questions famille et 2 ou 3 questions marquées « amis » (par exemple Very Bad Trip), de même pour les Amis. Pour une manche 2 « pure » à 4 équipes, il faudrait environ 12 questions de chaque public par soirée.
4. **Manche 3 en famille** : seulement 7 thèmes « famille » sur 15 (6 en famille, 1 dans la soirée 3). La soirée 3 en Famille à 4 équipes joue 1 thème famille et 3 thèmes amis (sans fin révélée : Di Caprio, Belmondo, chauve, prénom en J version adultes).
5. **Double twist** : la soirée 3 n'a qu'un pitch « famille » pour la finale, les autres sont complétés avec des pitchs « amis » (noms piégés, comme prévu).
6. **Pitchs de Noël** : la base de PT n'a pas de pitchs de films de Noël. Les 10 pitchs de la manche 1 de Noël sont des films tous publics de la base, sans lien avec Noël. Le Père Noël du calendrier de l'Avent (branche `noel-avent`) pourrait fournir de vrais pitchs de Noël après fusion.
7. **Énigmes de finale des soirées 1 à 3** : elles viennent des énigmes de la semaine déjà dans la base de PT (rotation hebdomadaire de PT) ; un joueur qui a vu l'énigme de la semaine peut la reconnaître. Cowork n'en a écrit que pour Noël.

## Points à valider par Damien
1. **Étiquettes « famille » des pitchs** (choix de PT, pas de Cowork) : dessins animés, Harry Potter, Narnia, Marvel, Jumanji, La Momie, The Mask, Aquaman, etc. À relire, surtout The Mask, La Momie, Aquaman, Wonder Woman et Edward aux mains d'argent.
2. **Noms des soirées** : « Avant-première », « Salle comble », « Clap de fin », « Soirée de Noël ».
3. **M3-06 (« le méchant gagne »)** : Cowork propose de retirer Lecter (Le Silence des agneaux) s'il veut une liste sans débat ; M3-15 en version adultes, M3-04 et M3-15 se recoupent (Titanic, Jack Sparrow) mais sont dans deux soirées différentes.
4. **Anglais** : voir plus haut, que faire de Noël en anglais ?
5. **Dés** : 1,2 s de lancer ; la valeur reste celle du journal.
6. **Déverrouillage de Noël** : date locale du téléphone de l'hôte ; un invité peut rejoindre un salon de Noël avant le 18/12 si l'hôte l'a ouvert (le verrou est à la création du salon). L'heure du téléphone se règle à la main : le verrou n'est pas une sécurité.

## Phase 4 : retours du test du 21/11

Premier test de Damien, plusieurs fenêtres Chrome. Corrections sur `soiree`, sans build (PT prime fait le build web). **Règles Firestore : aucun changement** (voir plus bas).

### Manche 1 : Le Pitch
- **MJ dédié** : son écran montre tout de suite le pitch en entier, le titre et la réponse du bonus (film du nom rouge), sans attendre le mot à mot (réservé aux équipes). Sans MJ dédié, rien ne change.
- **Chrono de réponse de 10 s** après un buzz, affiché pour tous (`PartyRules.pitchAnswerMs`). À 0, la main passe comme pour une mauvaise réponse : l'hôte envoie `timeout` (même type et mêmes champs que pour le ping-pong, 0,8 s de grâce), le moteur le traite comme un ✗ (`PitchRound.buzzAtMs`, `answerRemainingMs`). Le MJ ou l'équipe qui valide peut trancher avant.

### Peu de joueurs
- `PartyConfig.offersDedicatedGm(players, teamCount:)` : MJ dédié seulement si le nombre de joueurs est impair, au moins 3, et assez grand pour qu'il reste un joueur par équipe. Même règle dans le salon (`gmOffered`).
- On ne lance pas la soirée tant que 2 équipes n'ont pas chacune un joueur (déjà bloqué par `startProblem` : équipe vide) ; test à 2 joueurs ajouté.

### Manche 2 : Choix absurde
- Écran du lecteur : la question et les 4 propositions restent affichées pendant tout l'étape de réponse ; la bonne réponse n'est mise en évidence qu'après le choix de l'équipe interrogée (`readerPanel`).
- **Suggestion de lecture** (une ligne discrète, jamais une obligation) : 12 façons FR/EN dans `kReadingTips`, tirées avec la graine et l'id de la question (identique partout) ; « avec l'accent québécois (si tu oses) » pour toute question de titre québécois.
- **« Le saviez-vous ? »** : champ optionnel `anecdote` (et `anecdoteUs`) sur `ChoiceQuestion`. Rempli seulement avec les notes déjà écrites par Cowork (colonne « Preuve » de `cowork-soiree-contenu.md`) : M2-04, 07, 08, 10, 11, 12, 14, 15, 23, 24, 25, 26, 28, 29, 30 et N2-04, 05, 06, 07, 08, 10 (21 questions). Les autres, qui n'ont qu'une citation de source, n'ont pas de carte. Le texte des réponses n'a pas été touché : pour les remplacer, il suffit de changer `answers` (la bonne en premier) dans `lib/data/soiree_banks_data.dart`.
- **Sons** : bonne réponse = `correct.wav`, mauvaise = `wrong.wav` (déjà dans PT, aucun nouveau fichier). Ce ne sont pas des sons « comiques » : il n'y avait rien de plus adapté dans `assets/sounds` (clap, correct, tap, wrong).
- Refusés par Damien, non faits : le « vol » de point et le « quitte ou double ».

### Manche 3 : Ping-pong
- En connecté, chaque thème s'ouvre sur un écran d'annonce pour tous (thème, rappel court des règles, équipe qui commence). Rien ne démarre avant « Commencer » (MJ dédié, ou hôte sans MJ dédié) : l'action est `gmReady` (`PingPongRound.awaitingStart`). Un seul téléphone : inchangé.

### Finale aux dés (mécanique changée)
- **Un seul lancer** pour toute la table (MJ, ou hôte) : total de 2 à 12 pour toutes les équipes. L action `roll` garde son champ `team`, toujours à 0.
- **Ce qui se révèle, c'est le pitch**, caractère par caractère, jamais le titre. Avance de chaque équipe = score × total, plafonnée à 70 % du pitch (`PartyRules.dicePitchCapRatio`) ; 0 point = 0 caractère. Puis +1 caractère par seconde pour tous.
- **Dernier indice** : quand tout le pitch est affiché pour toutes les équipes, une lettre du titre toutes les 3 s (`diceTitleLetterEveryMs`), pour tous ; espaces et ponctuation montrés d office. Avant, le titre n'apparaît qu en « _ ».
- Saisie inchangée (accents, articles, blocage 3 s). **Pause de 10 s** inchangée, elle arrête aussi les lettres du titre ; les autres équipes voient le message drôle et ni le pitch ni le titre.
- Les pitchs sont les énigmes de la semaine de PT (`kEnigmes`), 160 à 200 caractères, une par public et par soirée, jamais deux fois la même (test). Déjà le cas : Jack Sparrow / Les Dents de la mer, Barbie / Apocalypse Now, Katniss Everdeen / Sueurs froides.
- **Noël** : NF-1 (148 caractères) et NF-2 (209) gardées. NF-1 est sous les 160 et NF-2 au-dessus de 200 : à signaler à Cowork pour des versions de 160 à 200.
- « Double twist » (un seul téléphone) : inchangé.
- Bug corrigé au passage : le découpage des mots de l'énigme de finale utilisait `s+` au lieu de `\s+` (il coupait aux lettres « s »).

### Règles Firestore
Aucun diff : `roll`, `gmReady`, `timeout` et leurs champs (`team`, `d1`, `d2`) sont déjà acceptés. Seules les décisions de l'hôte changent : `RollDiceAction` n'est plus accepté que du MJ dédié ; l'hôte envoie lui-même `timeout` (déjà interdit aux joueurs).

## Phase 5 : 2e test du 21/11

Deuxième test de Damien (« on s'emmerde un peu » entre les manches). But : plus grand, plus vivant, plus simple, avec plus de contrôle pour le maître du jeu (MJ). Branche `soiree`, sans build ni push.

### Règle de base : 3 joueurs minimum, MJ obligatoire
- Mode connecté : on ne lance pas avant 3 joueurs (`PartyConfig.minPlayers = 3`), dont un MJ, et au moins 2 équipes d'au moins 1 joueur. Le salon demande « Qui est le maître du jeu ? » : l'hôte par défaut, et il peut désigner un autre joueur en le touchant (`PartyRoomSession.makeGm`). Message d'attente explicite : « Encore 1 joueur », « Choisissez le maître du jeu », « L'équipe X n'a personne ».
- Le MJ tournant n'existe plus dans l'interface (ni configuration, ni salon). La config envoyée garde `gm: dedicated`. Le moteur garde `GmMode.rotating` en interne (anciens tests, anciennes parties) mais plus aucun écran ne le propose.
- Un seul téléphone : le MJ est celui qui tient le téléphone ; la règle des 3 joueurs minimum est affichée dans l'explication.
- Partout, le MJ a la barre de commandes ; seul lui valide, mène la partie, lance les dés et lit les questions.

### Lisibilité et animations
- Textes agrandis sur tous les écrans de partie : texte courant ×1,25, pitch 26 pt (au lieu de 18), boutons 24 pt, scores 16 pt, thème du ping-pong 40 pt, pavé A B C D 130 pt de haut. Les tests d'écran tournent à 360 × 640 avec le texte à ×1,3 : aucun débordement (`takeException` vérifié après chaque appui).
- Animations simples, sans paquet, toutes finies (`lib/widgets/soiree_anim.dart`) : entrée des cartes (`PartyEntry`), score qui pulse quand il change (`PartyPulse`, dans le bandeau des scores), confettis (`PartyConfetti`), récapitulatif animé (`PartyRecap` : compteurs qui montent, classement qui se réordonne, confettis pour la tête).

### Manche 1
- Plus de chrono de 10 s : c'est le MJ qui dit Juste ou Faux. `PartyRules.pitchAnswerMs` et le chrono côté écran sont supprimés ; l'action `timeout` ne sert plus qu'au ping-pong.
- Après un Faux, le pitch reste arrêté jusqu'à « Reprendre » du MJ (`PitchRound.awaitingResume`, action `gmReady`). Un seul téléphone : reprise automatique, inchangée.

### Transitions entre les manches (mode connecté)
- Dans l'ordre : « Fin de la manche N » (`outro` 1), récapitulatif des scores en grand, animé (`outro` 2), annonce de la manche suivante (nom en grand, règles en 3 ou 4 puces). Le MJ passe d'un écran à l'autre avec `next` (type existant). Un seul téléphone : pas de transition, inchangé.

### Manche 2
- L'équipe interrogée voit tout de suite le pavé A B C D en grand ; un appui demande « Valider B ? » (Oui / Changer) et seule la confirmation envoie `choose`. Le lecteur est toujours le MJ. L'étape « lecture » est supprimée côté écran (`gmReady` n'est plus utilisé ici).

### Manche 3
- Explication remplacée par 4 puces. Le thème s'affiche en grand (40 pt) pendant toute la manche. Le MJ voit la liste de référence pendant le jeu, avec « liste indicative ».

### Finale aux dés
- La réponse se donne à voix haute : saisie au clavier supprimée. « On a trouvé ! » (un buzz, par le buzzer commun) arrête la révélation pour tous ; le MJ dit Juste (l'équipe gagne) ou Faux (la révélation reprend). Chacun son tour : l'équipe qui vient de se tromper ne buzze plus tant qu'une autre n'a pas proposé (à 2 équipes : stricte alternance). Le MJ voit le titre pendant toute la finale.
- Pause de 10 s : l'équipe qui la met garde son écran FIGÉ tel quel (aucun changement d'affichage) ; les autres voient seulement la page drôle, en plein écran. Une pause par équipe, jamais deux à la fois, ni pendant un buzz ; pas de buzz pendant une pause.
- Inchangé : un seul lancer, avance score × dés plafonnée à 70 %, un caractère par seconde, lettres du titre toutes les 3 s une fois le pitch entier, Double twist à un seul téléphone.

### Panneau du MJ (barre fixe en bas de l'écran du MJ)
- Boutons : Pause / Reprendre (partout, y compris pendant le pitch et le chrono du ping-pong), Passer, Score ±, Fin de manche (avec confirmation), Règles (puces de la manche en cours, par-dessus le jeu, sans pause).
- Score ± : un panneau avec chaque équipe, son score en grand et − / + (plusieurs appuis sans refermer) ; le MJ peut aussi corriger depuis le récapitulatif. Chaque correction s'affiche chez tous : « Correction du MJ : Les Bleus +1 ».
- Tout passe par le journal. La pause générale fige l'heure de la partie (`PartyEngine.now`) ; à la reprise, les repères de temps des manches sont décalés (`PartyRound.shift`).

### Écran de fin
- Équipe gagnante : « Vous avez gagné ! » en grand, confettis, réplique animée. Équipe perdante : « Perdu… de peu ! » et une réplique de consolation. MJ : classement final. Tirage déterministe (graine + équipe).
- `lib/data/soiree_end_quotes.dart` : `kSoireeWinQuotes` et `kSoireeLoseQuotes`, VIDES pour l'instant (texte, film, année, source, langue, famille). Tant qu'elles sont vides, seul le titre est affiché. Un test exige film, année et source pour chaque entrée future. Cowork fournit les répliques sourcées.

### Règles Firestore : DIFF À PUBLIER avant le test
Nouveaux types d'action `hold` (pause générale, booléen dans `correct`), `adjust` (correction de score, nouveau champ `delta`) et `endRound` ; et l'hôte peut désigner le MJ (modifier le document d'un autre joueur). Les types existants sont réutilisés ailleurs (`next`, `skip`, `gmReady`, `roll`, `buzz`, `judge`, `pause`). Voir `git diff firestore.rules` :
- `validAction` : clés + `'delta'` ; types + `'hold', 'adjust', 'endRound'` ; `delta` entier de -1 à 1.
- `players/{uid}` : `allow update` si `request.auth.uid == uid || isHost()`.

### À savoir
- Les tests de la phase 4 sont mis à jour : retrait des tests du MJ tournant, du chrono de 10 s et de la saisie de la finale.
- Sons : `correct.wav` et `wrong.wav` (aucun nouveau fichier), comme en phase 4.

## Phase 6 : 3e test du 21/11

Troisième test de Damien (« là c'est pas mal »). Branche `soiree`, sans build ni push. Les `.arb` restent du JSON valide (`flutter gen-l10n` lancé à la fin, sans erreur ; les retours à la ligne des puces sont des `\n` échappés).

### 1. Manche 1 : bonus « acteur »
- Si le nom rouge est aussi un titre de film (le Joker, Beetlejuice, Sherlock Holmes, Deadpool…), le bonus devient « Quel acteur a joué ce rôle ? ». Détection : `namesOverlap` (titre normalisé de `decoyFilm` contient le nom rouge normalisé, ou l'inverse ; accents, articles et casse ignorés ; mots entiers). Champs : `PitchQuestion.redIsTitle`, `bonusIsActor`. Toujours +1 point.
- Le MJ voit la réponse attendue (« Bonus : « le Joker » est joué par Joaquin Phoenix »). L'acteur est le champ `actor` de la base de PT (le vrai acteur du pitch : le rôle rouge vient d'un autre film du même acteur). **Aucun cas manquant** : tous les pitchs des soirées qui passent en bonus « acteur » ont leur acteur (test sur toute la base des soirées).
- Test avec un exemple réel : Napoléon (nom rouge « le Joker », film « Joker », acteur Joaquin Phoenix) ; contre-exemple : Top Gun Maverick (Ethan Hunt, Mission : Impossible) garde le bonus « film ».

### 2. Manche 2 : 3 questions par équipe
- `PartyRules.choicesPerTeam = 3` (2 équipes = 6 questions, 4 équipes = 12), tirage sans répétition dans la soirée. En Amis : questions Amis d'abord, complétées par des questions Famille. En Famille : **jamais** de question Amis. Quand le stock manque, la manche est raccourcie à un nombre entier de questions par équipe.
- **Stock insuffisant (à signaler à Cowork)** : chaque soirée n'a que 10 questions (5 ou 6 « famille » et 4 ou 5 « amis ») :
  - soirées 1 et 2, Famille : 4/6 questions à 2 équipes, 3/9 à 3, 4/12 à 4 ;
  - soirée 3, Famille : 6/6 à 2 équipes, 6/9 à 3, 4/12 à 4 ;
  - soirées 1 à 3, Amis : complet à 2 et 3 équipes, 8/12 à 4 ;
  - Noël (10 questions, toutes famille) : complet à 2 et 3 équipes, 8/12 à 4.
  Pour 12 questions Famille à 4 équipes, il faudrait environ 12 questions « famille » par soirée.

### 3. Manche 3 : 3 thèmes par équipe
- `PartyRules.themesPerTeam = 3` (6, 9 ou 12 thèmes). L'équipe qui commence change à chaque thème (déjà le cas : équipe = numéro du thème modulo le nombre d'équipes). Aucun thème répété dans une soirée.
- Les thèmes propres à la soirée d'abord (5), complétés par le fonds commun `kThemeBank` (`SoireeContent.extraThemes`) : un thème peut donc revenir d'une soirée à l'autre. Test d'unicité assoupli pour les thèmes seulement (strict pour la manche 2, les pitchs et les énigmes de finale). Noël n'a pas de fonds commun : 5 thèmes seulement. Le MJ peut toujours couper la manche avec « Fin de manche ».

### 4. Finale : le MJ choisit le film
- Avant le lancer, le MJ voit 4 énigmes de la semaine (160 à 200 caractères, titre visible pour lui seul) et touche celle à faire deviner. Le choix passe par le journal (action `choose`, déjà acceptée, index 0 à 3 : d'où 4 propositions et non 5). Les autres écrans affichent « Le maître du jeu choisit le film… » avec une animation. Avec une seule énigme, elle est choisie d'office.
- Stock propre à chaque soirée et à chaque public (4 + 4 par soirée, 24 énigmes en tout, aucune répétition d'une soirée à l'autre, test). Noël : NF-1 et NF-2 seulement (en attendant Cowork).
- Famille : Jack Sparrow, Jennifer Lawrence, Morgan Freeman, Johnny Depp (soirée 1) ; Barbie, Natalie Portman, Chris Hemsworth, Leonardo DiCaprio (2) ; Katniss Everdeen, Thanos, Samuel L. Jackson, Nicole Kidman (3). Amis : Les Dents de la mer, Le Terminator, Rocky, Charlize Theron (1) ; Apocalypse Now, Le Parrain, Jason Voorhees, Ana de Armas (2) ; Sueurs froides, Le Protecteur, Christian Bale, Florence Pugh (3). (Étiquettes famille / amis : choix de PT, à relire par Damien.)

### 5. Pubs pendant la soirée (léger)
- Avant la manche 1 : message d'excuse chaleureux sous les règles, sur tous les écrans (FR et EN). Le MJ continue avec « C'est parti ». La phrase « Aucune pub pendant la partie » est retirée (configuration, accueil de jonction et salon).
- Manche 2 : à chaque question, les joueurs des équipes NON interrogées voient une interstitielle. Le MJ ne lit la question qu'une fois que tous l'ont fermée : « Pub en cours chez N joueurs… ». Chaque téléphone signale « pub terminée » par l'action `adDone` (nouveau type, voir règles ci-dessous), comptée par joueur (`by`) dans le journal, donc identique partout. Pub non chargée, refusée, sans consentement, sans pub (achat) ou en erreur : terminée tout de suite. Délai maximal 45 s (`PartyRules.partyAdTimeoutMs`), la pause du MJ ne le décompte pas. Plafond de 3 pubs par téléphone pendant la manche 2 (`PartyRules.partyAdsPerPhone`).
- `AdService.showPartyAd()` réutilise l'emplacement interstitiel existant (mêmes règles : consentement UMP, « sans pub »). Le futur plafond de 3 clics par jour de la 1.0.16 s'appliquera à la fusion.
- Sur le web : fausse pub de test en plein écran (« PUB (test) », bouton Fermer après 3 s).
- Mesure : `party_ad {round, result: shown|closed|failed|skipped|timeout}` ; la vraie impression est `ad_watched` avec `placement: party_r2`.
- Pas fait, noté pour plus tard : les pauses pub humoristiques entre les manches.

### Règles Firestore
`validAction` : ajouter le type `'adDone'` (champ `team` déjà accepté). Un seul changement : `'pause', 'hold', 'adjust', 'endRound', 'adDone'`.

### Durée estimée d'une soirée (à confirmer au test)
- 2 équipes : pitchs 6 (environ 8 min), manche 2 de 6 questions (environ 7 min pubs comprises), manche 3 de 6 thèmes (environ 9 min), finale (environ 4 min), transitions (environ 3 min) : **environ 30 minutes**.
- 4 équipes : pitchs 10 (environ 12 min), manche 2 de 8 à 12 questions (environ 10 min), manche 3 de 12 thèmes (environ 20 min), finale, transitions : **environ 50 minutes**. Le MJ peut raccourcir avec « Fin de manche ».


## Phase 7 : contenu Cowork du 21/11

Contenu de `notes/pt-banc-essai/cowork-soiree-contenu.md` (à partir de la ligne 224) et « vraies fausses pubs » entre les manches. Branche `soiree`, sans build ni push. Rien n'est inventé : tout vient du fichier de Cowork. `flutter gen-l10n` lancé, les `.arb` sont du JSON valide (les nouvelles chaînes n'ont aucun retour à la ligne).

### Contenu intégré
- **Manche 2 réécrite (lot 3 bis)** : M2-01 à M2-32 avec les fausses réponses « folles » et l'anecdote `anecdote` (« Le saviez-vous ? ») sur chaque question. M2-06 et M2-17 sont remplacées par M2-31 et M2-32 (les ids `m2-06` et `m2-17` n'existent plus). La bonne réponse reste en A (le mélange existait déjà). Les questions et sources des 28 questions gardées sont conservées ; la source de l'anecdote est ajoutée quand elle diffère.
- **Stock de manche 2** : M2-33 à M2-62. Total : **60 questions, 36 Famille et 24 Amis** (Cowork compte 62 en incluant les 2 remplacées).
- **Stock de ping-pong** : M3-16 à M3-37. Total : **37 thèmes, 20 Famille et 17 Amis** (il en manque 3, Amis). M3-37 (Jugnot) n'a que 7 films : marqué `aCompleter`, donc tiré en dernier.
- **Noël** (`lib/data/soiree_noel_data.dart`, généré) : 10 pitchs de manche 1 (5 Famille, 5 Amis avec nom rouge, film d'origine et acteur pour le bonus), 12 questions de manche 2 (N2-01 à N2-16, 12 retenues), 12 thèmes (N3-01 à N3-12), 5 finales NF-1 à NF-5 (193 à 200 caractères). Le MJ en voit 4 sur 5, tirées avec la graine.
- **Répliques de fin** : 11 de victoire (9 Famille) et 11 de défaite (10 Famille) dans `kSoireeWinQuotes` et `kSoireeLoseQuotes`, texte VF exact, film, année, source (première URL de Cowork ; D-05 et D-06 reprennent la page de D-04). « Je suis le maître du monde ! » reste pour Titanic. Seule la version française est utilisée (colonne EN de Cowork non reprise).
- **N3-05** : toujours `byActor`, test ajouté.

### Nouveautés de code
- `PitchRef.custom(CustomPitch)` : pitch écrit à part, hors base de PT. Le nom rouge est marqué `**Max**` dans le texte, avec `redFilm` et `redActor`. Un pitch Amis écrit à part n'est jamais proposé en Famille (il n'a pas de vrai nom). `SoireeContent.extraPitches` : complément de la manche 1 (Noël : les anciens pitchs de la base de PT, Famille seulement, après les 5 pitchs Famille de Noël).
- `ChoiceQuestion.film` : le film (ou la licence) dont parle la question, relevé depuis la source de Cowork. Le tirage de la manche 2 évite deux questions du même film dans une partie tant que le stock le permet.
- **Thèmes** : en Famille, plus jamais de thème Amis (avant : complétait en dernier recours) ; en Amis, les thèmes Amis (soirée puis fonds commun) passent avant les thèmes Famille. N3-10 (Cowork : Amis) est marqué `adultsOnly` pour que Noël Famille ne le propose pas.

### Répartition des 3 soirées
Chaque soirée a **20 questions : 12 Famille + 8 Amis**. Aucune question n'est dans deux soirées. **Un même film n'apparaît jamais deux fois dans une soirée** (test), ce qui couvre toutes les paires listées par Cowork (Piège de cristal 3 questions, Dents de la mer, Nemo, Là-haut, Monstres et Cie, E.T., Star Wars, SOS Fantômes, Retour vers le futur, Roi lion) et d'autres que Cowork n'avait pas relevées (Toy Story, Cars, Les Indestructibles, Moi moche et méchant, Jurassic Park, Titanic…). Famille : 12 questions Famille ; Amis : 8 Amis + 4 Famille. Les licences Seigneur des anneaux : « Les Deux Tours » (M2-15, 51, 58) est séparée par soirée ; « Le Retour du roi » (M2-29) est vue comme un autre film.
- Thèmes propres à chaque soirée (le reste vient du fonds commun `kThemeBank`) : soirée 1 : 13 thèmes (7 Famille, 6 Amis), soirée 2 : 13 (7, 6), soirée 3 : 11 (6, 5).

### État du stock (à 4 équipes = 12 questions et 12 thèmes)
| | Famille | Amis |
|---|---|---|
| Soirées 1, 2, 3, manche 1 | 10 pitchs (inchangé) | 10 pitchs (inchangé) |
| Soirées 1, 2, 3, manche 2 | 12 sur 12 | 12 sur 12 (8 Amis + 4 Famille) |
| Soirées 1, 2, 3, manche 3 | 12 sur 12 (stock Famille 20) | 12 sur 12 (stock 37) |
| Noël, manche 1 | 5 Noël + 5 de la base de PT | 10 (5 + 5) |
| Noël, manche 2 | 12 sur 12 | 12 sur 12 |
| Noël, manche 3 | **11 sur 12** (N3-10 est Amis) | 12 sur 12 |
| Noël, finale | 4 sur 5 énigmes au choix | 4 sur 5 |

Noël : 12 questions mais 7 films seulement (Elfe 3 fois, Grinch 2, Maman j'ai raté l'avion 2, La vie est belle 2). La règle « jamais deux questions du même film » ne peut donc tenir que jusqu'à 7 questions (à 2 équipes, 6 questions : tenue). À 3 et 4 équipes, des doublons de film sont inévitables avec ce stock. À signaler à Cowork : 2 à 5 questions Noël sur d'autres films.

### Fausses pubs (« PUB POUR RIRE »)
- `lib/data/soiree_fake_ads_data.dart` (généré) : 20 pubs (14 Famille, 6 Amis), produit, slogan et spot ; `FakeAd.lines` coupe le spot par phrases pour la lecture.
- `pickFakeAds(seed, family)` : 3 pubs par partie, déterministes (graine), sans répétition ; jamais une pub Amis en Famille ; en Amis, les pubs Amis d'abord. `PartyPlan.fakeAds`.
- Moteur : un nouvel écran de transition `outro` 3, après le récapitulatif (`outro` 2) et avant l'annonce de la manche suivante. Le MJ passe avec `next` (type d'action existant : **aucun changement des règles Firestore**). Une pub par transition (3 par soirée), pas après la finale. `PartyEngine.fakeAd` donne la pub de la transition en cours. Un seul téléphone : pas de transition, donc pas de pub (inchangé).
- Écran (`lib/widgets/party_joke_ad.dart`) : petit téléviseur doré sur fond sombre, bandeau cramoisi « PUB POUR RIRE », lignes de balayage, allumage en trait lumineux, balayage et scintillement, animation FINIE (1,3 s). Texte : « Page de pub (pour rire) », consigne au MJ (« À lire à voix haute… »), « Pas une vraie pub : une blague du jeu. », bouton « FIN DE LA PAGE DE PUB » pour le MJ (ou l'hôte). Aucun lien, aucun bouton qui imite la fermeture d'une vraie pub (test), aucune croix.
- Mesure `party_fake_ad {id}`, envoyée une fois par page de pub, par le téléphone du pilote seulement (pas un par joueur). Ce n'est pas une pub AdMob : aucun appel à `AdService`, rien dans le plafond des vraies pubs.
- Pubs écrites en français : **pas de page de pub en anglais** (`PartyPlan.fakeAds` vide, la transition garde ses 2 écrans), comme les pitchs de Noël qui restent en français.
- Textes de l'écran dans les `.arb` : `partyJokeAdTitle`, `partyJokeAdBanner`, `partyJokeAdHint`, `partyJokeAdListen`, `partyJokeAdNote`, `partyJokeAdEnd` (FR et EN).

### Tests
Nouveau `test/soiree_phase7_test.dart` (stocks, répartition 12 + 8, 3 par équipe, paires de films, Noël complet, répliques, fausses pubs : une par transition, sans répétition, Famille respectée, écran sans bouton). Tests existants mis à jour (compteurs, Noël à 5 finales, nouvelle étape de transition) ; connexion à 3 téléphones inchangée et verte. Total : 487 tests verts, `flutter analyze` sans erreur.

### Ce qui manque (à demander à Cowork)
- ~~30 finales des soirées 1 à 3~~ : **fournies** par Cowork (F-01 à F-15, A-01 à A-15) et intégrées (`lib/data/soiree_finales_data.dart`) : 5 par soirée et par public, le MJ en voit 4 tirées par la graine ; « Accepté aussi : … » (Sonic, Ocean's 11) montré au MJ ; note sur la VF de Jamel Debbouze gardée dans `note`. Les 7 films qui étaient aussi des pitchs de manche 1 ont été remplacés par d'autres pitchs de la base de PT : soirée 1 Toy Story, Le Roi lion, Jumanji, La Nuit au musée → Pirates des Caraïbes, The Truman Show, Uncharted, Miss Détective (Famille) et Forrest Gump → Le Parrain (Amis) ; soirée 2 Madame Doubtfire → Big Fish ; soirée 3 Le Cinquième Élément → Barbie (Amis, nom rouge avec film d'origine). Test strict : aucun film n'est à la fois pitch (manche 1 ou twist) et finale, toutes soirées confondues, Noël compris.
- **3 thèmes Amis** (ping-pong : 37 sur 40) ; Noël Famille n'a que 11 thèmes (N3-10 est Amis).
- **1 réplique de victoire et 1 de défaite** (11 sur 12).
- Noël : des questions sur d'autres films (7 films seulement pour 12 questions) ; les pubs et les répliques n'ont pas de version anglaise.
- M3-37 (Jugnot) : 7 films, à compléter ; M3-21, M3-35 : listes tronquées selon Cowork (le MJ accepte les autres films justes).

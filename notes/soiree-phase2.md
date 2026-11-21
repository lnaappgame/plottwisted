# Mode Soirée : compte rendu de la phase 2, le jeu connecté (21/11/2026)

Branche `soiree` (worktree `agent-a650cf163b3a2a1ee`), à la suite de la phase 1 (`58868f0`). Rien n'a été poussé. `main`, `noel-avent` et la version de `pubspec.yaml` (1.0.15+21) n'ont pas bougé. Aucun build Android ni iOS, aucun Gradle.
Spec : `notes/pt-mode-soiree-2026-11-21.md`, plus les décisions de Damien relayées pendant la phase (validation par le MJ, QR code, PAUSE 10 s et ses messages).

Commits :
- `42e97f2` transport Firestore, salon, horloge commune, règles ;
- `a72b573` écrans connectés, validation par le MJ, textes FR/EN ;
- `05bd262` PAUSE 10 s dans la finale aux dés ;
- `2171e25` QR code du salon (qr_flutter, mobile_scanner) ;
- le commit de ce compte rendu.

## Ce qui est fait

### Transport (le moteur de la phase 1 n'a pas changé, sauf la règle de la pause demandée par Damien)
- `ConnectedPartyTransport` (`lib/soiree/party_connected_transport.dart`) implémente `PartyTransport`. L'ordre commun est un **journal tenu par l'hôte** :
  - l'hôte ajoute ses actions au journal et les applique aussitôt ;
  - un joueur écrit ses actions dans `intents` ; l'hôte vérifie l'auteur, le rôle (`PartyReferee`) et que la question est toujours la même (clé de contexte). Exemple : deux ✓ envoyés en même temps ne comptent qu'une fois ; un « Suivant » en retard ne saute pas la question d'après ;
  - **le buzz passe par une transaction** sur `buzzer/state` : l'hôte ouvre le buzzer pour chaque occasion (question, équipes déjà bloquées) ; le premier téléphone qui le prend gagne, et l'hôte le reporte au journal ;
  - chaque téléphone rejoue le journal dans l'ordre.
- `PartyRoomSession` (`party_room_session.dart`) :
  - création du salon avec un code libre de 4 lettres, sans I, L, O, Q ni chiffres ;
  - « Rejoindre » ;
  - arrivée dans l'équipe la moins remplie, puis choix libre ;
  - MJ dédié proposé quand le nombre de joueurs est impair, sinon le rôle tourne ;
  - lancement et revanche par l'hôte ;
  - battement de cœur de l'hôte toutes les 20 s.
- Stockage : interface `PartyRoomBackend` (`party_room.dart`), et `FirestorePartyBackend` (`party_room_firestore.dart`, avec `cloud_firestore` et `firebase_auth`, uid anonyme). Chaque document porte `expireAt` (création + 25 h).
- **Horloge commune** : 3 sondes (`players/{uid}.probe` = heure du serveur, écrite puis relue) ; on garde celle à l'aller-retour le plus court ; erreur au plus égale à la moitié de cet aller-retour. Toutes les actions sont horodatées sur cette horloge : le pitch mot à mot, les 10 s du ping-pong, le compte à rebours, la lettre par seconde de la finale et la pause partent de l'heure inscrite au journal.

### Robustesse
- Un joueur qui perd le réseau revient avec le même code : même uid, donc même équipe ; il rejoue tout le journal et retrouve le même état. Le dernier code tapé est prérempli.
- L'hôte qui quitte (bouton, retour, fermeture de l'écran) termine la soirée pour tous. Les autres voient « L'hôte a quitté la soirée. ».
- Hôte silencieux : au bout de 45 s, le message « L'hôte ne répond plus… On l'attend. » ; au bout de 3 min (constaté deux fois de suite), la soirée se termine.
- L'hôte ne peut pas reprendre un salon : s'il retape son propre code, le salon se ferme pour tous.
- Un salon créé il y a plus de 24 h est ignoré à l'entrée ; les règles refusent aussi l'arrivée d'un joueur.
- Aucune pub : les écrans du mode n'appellent jamais `AdService`.

### Écrans (`soiree_setup_screen`, `soiree_join_screen`, `soiree_room_screen`, `soiree_scan_screen`)
- Configuration :
  - « 📱 Chacun son téléphone » (par défaut) ou « 🎲 Un seul téléphone » (le mode de la phase 1, intact) ;
  - prénom de l'hôte ;
  - « 📲 Rejoindre une soirée ».
- Rejoindre : code (majuscules, lettres du code seulement) et prénom, ou « Scanner le QR code ».
- Salon : code en grand, QR code, équipes (on touche une équipe pour la rejoindre), carte « Maître du jeu » si le nombre est impair, nombre de joueurs, « LANCER LA SOIRÉE » pour l'hôte (avec la raison s'il manque quelqu'un), « En attente de … » pour les autres.
- Partie, selon le rôle :
  - manche 1 : le gros buzzer de son équipe, qui part dès que le doigt touche l'écran ; « À vous ! Répondez à voix haute. » pour l'équipe qui a buzzé ; réponse (appui long), bonus et ✓ ✗ pour le MJ, ou pour l'équipe adverse quand le rôle tourne ;
  - manche 2 : le lecteur voit la question, les 4 réponses et la bonne cochée ✓ ; l'équipe interrogée voit « écoutez la question », puis seulement A, B, C et D ; les autres voient qui lit et qui répond ;
  - manche 3 : chrono de 10 s commun, « À vous ! Citez un film ! », ✓ ✗ pour les validateurs. La fin des 10 s est envoyée par l'hôte seul ;
  - **finale aux dés** :
    - chaque équipe lance ses 2 dés sur un de ses téléphones ; tout le monde voit les dés et les lettres d'avance ;
    - compte à rebours de 3 s, puis le titre masqué propre à l'équipe, une lettre de plus par seconde ;
    - saisie au clavier ; une erreur bloque 3 s ; la première bonne proposition gagne ;
    - le MJ dédié voit la réponse et les lettres de chaque équipe.
- Le meneur (« C'est parti », « Suivant », « Personne ne trouve ») est l'hôte, et aussi le MJ dédié s'il y en a un.
- Fin : podium, « REVANCHE ? » (l'hôte), partage, accueil.

### Demandes de Damien pendant la phase
- **Validation par le MJ**, en FR et en EN :
  - « En cas de doute, le maître du jeu (ou l'équipe adverse) tranche. » sous les ✓ ✗ des manches 1 et 3 et du Double twist, sur un seul téléphone comme en connecté ;
  - « Liste indicative : c'est le maître du jeu (ou l'équipe adverse) qui tranche. » en tête de la liste de référence ;
  - « Les réponses sont validées par le maître du jeu (ou l'équipe adverse) : en cas de doute, sa décision l'emporte. » à la configuration et dans le salon.
- **QR code** :
  - `qr_flutter` 4.1.0 et `mobile_scanner` 7.5.0 (`flutter pub add`) ;
  - le QR porte `https://lnaappgame.github.io/plottwisted/go/?s=p-soiree&salon=CODE` : le jeu en lit le code, et l'appareil photo de quelqu'un qui n'a pas le jeu le mène au store (la page /go/ ignore le paramètre en plus) ;
  - la caméra n'est demandée qu'au toucher de « Scanner le QR code », et la saisie reste possible ;
  - iOS : `NSCameraUsageDescription` (Info.plist et InfoPlist.strings FR/EN) ;
  - Android : caméra facultative pour le Play Store (`required="false"`) ; ML Kit fourni par les services Google Play (voir les points à valider).
- **PAUSE 10 s** :
  - moteur : `PauseAction`, une pause par équipe et par finale, jamais deux en même temps (même horodatées à quelques ms près), seulement après le compte à rebours ;
  - pendant 10 s, plus aucune lettre ne s'ajoute pour personne ; l'équipe qui a mis pause garde ses lettres, les autres voient des « ? » ; tout le monde peut proposer ;
  - écran : bouton grisé pendant la pause d'une autre équipe, puis « Pause utilisée » ; bandeau aux couleurs de l'équipe, avec un grand compte à rebours et un message pour rire.
- **Messages de la pause** : `lib/data/soiree_pause_messages.dart`, une liste de données facile à compléter.
  - Champs : texte FR, texte EN, type (`humour` ou `replique`), destinataire (`others` ou `mine`), étiquette famille ou amis ; pour une réplique, film FR et US, année (affichés en petit sous la citation) et source.
  - Contenu : 12 messages pour les équipes dans le noir, 7 pour l'équipe qui a mis pause, dont « Ils trouveront jamais… », « Tranquilles. » et « Ils ne trouveront jamais… hein ? ».
  - **Aucune réplique de film** : elles viendront de Cowork, sourcées. Un test exige film, année et source pour toute réplique.
  - Tirage stable pendant la pause, filtré en mode Famille.
- Textes : les phrases accordaient le verbe avec le nom d'équipe (« Les Rouges choisit ») ou donnaient « de Les Rouges ». Elles sont reformulées : « Les Rouges : réponse en cours… », « ⏸ Les Rouges : pause ! Lettres cachées 10 s », « « Titre » ! Victoire : Les Bleus ! ».

### Mesure
- `party_start` {mode: `connected`, teams, players, family} : une fois par partie (et par revanche), par l'hôte seul, pour compter les soirées et non les téléphones. `party_round` et `party_end` : par l'hôte aussi.
- `party_join` {via: `code` | `qr`} : un joueur qui entre pour la première fois dans le salon. Un retour après coupure ne compte pas.
- `share` {content: `party_score`} : inchangé.

### Contrôles
- `flutter test` : **395 tests, tous verts** (361 avant la phase), dont 34 nouveaux :
  - `test/soiree_connected_test.dart` (20) : salon en mémoire (`test/support/memory_room_backend.dart`, transactions optimistes comme Firestore), **3 téléphones** avec chacun son avance d'horloge et sa latence. Cas couverts :
    - buzz simultané : un seul gagnant, partout le même ;
    - horloge commune : pitch, 10 s et lettres identiques partout ;
    - reconnexion avec le même code ;
    - départ de l'hôte, hôte silencieux, salon de plus de 24 h ;
    - doubles ✓ ;
    - actions refusées ;
    - finale aux dés et pause en connecté ;
    - revanche ;
    - lecture du QR ;
    - règles Firestore cohérentes avec l'alphabet des codes ;
  - `test/soiree_engine_test.dart` (+6) : la pause (pas pendant le compte à rebours, arrêt puis reprise de la révélation, lettres masquées pour les autres, une par équipe, jamais deux à la fois, propositions pendant la pause, JSON) ;
  - `test/soiree_pause_messages_test.dart` (2) ;
  - `test/soiree_room_screen_test.dart` (6) : créer (code, QR, joueurs, `party_start` connected), rejoindre par code et par QR (`party_join`), manche 2 vue du lecteur puis de l'équipe interrogée, finale aux dés avec pause, départ de l'hôte. Tout à 360 × 640 avec le texte agrandi.
- `flutter analyze` : 2 201 alertes au total, comme au départ. Aucune dans les fichiers créés ou modifiés.
- `flutter build web` fait dans `build/web`. Avant : `pwd` = le worktree, `name: cine_devinette`, branche `soiree`. Essai dans le navigateur :
  - accueil puis Mode Soirée : la configuration s'affiche ;
  - « Créer la soirée » sur le web répond proprement « Le mode connecté n'est pas disponible sur cet appareil » (pas de configuration Firebase web) ;
  - « Un seul téléphone » puis « Lancer » : la manche 1 se joue, avec les buzzers et le pitch mot à mot.
- Firestore n'a pas été touché : rien n'a été écrit ni publié.

## Les règles Firestore à publier (texte complet de `firestore.rules`)

Damien est d'accord. Publier remplace **toutes** les règles : coller le fichier entier ci-dessous dans Firestore Database → Règles. Les 4 collections existantes n'ont pas changé ; `soiree_rooms` est en bas.

```
rules_version = '2';

// Règles de sécurité Firestore — À coller dans la console Firebase :
// Firestore Database → Règles. Couvre les 4 collections réellement utilisées
// par l'app (toute collection non listée ici est implicitement refusée dès
// que ce fichier custom remplace les règles "mode test" par défaut — vérifié
// contre lib/services/{leaderboard_service,cloud_sync_service,
// multiplayer_matchmaking_service}.dart le 2026-09-06). Le 21/11/2026
// (branche soiree) : ajout de soiree_rooms et de ses sous-collections, pour
// le mode Soirée connecté (en bas du fichier).
service cloud.firestore {
  match /databases/{database}/documents {

    // Classement de "L'énigme de la semaine" — lecture publique nécessaire
    // pour calculer le rang et le nombre total de joueurs, y compris pour un
    // joueur qui n'a pas encore lui-même soumis de score cette semaine.
    // Écriture limitée à SON PROPRE document (l'UID anonyme du joueur doit
    // correspondre à l'ID du document), uniquement pour créer un score
    // valide — pas de suppression, pas de modification a posteriori.
    match /enigme_leaderboard/{weekId}/scores/{uid} {
      allow read: if true;
      allow create: if request.auth != null
                    && request.auth.uid == uid
                    && request.resource.data.solveSeconds is int
                    && request.resource.data.solveSeconds > 0
                    && request.resource.data.solvedDay is int
                    && request.resource.data.solvedDay >= 1
                    && request.resource.data.solvedDay <= 7;
      allow update, delete: if false;
    }

    // Manches Multijoueur enregistrées — lecture publique nécessaire pour le
    // matching fantôme (un joueur doit pouvoir lire les manches déjà jouées
    // par d'autres pour leur être opposé). L'écriture se fait par `.add()`
    // avec un ID auto-généré (jamais lié à l'UID de l'auteur, voir
    // MultiplayerMatchmakingService.recordRun) : n'importe quel utilisateur
    // authentifié (même anonymement) peut donc créer une manche, à condition
    // que les champs attendus soient du bon type — pas de notion de
    // "propriétaire" possible sur ce document par design. Pas de
    // modification ni de suppression a posteriori.
    match /multiplayer_runs/{enigmeId}/runs/{runId} {
      allow read: if true;
      allow create: if request.auth != null
                    && request.resource.data.eloAtTimeOfPlay is int
                    && request.resource.data.nomJoueur is string;
      allow update, delete: if false;
    }

    // Elo courant par joueur — un document par joueur (contrairement à
    // multiplayer_runs), utilisé uniquement pour le calcul du pourcentage
    // mondial (lecture agrégée sur toute la collection, donc publique).
    // Écriture limitée à SON PROPRE document.
    match /multiplayer_players/{uid} {
      allow read: if true;
      allow write: if request.auth != null
                   && request.auth.uid == uid
                   && request.resource.data.elo is int;
    }

    // Sauvegarde cloud liée à un compte Google (CloudSyncService.backup/
    // restore) — contient l'intégralité des données de jeu locales de
    // l'utilisateur : contrairement aux classements, PAS de lecture
    // publique. Seul le propriétaire du document (son propre UID Firebase,
    // anonyme ou lié à Google) peut le lire ou l'écraser.
    match /backups/{uid} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }

    // ─── Mode Soirée connecté (lib/soiree/party_room*.dart) ───────────────
    // Un salon par soirée : soiree_rooms/{code}, code de 4 lettres sans
    // caractères ambigus (ni I, L, O, Q, ni chiffres), créé par l'hôte.
    // - Lecture et écriture réservées aux utilisateurs authentifiés
    //   (identifiant anonyme Firebase, celui que le jeu utilise déjà).
    // - Pas de liste des salons : on n'entre dans un salon qu'avec son code.
    // - Le document du salon (statut, partie, configuration, battement de
    //   cœur) n'est écrit que par l'hôte (hostUid).
    // - Un joueur n'écrit que son propre document joueur (players/{uid}) et
    //   ses propres actions (intents, avec by == son uid).
    // - Le journal de la partie (log) n'est écrit que par l'hôte : c'est
    //   l'état de la partie, rejoué par chaque téléphone.
    // - Le buzzer (buzzer/state) : l'hôte l'ouvre ; un joueur ne le prend
    //   que s'il est libre (open == true), pour sa propre équipe, sans rien
    //   changer d'autre. Le client le prend par transaction : le premier
    //   gagne.
    // - Champs typés et bornés partout. Un salon de plus de 24 h n'accepte
    //   plus de nouveau joueur.
    // - Chaque document porte expireAt (création + 25 h) : créer dans la
    //   console une règle TTL sur ce champ pour les groupes de collections
    //   soiree_rooms, players, intents, log et buzzer.
    match /soiree_rooms/{code} {
      function signedIn() {
        return request.auth != null;
      }
      function roomData() {
        return get(/databases/$(database)/documents/soiree_rooms/$(code)).data;
      }
      function isHost() {
        return signedIn() && roomData().hostUid == request.auth.uid;
      }
      function playerPath(uid) {
        return /databases/$(database)/documents/soiree_rooms/$(code)/players/$(uid);
      }
      function isMember() {
        return signedIn() && exists(playerPath(request.auth.uid));
      }
      function fresh() {
        return roomData().createdAt > request.time - duration.value(24, 'h');
      }
      function shortString(v, max) {
        return v is string && v.size() <= max;
      }
      function validTeam(t) {
        return t is map && t.keys().hasOnly(['name', 'color'])
          && shortString(t.name, 18) && t.color is int && t.color >= 0 && t.color <= 3;
      }
      function validConfig(c) {
        return c is map
          && c.keys().hasOnly(['mode', 'link', 'players', 'teams', 'gm', 'seed', 'locale'])
          && c.mode in ['family', 'friends']
          && c.link == 'connected'
          && c.players is int && c.players >= 0 && c.players <= 30
          && c.teams is list && c.teams.size() >= 2 && c.teams.size() <= 4
          && validTeam(c.teams[0]) && validTeam(c.teams[1])
          && (c.teams.size() < 3 || validTeam(c.teams[2]))
          && (c.teams.size() < 4 || validTeam(c.teams[3]))
          && c.gm in ['dedicated', 'rotating']
          && c.seed is int
          && c.locale in ['fr', 'en'];
      }
      function validRoom(d) {
        return d.keys().hasOnly(['hostUid', 'hostName', 'status', 'game', 'config', 'content',
                                 'endReason', 'createdAt', 'hostSeenAt', 'expireAt'])
          && d.hostUid == request.auth.uid
          && shortString(d.hostName, 20)
          && d.status in ['lobby', 'playing', 'ended']
          && d.game is int && d.game >= 0 && d.game <= 500
          && validConfig(d.config)
          && shortString(d.content, 40)
          && (!('endReason' in d) || shortString(d.endReason, 20))
          && d.createdAt is timestamp
          && d.hostSeenAt == request.time
          && d.expireAt is timestamp;
      }
      // Une action de la partie (voir lib/soiree/party_actions.dart).
      function validAction(a) {
        return a is map
          && a.keys().hasOnly(['type', 'at', 'by', 'team', 'correct', 'bonus', 'choice', 'd1', 'd2', 'text'])
          && a.type in ['startParty', 'startRound', 'next', 'buzz', 'judge', 'skip', 'gmReady',
                        'choose', 'timeout', 'roll', 'propose', 'pause']
          && a.at is int
          && shortString(a.by, 128)
          && (!('team' in a) || (a.team is int && a.team >= 0 && a.team <= 3))
          && (!('choice' in a) || (a.choice is int && a.choice >= 0 && a.choice <= 3))
          && (!('d1' in a) || (a.d1 is int && a.d1 >= 1 && a.d1 <= 6))
          && (!('d2' in a) || (a.d2 is int && a.d2 >= 1 && a.d2 <= 6))
          && (!('correct' in a) || a.correct is bool)
          && (!('bonus' in a) || a.bonus is bool)
          && (!('text' in a) || shortString(a.text, 60));
      }

      allow get: if signedIn();
      allow list: if false;
      allow create: if signedIn()
        && code.matches('^[ABCDEFGHJKMNPRSTUVWXYZ]{4}$')
        && validRoom(request.resource.data)
        && request.resource.data.status == 'lobby'
        && request.resource.data.createdAt == request.time;
      allow update: if signedIn()
        && resource.data.hostUid == request.auth.uid
        && validRoom(request.resource.data)
        && request.resource.data.createdAt == resource.data.createdAt;
      allow delete: if false;

      // Joueurs : prénom, équipe (-1 = aucune), rôle (joueur ou MJ dédié),
      // et la sonde de l'horloge commune (heure du serveur).
      match /players/{uid} {
        function validPlayer(d) {
          return d.keys().hasOnly(['name', 'team', 'role', 'joinedAt', 'expireAt', 'probe'])
            && d.name is string && d.name.size() >= 1 && d.name.size() <= 20
            && d.team is int && d.team >= -1 && d.team <= 3
            && d.role in ['player', 'gm']
            && d.joinedAt is timestamp
            && d.expireAt is timestamp
            && (!('probe' in d) || d.probe is timestamp);
        }
        allow read: if signedIn();
        allow create: if signedIn() && request.auth.uid == uid
          && validPlayer(request.resource.data)
          && request.resource.data.joinedAt == request.time
          && roomData().status != 'ended'
          && fresh();
        allow update: if signedIn() && request.auth.uid == uid
          && validPlayer(request.resource.data)
          && request.resource.data.joinedAt == resource.data.joinedAt
          && (!('probe' in request.resource.data)
              || request.resource.data.probe == request.time
              || request.resource.data.probe == resource.data.get('probe', null));
        allow delete: if signedIn() && (request.auth.uid == uid || isHost());
      }

      // Journal ordonné de la partie : l'hôte seul l'écrit, en ajout seul.
      match /log/{entry} {
        allow read: if signedIn();
        allow create: if isHost()
          && request.resource.data.keys().hasOnly(['game', 'seq', 'action', 'expireAt'])
          && request.resource.data.game is int
          && request.resource.data.seq is int
          && request.resource.data.seq >= 1 && request.resource.data.seq <= 100000
          && validAction(request.resource.data.action)
          && request.resource.data.expireAt is timestamp;
        allow update, delete: if false;
      }

      // Actions des joueurs (✓ ✗, A B C D, dés, propositions de titre…),
      // en ajout seul, au nom de leur auteur. L'hôte les vérifie avant de
      // les reporter dans le journal.
      match /intents/{intent} {
        allow read: if signedIn();
        allow create: if isMember()
          && request.resource.data.keys().hasOnly(['game', 'by', 'action', 'ctx', 'expireAt'])
          && request.resource.data.by == request.auth.uid
          && request.resource.data.game is int
          && validAction(request.resource.data.action)
          && request.resource.data.action.by == request.auth.uid
          && !(request.resource.data.action.type in ['startParty', 'buzz', 'timeout'])
          && shortString(request.resource.data.ctx, 200)
          && request.resource.data.expireAt is timestamp
          && roomData().status == 'playing';
        allow update, delete: if false;
      }

      // Buzzer commun.
      match /buzzer/{doc} {
        function validBuzzer(d) {
          return d.keys().hasOnly(['game', 'slot', 'key', 'open', 'team', 'by', 'at', 'expireAt'])
            && d.game is int && d.slot is int
            && shortString(d.key, 100)
            && d.open is bool
            && (d.team == null || (d.team is int && d.team >= 0 && d.team <= 3))
            && (d.by == null || shortString(d.by, 128))
            && (d.at == null || d.at is int)
            && d.expireAt is timestamp;
        }
        allow read: if signedIn();
        // L'hôte ouvre le buzzer pour chaque occasion de buzzer.
        allow create, update: if doc == 'state' && isHost() && validBuzzer(request.resource.data);
        // Un joueur le prend seulement s'il est libre, pour sa propre équipe.
        allow update: if doc == 'state' && isMember()
          && resource.data.open == true
          && request.resource.data.open == false
          && request.resource.data.by == request.auth.uid
          && request.resource.data.team == get(playerPath(request.auth.uid)).data.team
          && request.resource.data.at is int
          && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['open', 'team', 'by', 'at']);
        allow delete: if false;
      }
    }
  }
}
```

À faire aussi dans la console, après les règles :
- **TTL** (Firestore → TTL) : une règle sur le champ `expireAt` pour chacun des groupes de collections `soiree_rooms`, `players`, `intents`, `log` et `buzzer`. Les documents expirent 25 h après leur écriture ; Firestore les supprime ensuite, en général dans les 24 h.
- Aucun index composite n'est nécessaire : les requêtes ne filtrent que par égalité sur `game`.
- Coût estimé d'une soirée de 25 min à 6 téléphones : environ 600 écritures et 3 000 lectures, soit moins d'un cinquième de centime.

## Test réel, après la publication des règles

### Avec 2 téléphones (ou plus)
1. Construire un APK ou un AAB de la branche `soiree` (PT prime : verrous, `pwd` et `name:` avant, `aapt` après). `kSoireeModeEnabled` vaut `true` sur la branche.
2. L'installer sur 2 téléphones. Pas d'accès Firestore sans connexion internet.
3. Téléphone A : Mode Soirée → « Chacun son téléphone » → prénom → « Créer la soirée ». Le code et le QR s'affichent.
4. Téléphone B : Mode Soirée → « Rejoindre une soirée » → taper le code, ou « Scanner le QR code » (la demande d'accès à la caméra doit arriver seulement là) → prénom → « Rejoindre ».
5. Vérifier sur A que B arrive, chacun dans son équipe ; changer d'équipe en touchant une carte. Avec 3 joueurs, la carte MJ apparaît.
6. Sur A : « Lancer la soirée ». À vérifier :
   - buzz presque simultané : un seul gagnant ;
   - le pitch avance pareil sur les deux écrans ;
   - manche 2 : le lecteur voit la question, l'équipe interrogée seulement A B C D ;
   - finale : dés, lettres, PAUSE 10 s, proposition.
7. Robustesse :
   - couper le Wi-Fi de B une minute, rouvrir « Rejoindre » avec le même code : l'état doit être le même ;
   - quitter sur A : B doit afficher « L'hôte a quitté la soirée. ».
8. Si « Connexion impossible » s'affiche à la création, ce sont les règles qui ne sont pas (encore) publiées.

### Avec 2 navigateurs
Le jeu n'a pas encore de configuration Firebase pour le web. Il faut :
1. déclarer une application web dans la console Firebase (Paramètres du projet → Ajouter une application → Web) et relever `apiKey` et `appId` ;
2. construire avec `flutter build web --dart-define=PT_FIREBASE_WEB_API_KEY=… --dart-define=PT_FIREBASE_WEB_APP_ID=…` (`projectId` et `messagingSenderId` ont des valeurs par défaut, celles de `plot-twisted-dd42d`) ;
3. servir `build/web` en local (par exemple `range_server.dart … 8947`) et ouvrir deux fenêtres, dont une en navigation privée pour avoir deux identifiants anonymes. `localhost` est autorisé par défaut pour la connexion anonyme. Si App Check est imposé sur Firestore, les appels du web seront refusés : il doit rester en mode surveillance ;
4. le scan du QR fonctionne aussi dans le navigateur, avec la webcam (bibliothèque chargée depuis un CDN au premier scan).

## Ce qui reste
- **Contenu (phase 3)** :
  - les répliques de nanars sourcées par Cowork, à ajouter dans `lib/data/soiree_pause_messages.dart` ;
  - la vraie manche 2 (toutes les questions sont encore `aRemplacer`) ;
  - les listes des thèmes de Damien ;
  - les 3 soirées et le pack de Noël ;
  - un choix de la soirée (pour l'instant `kSoireeEssai`, avec le champ `content` du salon prêt) ;
  - l'énigme de la finale aux dés : c'est encore le premier pitch piégé de la finale, à remplacer par un texte de type « énigme de la semaine ».
- **QR et liens** : un lien profond qui ouvrirait directement « Rejoindre » avec le code (App Links et Universal Links à configurer) ; pour l'instant le lien du QR mène au store.
- **Pas encore fait** :
  - le lancer de dés animé (les valeurs s'affichent directement) ;
  - l'image de score à partager (texte seulement, comme en phase 1) ;
  - la reprise par l'hôte après un plantage.
- `kSoireeModeEnabled` à vérifier avant toute fusion dans une version des stores (sortie prévue en 1.0.17).

## Points à valider par Damien
1. **ML Kit Android « non embarqué »** (`dev.steenbakker.mobile_scanner.useUnbundled=true`, et le modèle demandé dès l'installation dans le manifeste) : l'APK pèse 3 à 10 Mo de moins, mais le scan dépend des services Google Play. Pour embarquer le modèle, mettre la ligne à `false`.
2. **Contenu du QR** : le lien de la page /go/ avec le code. Le jeu le lit ; un appareil photo sans le jeu mène au store, ce qui sert de levier de diffusion.
3. **Confidentialité** :
   - prénoms et équipes gardés au plus environ 25 h (TTL), puis supprimés ;
   - la caméra ne sert qu'à lire le QR, et aucune image n'est gardée ;
   - à mentionner dans la politique de confidentialité, les CGU et les étiquettes de confidentialité des stores (caméra : non collectée).
4. **Qui mène la partie** : l'hôte, et le MJ dédié s'il y en a un. Les autres attendent « C'est parti » et « Suivant ».
5. **Le lecteur de la manche 2** voit la bonne réponse directement sur son téléphone (en phase 1, il fallait un appui long sur l'écran partagé).
6. **L'hôte qui part termine la soirée** ; il ne peut pas la reprendre.
7. **Langue du contenu** : celle de l'hôte, pour tout le salon.
8. **Messages de la pause** : la liste d'humour actuelle (FR et EN) est à relire ; les répliques viendront ensuite.

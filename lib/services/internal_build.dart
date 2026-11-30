/// Version web de test du Continent (Projet 1B, demande de Damien du 30/11) :
/// `flutter build web --dart-define=WEB_TEST=true`. Une page jouable dans le
/// navigateur du téléphone, sans installation, pour quelques testeurs.
///
/// Elle reprend tout le mode interne ci-dessous (aucun service en ligne), avec :
/// - des pubs SIMULÉES (fenêtre « Publicité (simulée) », voir
///   SimulatedAdService) pour que le rythme du jeu reste réaliste ;
/// - sans la vidéo d'intro (chargement plus léger en 4G) ;
/// - un encart « Version de test · donne ton avis » à la place des outils de
///   test, et un essai de la carte d'un ancien joueur (fausse sauvegarde v1).
/// La sauvegarde va dans le stockage local du navigateur.
const bool kWebTest = bool.fromEnvironment('WEB_TEST');

/// Version interne (APK de test, jamais publiée) :
/// `flutter build apk --dart-define=INTERNAL_BUILD=true`, ou la version web de
/// test ci-dessus.
///
/// Dans cette version :
/// - aucun service en ligne n'est lancé (ni Firebase, ni consentement RGPD,
///   ni pubs AdMob, ni notifications) — voir main.dart ;
/// - les pubs sont remplacées par [NoAdService] (pub récompensée accordée
///   tout de suite, pub forcée sans effet), ou simulées sur le web de test ;
/// - le classement, le multijoueur et la sauvegarde Google sont coupés : le
///   backend Firestore est celui de la vraie Plot Twist(ed), rien ne doit y
///   être lu ni écrit depuis une version de test.
const bool kInternalBuild = bool.fromEnvironment('INTERNAL_BUILD') || kWebTest;

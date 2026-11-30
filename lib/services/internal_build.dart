/// Version interne de « Plot Twisted 2 — Continent » (APK de test, jamais
/// publiée) : `flutter build apk --dart-define=INTERNAL_BUILD=true`.
///
/// Dans cette version :
/// - aucun service en ligne n'est lancé (ni Firebase, ni consentement RGPD,
///   ni pubs AdMob, ni notifications) — voir main.dart ;
/// - les pubs sont remplacées par [NoAdService] (pub récompensée accordée
///   tout de suite, pub forcée sans effet) ;
/// - le classement, le multijoueur et la sauvegarde Google sont coupés : le
///   backend Firestore est celui de la vraie Plot Twist(ed), rien ne doit y
///   être lu ni écrit depuis une version de test.
const bool kInternalBuild = bool.fromEnvironment('INTERNAL_BUILD');

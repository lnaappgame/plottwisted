import 'dart:async' show unawaited;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb, defaultTargetPlatform, TargetPlatform, protected, visibleForTesting;
import 'package:google_sign_in/google_sign_in.dart';
import 'account_deletion.dart';
import 'cloud_backup_codec.dart';
import 'internal_build.dart';

export 'account_deletion.dart' show AccountDeletionOutcome, AccountDeletionReport;

/// Résultat du flux "lier mon compte Google" (voir [CloudSyncService.connectGoogleAccount]).
enum AccountLinkResult {
  /// Le compte anonyme actuel vient d'être lié à ce compte Google — c'est la
  /// première fois que ce compte Google est utilisé avec l'app.
  linkedNew,

  /// Ce compte Google était déjà lié à un autre appareil : la session a basculé
  /// sur ce compte existant. L'appelant doit alors restaurer la sauvegarde
  /// cloud associée (voir [CloudSyncService.restore]).
  restoredExisting,

  /// Le joueur a annulé le sélecteur de compte Google.
  cancelled,

  error,
}

/// Sauvegarde en ligne avec un compte Google proposée dans les Paramètres :
/// Android seulement pour la sortie. Sur iPhone, la règle 4.8 d'Apple
/// imposerait de proposer aussi « Se connecter avec Apple » à côté de
/// Google : masquée en attendant que ce soit ajouté.
// Coupée dans la version interne de PT 2 (voir kInternalBuild).
bool get cloudBackupAvailable => !kInternalBuild && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Sauvegarde/restauration de la progression via un compte Google lié à
/// l'identifiant Firebase anonyme existant — pour ne pas perdre sa
/// progression en changeant de téléphone ou en réinstallant l'app. Jamais
/// bloquant : toute erreur réseau laisse simplement le joueur en mode
/// local-only, comme avant cette fonctionnalité.
///
/// Nécessite, côté console Firebase (pas du code) : activer "Google" comme
/// fournisseur de connexion (Authentication → Sign-in method) et
/// redéplacer `google-services.json` une fois fait — voir le README.
class CloudSyncService {
  bool _googleInitialized = false;

  bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize();
    _googleInitialized = true;
  }

  Future<void> _ensureFirebaseReady() async {
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  }

  /// `true` si le compte actuellement connecté est lié à une identité Google
  /// (donc que sa progression peut être restaurée sur un autre appareil).
  ///
  /// Firebase.initializeApp() se lance en tâche de fond après l'intro (voir
  /// main.dart, pour ne pas retarder le splash) : si l'écran Réglages
  /// s'ouvre avant que ça se termine, FirebaseAuth.instance lève une
  /// exception ("No Firebase App '[DEFAULT]'..."), ce qui plantait le build
  /// entier de la Dialog (écran vide). Ce getter est appelé directement
  /// depuis build(), sans try/catch possible autour — d'où ce garde-fou.
  bool get isLinked {
    if (Firebase.apps.isEmpty) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    return user.providerData.any((p) => p.providerId == 'google.com');
  }

  /// L'adresse e-mail du compte Google lié, ou `null` si non lié.
  String? get linkedEmail {
    if (Firebase.apps.isEmpty) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    for (final p in user.providerData) {
      if (p.providerId == 'google.com') return p.email;
    }
    return null;
  }

  /// Lance le sélecteur de compte Google, puis :
  /// - lie ce compte à l'identifiant anonyme actuel s'il est encore libre
  ///   ([AccountLinkResult.linkedNew]) ;
  /// - bascule sur le compte existant s'il était déjà lié ailleurs
  ///   ([AccountLinkResult.restoredExisting]) — l'appelant doit alors
  ///   appeler [restore] et écraser la sauvegarde locale avec son résultat.
  Future<AccountLinkResult> connectGoogleAccount() async {
    if (!_supported) return AccountLinkResult.error;
    try {
      await _ensureGoogleInitialized();
      await _ensureFirebaseReady();

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) return AccountLinkResult.error;
      final credential = GoogleAuthProvider.credential(idToken: idToken);

      try {
        await FirebaseAuth.instance.currentUser!.linkWithCredential(credential);
        return AccountLinkResult.linkedNew;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' || e.code == 'email-already-in-use') {
          await FirebaseAuth.instance.signInWithCredential(credential);
          return AccountLinkResult.restoredExisting;
        }
        return AccountLinkResult.error;
      }
    } on GoogleSignInException catch (e) {
      return e.code == GoogleSignInExceptionCode.canceled ? AccountLinkResult.cancelled : AccountLinkResult.error;
    } catch (_) {
      return AccountLinkResult.error;
    }
  }

  /// Sauvegarde l'intégralité des données locales fournies vers Firestore,
  /// sous le compte actuellement connecté. Retourne `true` en cas de succès.
  /// Jamais pendant la suppression du compte : la sauvegarde automatique (app
  /// mise en arrière-plan, par exemple par le sélecteur de compte Google)
  /// recréerait `backups/{uid}` juste après sa suppression.
  ///
  /// Le document part dans la forme que Firestore accepte (voir
  /// [encodeBackupForFirestore]) : une liste placée directement dans une
  /// liste (tuiles et essais d'une grille en cours) faisait refuser toute la
  /// copie, en silence.
  Future<bool> backup(Map<String, dynamic> allLocalData) async {
    if (!_supported || _deletingAccount || _restoring) return false;
    try {
      return await sendBackupDocument(encodeBackupForFirestore(allLocalData));
    } catch (e, stack) {
      reportFailure('backup', e, stack);
      return false;
    }
  }

  /// Un échec de la copie de secours ne reste plus muet : erreur non fatale dans Crashlytics (hors consentement,
  /// comme les plantages : intérêt légitime). Jamais de donnée de la partie ni d'identifiant : le type de l'erreur,
  /// son code Firebase et son message, dont toute suite de 20 caractères ou plus (identifiant de compte, chemin
  /// `backups/<uid>`) est masquée. Décision de PT prime du 22/12 : c'est ce silence qui a caché, depuis octobre, que
  /// Firestore refusait la copie (aucune copie n'avait de partie en cours).
  @protected
  @visibleForTesting
  void reportFailure(String stage, Object error, StackTrace stack) {
    final code = error is FirebaseException ? error.code : '';
    final raw = error is FirebaseException ? (error.message ?? '') : '$error';
    var message = raw.replaceAll(RegExp(r'[A-Za-z0-9_\-]{20,}'), '<id>');
    if (message.length > 200) message = '${message.substring(0, 200)}…';
    debugPrint('Copie de secours en erreur ($stage, ${error.runtimeType} $code) : $message');
    try {
      unawaited(FirebaseCrashlytics.instance
          .recordError(StateError('copie de secours $stage : ${error.runtimeType} $code : $message'), stack,
              reason: 'copie de secours en ligne en erreur', fatal: false)
          .catchError((Object _) {}));
    } catch (_) {}
  }

  /// L'écriture Firestore seule, à part pour les tests : [document] est déjà
  /// dans la forme envoyée. Faux sans compte.
  @protected
  @visibleForTesting
  Future<bool> sendBackupDocument(Map<String, dynamic> document) async {
    await _ensureFirebaseReady();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    await FirebaseFirestore.instance.collection('backups').doc(uid).set({
      ...document,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  /// Récupère la dernière sauvegarde connue pour le compte actuellement
  /// connecté, ou `null` si aucune (nouveau joueur, ou pas encore de backup).
  /// Elle est rendue dans la forme de la copie locale (voir
  /// [decodeBackupFromFirestore]), prête pour SaveService.writeAllFromBackup.
  Future<Map<String, dynamic>?> restore() async {
    if (!_supported) return null;
    try {
      final document = await fetchBackupDocument();
      return document == null ? null : decodeBackupFromFirestore(document);
    } catch (e, stack) {
      reportFailure('restore', e, stack);
      return null;
    }
  }

  /// La lecture Firestore seule, à part pour les tests : le document tel
  /// qu'il est stocké, ou `null` sans compte ni copie.
  @protected
  @visibleForTesting
  Future<Map<String, dynamic>?> fetchBackupDocument() async {
    await _ensureFirebaseReady();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    final doc = await FirebaseFirestore.instance.collection('backups').doc(uid).get();
    if (!doc.exists) return null;
    return doc.data();
  }

  bool _deletingAccount = false;

  /// Liaison du compte Google et restauration en cours (du choix du compte à la fin du rechargement des états) :
  /// aucune sauvegarde automatique ne part. Sinon, mettre l'appli en arrière-plan pendant la roue d'attente envoyait
  /// la partie neuve de ce téléphone dans la copie du compte, juste avant qu'on la lise (relecture 2.2.0, constat 9).
  bool _restoring = false;
  bool get restoring => _restoring;

  /// Début de la liaison ou de la restauration. Toujours suivi de [endRestore], dans un `finally`.
  void beginRestore() => _restoring = true;

  /// Fin de la liaison ou de la restauration : les sauvegardes repartent.
  void endRestore() => _restoring = false;

  /// Suppression du compte en cours (aucune sauvegarde ne part).
  bool get deletingAccount => _deletingAccount;

  static const _deletionTimeout = Duration(seconds: 10);

  /// « Supprimer ma sauvegarde et me déconnecter » (Réglages, compte Google
  /// lié) : efface `backups/{uid}`, l'entrée du classement des joueurs
  /// ([leaveLeaderboard], le retrait existant, vrai s'il a réussi),
  /// `multiplayer_players/{uid}`, puis le compte Firebase, et enfin la
  /// connexion Google. Ordre et tolérance aux erreurs : voir
  /// [runAccountDeletion]. La partie locale n'est pas touchée.
  ///
  /// Après coup, `currentUser` vaut null : les services qui en ont besoin
  /// (classements, Multijoueur, sauvegarde) recréent un identifiant anonyme
  /// au premier appel (`signInAnonymously` quand `currentUser == null`).
  Future<AccountDeletionReport> deleteAccount({Future<bool> Function()? leaveLeaderboard}) async {
    if (!_supported || Firebase.apps.isEmpty) return const AccountDeletionReport(AccountDeletionOutcome.failed);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const AccountDeletionReport(AccountDeletionOutcome.failed);
    final uid = user.uid;
    final db = FirebaseFirestore.instance;
    _deletingAccount = true;
    try {
      return await runAccountDeletion(AccountDeletionSteps(
        deleteBackup: () => db.collection('backups').doc(uid).delete().timeout(_deletionTimeout),
        deleteLeaderboardEntries: () async {
          if (leaveLeaderboard == null) return;
          if (!await leaveLeaderboard()) throw StateError('classement des joueurs non effacé');
        },
        deleteMultiplayerProfile: () => db.collection('multiplayer_players').doc(uid).delete().timeout(_deletionTimeout),
        deleteUser: () async {
          final current = FirebaseAuth.instance.currentUser;
          // Jamais un autre compte que celui des données effacées ci-dessus.
          if (current == null || current.uid != uid) throw StateError('compte changé pendant la suppression');
          try {
            await current.delete();
            return UserDeletionStatus.done;
          } on FirebaseAuthException catch (e) {
            if (e.code == 'requires-recent-login') return UserDeletionStatus.requiresRecentLogin;
            rethrow;
          }
        },
        reauthenticate: () => _reauthenticateWithGoogle(uid),
        disconnectGoogle: () async {
          await _ensureGoogleInitialized();
          await GoogleSignIn.instance.disconnect();
        },
      ));
    } finally {
      _deletingAccount = false;
    }
  }

  /// Firebase demande une connexion récente pour supprimer le compte : le
  /// sélecteur Google s'ouvre, le joueur choisit le même compte, puis la
  /// session Firebase est reconfirmée avec ce jeton.
  Future<ReauthStatus> _reauthenticateWithGoogle(String uid) async {
    try {
      await _ensureGoogleInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) return ReauthStatus.failed;
      final current = FirebaseAuth.instance.currentUser;
      if (current == null || current.uid != uid) return ReauthStatus.failed;
      // Un autre compte Google que celui lié : Firebase refuse (user-mismatch).
      await current.reauthenticateWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      return ReauthStatus.ok;
    } on GoogleSignInException catch (e) {
      return e.code == GoogleSignInExceptionCode.canceled ? ReauthStatus.cancelled : ReauthStatus.failed;
    } catch (_) {
      return ReauthStatus.failed;
    }
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr')
  ];

  /// Nom de l'application
  ///
  /// In fr, this message translates to:
  /// **'Plot Twist(ed)'**
  String get appTitle;

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'PARAMÈTRES'**
  String get settingsTitle;

  /// No description provided for @settingsLightMode.
  ///
  /// In fr, this message translates to:
  /// **'🌗 Mode clair'**
  String get settingsLightMode;

  /// Écran d'accueil en jaune, façon affiche (comme la fiche des stores)
  ///
  /// In fr, this message translates to:
  /// **'🎞️ Accueil jaune'**
  String get settingsPosterHome;

  /// Faux noms du bandeau de pellicule de l'accueil jaune, séparés par |
  ///
  /// In fr, this message translates to:
  /// **'SHERLOCK HOLMES ?|THE DUDE ?|ONCLE FÉTIDE ?'**
  String get homePosterNames;

  /// No description provided for @settingsSfx.
  ///
  /// In fr, this message translates to:
  /// **'🔊 Effets sonores'**
  String get settingsSfx;

  /// No description provided for @settingsVibrations.
  ///
  /// In fr, this message translates to:
  /// **'📳 Vibrations'**
  String get settingsVibrations;

  /// No description provided for @settingsColorblind.
  ///
  /// In fr, this message translates to:
  /// **'👁️ Mode daltonien'**
  String get settingsColorblind;

  /// No description provided for @settingsDyslexic.
  ///
  /// In fr, this message translates to:
  /// **'📖 Mode dyslexique'**
  String get settingsDyslexic;

  /// No description provided for @settingsTextSize.
  ///
  /// In fr, this message translates to:
  /// **'🔎 Taille des caractères'**
  String get settingsTextSize;

  /// No description provided for @settingsTextSizeSmall.
  ///
  /// In fr, this message translates to:
  /// **'Petit'**
  String get settingsTextSizeSmall;

  /// No description provided for @settingsTextSizeLarge.
  ///
  /// In fr, this message translates to:
  /// **'Grand'**
  String get settingsTextSizeLarge;

  /// No description provided for @settingsLanguage.
  ///
  /// In fr, this message translates to:
  /// **'🌐 Langue'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageFrench.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get settingsLanguageFrench;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In fr, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// No description provided for @settingsInputMode.
  ///
  /// In fr, this message translates to:
  /// **'⌨️ Saisie des lettres'**
  String get settingsInputMode;

  /// No description provided for @settingsInputTiles.
  ///
  /// In fr, this message translates to:
  /// **'Tuiles'**
  String get settingsInputTiles;

  /// No description provided for @settingsInputAzerty.
  ///
  /// In fr, this message translates to:
  /// **'AZERTY'**
  String get settingsInputAzerty;

  /// No description provided for @settingsInputQwerty.
  ///
  /// In fr, this message translates to:
  /// **'QWERTY'**
  String get settingsInputQwerty;

  /// No description provided for @settingsAdPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'🔒 Options de confidentialité des pubs'**
  String get settingsAdPrivacy;

  /// No description provided for @settingsCgu.
  ///
  /// In fr, this message translates to:
  /// **'Conditions générales d\'utilisation'**
  String get settingsCgu;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Politique de confidentialité'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsResetSave.
  ///
  /// In fr, this message translates to:
  /// **'🗑️ RÉINITIALISER LA SAUVEGARDE'**
  String get settingsResetSave;

  /// No description provided for @settingsClose.
  ///
  /// In fr, this message translates to:
  /// **'FERMER'**
  String get settingsClose;

  /// No description provided for @settingsAccountLinked.
  ///
  /// In fr, this message translates to:
  /// **'✅ Compte lié : {email}'**
  String settingsAccountLinked(String email);

  /// No description provided for @settingsAccountLocalOnly.
  ///
  /// In fr, this message translates to:
  /// **'☁️ Progression sauvegardée uniquement sur cet appareil'**
  String get settingsAccountLocalOnly;

  /// No description provided for @settingsSaveWithGoogle.
  ///
  /// In fr, this message translates to:
  /// **'🔗 Sauvegarder avec Google'**
  String get settingsSaveWithGoogle;

  /// No description provided for @settingsSaveNow.
  ///
  /// In fr, this message translates to:
  /// **'🔄 Sauvegarder maintenant'**
  String get settingsSaveNow;

  /// No description provided for @settingsGoogleLinkedSnack.
  ///
  /// In fr, this message translates to:
  /// **'✅ Compte Google lié. Ta progression est sauvegardée.'**
  String get settingsGoogleLinkedSnack;

  /// No description provided for @settingsGoogleLinkedNoBackupSnack.
  ///
  /// In fr, this message translates to:
  /// **'Compte Google lié, mais aucune sauvegarde trouvée.'**
  String get settingsGoogleLinkedNoBackupSnack;

  /// No description provided for @settingsGoogleErrorSnack.
  ///
  /// In fr, this message translates to:
  /// **'⚠️ Échec de la connexion. Réessaie plus tard.'**
  String get settingsGoogleErrorSnack;

  /// No description provided for @settingsBackupUpToDateSnack.
  ///
  /// In fr, this message translates to:
  /// **'✅ Sauvegarde à jour.'**
  String get settingsBackupUpToDateSnack;

  /// No description provided for @settingsBackupFailedSnack.
  ///
  /// In fr, this message translates to:
  /// **'⚠️ Échec de la sauvegarde. Réessaie plus tard.'**
  String get settingsBackupFailedSnack;

  /// No description provided for @settingsRestoreTitle.
  ///
  /// In fr, this message translates to:
  /// **'☁️ Progression restaurée'**
  String get settingsRestoreTitle;

  /// No description provided for @settingsRestoreBody.
  ///
  /// In fr, this message translates to:
  /// **'Ta sauvegarde a été retrouvée : ta progression est de retour !'**
  String get settingsRestoreBody;

  /// No description provided for @settingsUnderstood.
  ///
  /// In fr, this message translates to:
  /// **'COMPRIS'**
  String get settingsUnderstood;

  /// No description provided for @settingsNoPrivacyNeeded.
  ///
  /// In fr, this message translates to:
  /// **'Rien à configurer pour votre région.'**
  String get settingsNoPrivacyNeeded;

  /// No description provided for @settingsResetConfirm1Title.
  ///
  /// In fr, this message translates to:
  /// **'⚠️ Réinitialiser la sauvegarde ?'**
  String get settingsResetConfirm1Title;

  /// No description provided for @settingsResetConfirm1Body.
  ///
  /// In fr, this message translates to:
  /// **'Toute ta progression (mondes, niveaux, jokers) sera perdue.'**
  String get settingsResetConfirm1Body;

  /// No description provided for @settingsResetConfirm1Cta.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get settingsResetConfirm1Cta;

  /// No description provided for @settingsCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get settingsCancel;

  /// No description provided for @settingsResetConfirm2Title.
  ///
  /// In fr, this message translates to:
  /// **'⚠️ Es-tu bien sûr(e) ?'**
  String get settingsResetConfirm2Title;

  /// No description provided for @settingsResetConfirm2Body.
  ///
  /// In fr, this message translates to:
  /// **'Cette action est définitive : la sauvegarde sera supprimée et le jeu reprendra de zéro.'**
  String get settingsResetConfirm2Body;

  /// No description provided for @settingsResetConfirm2Cta.
  ///
  /// In fr, this message translates to:
  /// **'Réinitialiser'**
  String get settingsResetConfirm2Cta;

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ma sauvegarde et me déconnecter'**
  String get settingsDeleteAccount;

  /// No description provided for @settingsDeleteAccountTitle.
  ///
  /// In fr, this message translates to:
  /// **'⚠️ Supprimer ta sauvegarde ?'**
  String get settingsDeleteAccountTitle;

  /// No description provided for @settingsDeleteAccountBody.
  ///
  /// In fr, this message translates to:
  /// **'Ta sauvegarde en ligne, ton compte lié à Google ({email}), ta place au classement et ta fiche Multijoueur seront supprimés définitivement. Le jeu continue de fonctionner normalement et ta partie reste sur ce téléphone.'**
  String settingsDeleteAccountBody(String email);

  /// No description provided for @settingsDeleteAccountCta.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get settingsDeleteAccountCta;

  /// No description provided for @settingsDeleteAccountDoneSnack.
  ///
  /// In fr, this message translates to:
  /// **'✅ C\'est fait : ta sauvegarde en ligne et ton compte sont supprimés. Ta partie reste sur ce téléphone.'**
  String get settingsDeleteAccountDoneSnack;

  /// No description provided for @settingsDeleteAccountPartialTitle.
  ///
  /// In fr, this message translates to:
  /// **'Compte supprimé'**
  String get settingsDeleteAccountPartialTitle;

  /// No description provided for @settingsDeleteAccountPartialBody.
  ///
  /// In fr, this message translates to:
  /// **'Ton compte est supprimé, mais une partie de tes données en ligne n\'a pas pu être effacée. Pour finir, passe par la page web de suppression.'**
  String get settingsDeleteAccountPartialBody;

  /// No description provided for @settingsDeleteAccountReauthTitle.
  ///
  /// In fr, this message translates to:
  /// **'⚠️ Confirmation de Google nécessaire'**
  String get settingsDeleteAccountReauthTitle;

  /// No description provided for @settingsDeleteAccountReauthBody.
  ///
  /// In fr, this message translates to:
  /// **'Google doit confirmer que c\'est bien toi avant de supprimer ton compte. Réessaie en choisissant le même compte Google, ou passe par la page web de suppression.'**
  String get settingsDeleteAccountReauthBody;

  /// No description provided for @settingsDeleteAccountFailedTitle.
  ///
  /// In fr, this message translates to:
  /// **'⚠️ Suppression impossible'**
  String get settingsDeleteAccountFailedTitle;

  /// No description provided for @settingsDeleteAccountFailedBody.
  ///
  /// In fr, this message translates to:
  /// **'Ton compte n\'a pas pu être supprimé. Vérifie ta connexion et réessaie, ou passe par la page web de suppression.'**
  String get settingsDeleteAccountFailedBody;

  /// No description provided for @settingsDeleteAccountOpenPage.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la page web'**
  String get settingsDeleteAccountOpenPage;

  /// No description provided for @settingsDeleteDataLink.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte et mes données (page web)'**
  String get settingsDeleteDataLink;

  /// No description provided for @commonRulesTitle.
  ///
  /// In fr, this message translates to:
  /// **'RÈGLES DU JEU'**
  String get commonRulesTitle;

  /// No description provided for @commonClose.
  ///
  /// In fr, this message translates to:
  /// **'FERMER'**
  String get commonClose;

  /// No description provided for @commonLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement…'**
  String get commonLoading;

  /// No description provided for @commonAdUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Pub indisponible pour le moment, réessaie plus tard.'**
  String get commonAdUnavailable;

  /// No description provided for @commonClear.
  ///
  /// In fr, this message translates to:
  /// **'EFFACER'**
  String get commonClear;

  /// No description provided for @commonValidate.
  ///
  /// In fr, this message translates to:
  /// **'VALIDER'**
  String get commonValidate;

  /// No description provided for @commonDayAbbr.
  ///
  /// In fr, this message translates to:
  /// **'j'**
  String get commonDayAbbr;

  /// No description provided for @defiTitle.
  ///
  /// In fr, this message translates to:
  /// **'DÉFI DU JOUR'**
  String get defiTitle;

  /// No description provided for @defiRule1.
  ///
  /// In fr, this message translates to:
  /// **'Un thème (\"commun\") différent chaque jour, le même pour tous les joueurs.'**
  String get defiRule1;

  /// No description provided for @defiRule2.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les cases-réponses sont visibles dès le départ. Un indice dédié s\'affiche pour chacune, une seule fois, dans un ordre fixe.'**
  String get defiRule2;

  /// No description provided for @defiRule3.
  ///
  /// In fr, this message translates to:
  /// **'Tape la case qui correspond à l\'indice affiché.'**
  String get defiRule3;

  /// No description provided for @defiRule4.
  ///
  /// In fr, this message translates to:
  /// **'Bonne réponse : la case disparaît, indice suivant. Mauvaise réponse : +5 secondes de pénalité, la case reste, indice suivant quand même.'**
  String get defiRule4;

  /// No description provided for @defiRule5.
  ///
  /// In fr, this message translates to:
  /// **'Le chrono tourne du premier \"Commencer\" jusqu\'au dernier indice.'**
  String get defiRule5;

  /// No description provided for @defiRule6.
  ///
  /// In fr, this message translates to:
  /// **'Une pub permet de rejouer le même défi (pour battre ton record) ou de tenter un autre commun jamais joué.'**
  String get defiRule6;

  /// No description provided for @defiRule7.
  ///
  /// In fr, this message translates to:
  /// **'Bonus de jokers à ta première partie d\'un commun : sans faute = 1 joker mineur ; moins de 30 s (pénalités comprises) = 1 mineur, ou moins de 20 s = 1 majeur à la place.'**
  String get defiRule7;

  /// No description provided for @defiRewardPerfect.
  ///
  /// In fr, this message translates to:
  /// **'Sans faute'**
  String get defiRewardPerfect;

  /// No description provided for @defiRewardUnder30.
  ///
  /// In fr, this message translates to:
  /// **'Moins de 30 s'**
  String get defiRewardUnder30;

  /// No description provided for @defiRewardUnder20.
  ///
  /// In fr, this message translates to:
  /// **'Moins de 20 s'**
  String get defiRewardUnder20;

  /// No description provided for @defiRewardsReplay.
  ///
  /// In fr, this message translates to:
  /// **'Pas de bonus de jokers en rejouant un commun déjà joué.'**
  String get defiRewardsReplay;

  /// No description provided for @defiCasesInfo.
  ///
  /// In fr, this message translates to:
  /// **'{count} cases-réponses, {count} indices — tape la bonne case pour chaque indice.'**
  String defiCasesInfo(int count);

  /// No description provided for @defiBestTime.
  ///
  /// In fr, this message translates to:
  /// **'⏱️ Ton meilleur temps : {time}'**
  String defiBestTime(String time);

  /// No description provided for @defiStart.
  ///
  /// In fr, this message translates to:
  /// **'COMMENCER'**
  String get defiStart;

  /// No description provided for @defiCompleted.
  ///
  /// In fr, this message translates to:
  /// **'🎉 DÉFI TERMINÉ !'**
  String get defiCompleted;

  /// No description provided for @defiBonusLabel.
  ///
  /// In fr, this message translates to:
  /// **'Défi bonus'**
  String get defiBonusLabel;

  /// No description provided for @defiTimeReal.
  ///
  /// In fr, this message translates to:
  /// **'Temps réel'**
  String get defiTimeReal;

  /// No description provided for @defiTimePenalties.
  ///
  /// In fr, this message translates to:
  /// **'Pénalités'**
  String get defiTimePenalties;

  /// No description provided for @defiTimeTotal.
  ///
  /// In fr, this message translates to:
  /// **'Temps total'**
  String get defiTimeTotal;

  /// No description provided for @defiNewRecord.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Nouveau record personnel !'**
  String get defiNewRecord;

  /// No description provided for @defiBestTimeResult.
  ///
  /// In fr, this message translates to:
  /// **'⏱️ Meilleur temps : {time}'**
  String defiBestTimeResult(String time);

  /// No description provided for @defiWatchAdReplay.
  ///
  /// In fr, this message translates to:
  /// **'🎬 Regarder une pub pour rejouer'**
  String get defiWatchAdReplay;

  /// No description provided for @defiWatchAdBonus.
  ///
  /// In fr, this message translates to:
  /// **'🎬 Regarder une pub pour un autre défi'**
  String get defiWatchAdBonus;

  /// No description provided for @defiMoreComing.
  ///
  /// In fr, this message translates to:
  /// **'De nouvelles énigmes arrivent très vite'**
  String get defiMoreComing;

  /// No description provided for @defiBackHome.
  ///
  /// In fr, this message translates to:
  /// **'RETOUR À L\'ACCUEIL'**
  String get defiBackHome;

  /// No description provided for @enigmeIncomplete.
  ///
  /// In fr, this message translates to:
  /// **'Complète toutes les lettres avant de valider.'**
  String get enigmeIncomplete;

  /// No description provided for @enigmeNoAttempts.
  ///
  /// In fr, this message translates to:
  /// **'Plus de tentatives pour aujourd\'hui — reviens demain ou regarde une pub.'**
  String get enigmeNoAttempts;

  /// No description provided for @enigmeWrong.
  ///
  /// In fr, this message translates to:
  /// **'Ce n\'est pas ça — {n} tentative(s) restante(s) aujourd\'hui.'**
  String enigmeWrong(int n);

  /// No description provided for @enigmeAdLetterEarned.
  ///
  /// In fr, this message translates to:
  /// **'+1 lettre révélée !'**
  String get enigmeAdLetterEarned;

  /// No description provided for @enigmeAdAttemptEarned.
  ///
  /// In fr, this message translates to:
  /// **'+1 tentative pour aujourd\'hui !'**
  String get enigmeAdAttemptEarned;

  /// No description provided for @enigmeRule1.
  ///
  /// In fr, this message translates to:
  /// **'Une nouvelle énigme chaque semaine (lundi 00h00 GMT à dimanche 23h59 GMT), la même pour tous les joueurs.'**
  String get enigmeRule1;

  /// No description provided for @enigmeRule2.
  ///
  /// In fr, this message translates to:
  /// **'Le texte se révèle 1 lettre par heure, dans un ordre mélangé (pas celui du texte) — impossible de repérer où commencent ou finissent les mots avant de les avoir révélés.'**
  String get enigmeRule2;

  /// No description provided for @enigmeRule3.
  ///
  /// In fr, this message translates to:
  /// **'Devine le sujet (film, acteur ou personnage) avec les tuiles de lettres, comme dans le jeu principal.'**
  String get enigmeRule3;

  /// No description provided for @enigmeRule4.
  ///
  /// In fr, this message translates to:
  /// **'1 tentative gratuite par jour, plus jusqu\'à 5 en regardant une pub (1 tentative par pub).'**
  String get enigmeRule4;

  /// No description provided for @enigmeRule5.
  ///
  /// In fr, this message translates to:
  /// **'Une autre pub révèle 1 lettre de plus, jusqu\'à 5 fois par jour — indépendamment des tentatives.'**
  String get enigmeRule5;

  /// No description provided for @enigmeRule6.
  ///
  /// In fr, this message translates to:
  /// **'Aucun joker n\'est utilisable pendant l\'énigme.'**
  String get enigmeRule6;

  /// No description provided for @enigmeRewardsHeader.
  ///
  /// In fr, this message translates to:
  /// **'RÉCOMPENSES SELON LE JOUR'**
  String get enigmeRewardsHeader;

  /// No description provided for @enigmeRewardDayLabel.
  ///
  /// In fr, this message translates to:
  /// **'Jour {n}'**
  String enigmeRewardDayLabel(int n);

  /// No description provided for @enigmeReward1.
  ///
  /// In fr, this message translates to:
  /// **'1 joker de chaque type'**
  String get enigmeReward1;

  /// No description provided for @enigmeReward2.
  ///
  /// In fr, this message translates to:
  /// **'2 majeurs + 2 mineurs'**
  String get enigmeReward2;

  /// No description provided for @enigmeReward3.
  ///
  /// In fr, this message translates to:
  /// **'2 majeurs + 1 mineur'**
  String get enigmeReward3;

  /// No description provided for @enigmeReward4.
  ///
  /// In fr, this message translates to:
  /// **'1 majeur + 2 mineurs'**
  String get enigmeReward4;

  /// No description provided for @enigmeReward5.
  ///
  /// In fr, this message translates to:
  /// **'1 majeur'**
  String get enigmeReward5;

  /// No description provided for @enigmeReward6.
  ///
  /// In fr, this message translates to:
  /// **'2 mineurs'**
  String get enigmeReward6;

  /// No description provided for @enigmeReward7.
  ///
  /// In fr, this message translates to:
  /// **'1 mineur'**
  String get enigmeReward7;

  /// No description provided for @enigmeHistoryTitle.
  ///
  /// In fr, this message translates to:
  /// **'HISTORIQUE'**
  String get enigmeHistoryTitle;

  /// No description provided for @enigmeHistoryExplain.
  ///
  /// In fr, this message translates to:
  /// **'Le classement d\'une semaine repart à zéro dès le lundi suivant, mais tes résultats restent ici.'**
  String get enigmeHistoryExplain;

  /// No description provided for @enigmeBestRanking.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Meilleur classement'**
  String get enigmeBestRanking;

  /// No description provided for @enigmeBestTimeLabel.
  ///
  /// In fr, this message translates to:
  /// **'⏱️ Meilleur temps'**
  String get enigmeBestTimeLabel;

  /// No description provided for @enigmeNoneSolved.
  ///
  /// In fr, this message translates to:
  /// **'Aucune énigme résolue pour l\'instant.'**
  String get enigmeNoneSolved;

  /// No description provided for @enigmeTitle.
  ///
  /// In fr, this message translates to:
  /// **'L\'ÉNIGME DE LA SEMAINE'**
  String get enigmeTitle;

  /// No description provided for @enigmeZoom.
  ///
  /// In fr, this message translates to:
  /// **'Agrandir'**
  String get enigmeZoom;

  /// No description provided for @enigmeDayOf7.
  ///
  /// In fr, this message translates to:
  /// **'Jour {n} / 7'**
  String enigmeDayOf7(int n);

  /// No description provided for @enigmeYear.
  ///
  /// In fr, this message translates to:
  /// **'Année : {value}'**
  String enigmeYear(String value);

  /// No description provided for @enigmeAge.
  ///
  /// In fr, this message translates to:
  /// **'Âge : {value}'**
  String enigmeAge(String value);

  /// No description provided for @enigmeNextLetterIn.
  ///
  /// In fr, this message translates to:
  /// **'Prochaine lettre dévoilée dans {countdown}'**
  String enigmeNextLetterIn(String countdown);

  /// No description provided for @enigmeAttemptsLeft.
  ///
  /// In fr, this message translates to:
  /// **'{n} tentative(s) restante(s) aujourd\'hui'**
  String enigmeAttemptsLeft(int n);

  /// No description provided for @enigmeWatchAdLetter.
  ///
  /// In fr, this message translates to:
  /// **'🎬 Regarder une pub (+1 lettre)'**
  String get enigmeWatchAdLetter;

  /// No description provided for @enigmeWatchAdAttempt.
  ///
  /// In fr, this message translates to:
  /// **'🎬 Pub (+1 tentative)'**
  String get enigmeWatchAdAttempt;

  /// No description provided for @enigmeComeBackTomorrow.
  ///
  /// In fr, this message translates to:
  /// **'Reviens demain'**
  String get enigmeComeBackTomorrow;

  /// No description provided for @enigmeTopTenSnack.
  ///
  /// In fr, this message translates to:
  /// **'🔴 Top 10% mondial ! +1 Joker Rouge'**
  String get enigmeTopTenSnack;

  /// No description provided for @enigmeSolvedTitle.
  ///
  /// In fr, this message translates to:
  /// **'🎉 RÉSOLU !'**
  String get enigmeSolvedTitle;

  /// No description provided for @enigmeFoundIn.
  ///
  /// In fr, this message translates to:
  /// **'Trouvé en {time} (jour {day})'**
  String enigmeFoundIn(String time, int day);

  /// No description provided for @enigmeRewardLabel.
  ///
  /// In fr, this message translates to:
  /// **'Récompense : {labels}'**
  String enigmeRewardLabel(String labels);

  /// No description provided for @enigmeRankCalculating.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Calcul du classement…'**
  String get enigmeRankCalculating;

  /// No description provided for @enigmeRankUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Classement indisponible pour le moment'**
  String get enigmeRankUnavailable;

  /// No description provided for @enigmeRankingLine.
  ///
  /// In fr, this message translates to:
  /// **'{rank} sur {total} joueur(s)'**
  String enigmeRankingLine(String rank, int total);

  /// No description provided for @enigmeRewardNextWeek.
  ///
  /// In fr, this message translates to:
  /// **'🎁 À recevoir la semaine prochaine : {reward}'**
  String enigmeRewardNextWeek(String reward);

  /// No description provided for @enigmeRewardsWhen.
  ///
  /// In fr, this message translates to:
  /// **'Les jokers sont remis la semaine suivante, à ta première visite de L\'énigme de la semaine (classement final, top 10 % mondial = 1 joker rouge en plus). Sans visite cette semaine-là, ils sont perdus.'**
  String get enigmeRewardsWhen;

  /// No description provided for @enigmeBilanTitle.
  ///
  /// In fr, this message translates to:
  /// **'🏆 BILAN DE LA SEMAINE'**
  String get enigmeBilanTitle;

  /// No description provided for @enigmeBilanCongrats.
  ///
  /// In fr, this message translates to:
  /// **'Félicitations ! Tu as terminé {classement}.'**
  String enigmeBilanCongrats(String classement);

  /// No description provided for @enigmeBilanTop.
  ///
  /// In fr, this message translates to:
  /// **'Tu es dans le top {percent} % des joueurs de la semaine.'**
  String enigmeBilanTop(int percent);

  /// No description provided for @enigmeBilanOnlyOne.
  ///
  /// In fr, this message translates to:
  /// **'Tu es le seul joueur à l\'avoir trouvée cette semaine !'**
  String get enigmeBilanOnlyOne;

  /// No description provided for @enigmeBilanAlreadyGranted.
  ///
  /// In fr, this message translates to:
  /// **'Tes jokers t\'ont déjà été remis quand tu l\'as trouvée.'**
  String get enigmeBilanAlreadyGranted;

  /// No description provided for @enigmeBilanMissed.
  ///
  /// In fr, this message translates to:
  /// **'Tu ne l\'as pas trouvée cette fois. La réponse était :'**
  String get enigmeBilanMissed;

  /// No description provided for @enigmeBilanMissedNext.
  ///
  /// In fr, this message translates to:
  /// **'Pas de jokers cette semaine… la nouvelle énigme t\'attend !'**
  String get enigmeBilanMissedNext;

  /// No description provided for @enigmeHistoryTop.
  ///
  /// In fr, this message translates to:
  /// **'top {percent} %'**
  String enigmeHistoryTop(int percent);

  /// No description provided for @enigmeRankUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Classement indisponible'**
  String get enigmeRankUnknown;

  /// No description provided for @enigmeWeekOf.
  ///
  /// In fr, this message translates to:
  /// **'Semaine du {weekId} · jour {day} · {duration}'**
  String enigmeWeekOf(String weekId, int day, String duration);

  /// No description provided for @gameIncomplete.
  ///
  /// In fr, this message translates to:
  /// **'Remplis toutes les cases avant de valider (même au hasard) !'**
  String get gameIncomplete;

  /// No description provided for @gameWrong.
  ///
  /// In fr, this message translates to:
  /// **'Pas tout à fait... les mots corrects restent acquis !'**
  String get gameWrong;

  /// No description provided for @colorOrange.
  ///
  /// In fr, this message translates to:
  /// **'orange'**
  String get colorOrange;

  /// No description provided for @colorRed.
  ///
  /// In fr, this message translates to:
  /// **'rouge'**
  String get colorRed;

  /// No description provided for @colorPurple.
  ///
  /// In fr, this message translates to:
  /// **'violet'**
  String get colorPurple;

  /// No description provided for @gameOrangeIntro1.
  ///
  /// In fr, this message translates to:
  /// **'Les acteurs surlignés en '**
  String get gameOrangeIntro1;

  /// No description provided for @gameOrangeIntro2.
  ///
  /// In fr, this message translates to:
  /// **' ont joué un même rôle que l\'acteur à trouver (Ben Affleck a joué Batman, tout comme Christian Bale, Michael Keaton, George Clooney, etc...). Un nom orange ne peut pas être révélé directement : il faut d\'abord le faire passer en '**
  String get gameOrangeIntro2;

  /// No description provided for @gameOrangeIntro3.
  ///
  /// In fr, this message translates to:
  /// **' avec un Joker Rouge, puis utiliser les jokers Acteur/Personnage comme d\'habitude. Le Joker Rouge s\'obtient via une pub garantie (une fois par niveau concerné), en terminant dans le top 10% mondial de L\'énigme de la semaine, ou en boutique.'**
  String get gameOrangeIntro3;

  /// No description provided for @gameVioletIntro1.
  ///
  /// In fr, this message translates to:
  /// **'Si un nom est surligné en '**
  String get gameVioletIntro1;

  /// No description provided for @gameVioletIntro2.
  ///
  /// In fr, this message translates to:
  /// **', il s\'agit d\'un lien de parenté ou de proximité avec l\'acteur ou le personnage. Exemple : \"Le valet de Batman\" = Alfred = Michael Caine ou Andy Serkis, etc...'**
  String get gameVioletIntro2;

  /// No description provided for @gameTutorial1.
  ///
  /// In fr, this message translates to:
  /// **'Devine le nom du film à partir du texte suivant. Le nom affiché en 🟢 vert est le vrai personnage de ce film.'**
  String get gameTutorial1;

  /// No description provided for @gameTutorial2.
  ///
  /// In fr, this message translates to:
  /// **'Cette fois, le premier nom est en 🔵 bleu : c\'est le nom du véritable acteur qui a joué ce rôle. Le second nom reste en 🟢 vert : c\'est le vrai personnage de ce film.'**
  String get gameTutorial2;

  /// No description provided for @gameTutorial3.
  ///
  /// In fr, this message translates to:
  /// **'Cette fois, le premier nom est en 🔴 rouge : ce n\'est pas le bon personnage pour ce film, mais un rôle que le même acteur a joué ailleurs. Le nom en 🟢 vert reste le vrai personnage de ce film.'**
  String get gameTutorial3;

  /// No description provided for @gameDirectorLabel.
  ///
  /// In fr, this message translates to:
  /// **'🎬 LE RÉALISATEUR'**
  String get gameDirectorLabel;

  /// No description provided for @gameUnderstood.
  ///
  /// In fr, this message translates to:
  /// **'COMPRIS !'**
  String get gameUnderstood;

  /// No description provided for @gameJokerWon.
  ///
  /// In fr, this message translates to:
  /// **'JOKER GAGNÉ'**
  String get gameJokerWon;

  /// No description provided for @gameJokersWon.
  ///
  /// In fr, this message translates to:
  /// **'JOKERS GAGNÉS'**
  String get gameJokersWon;

  /// No description provided for @gameWorldDone.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Monde {world} terminé !'**
  String gameWorldDone(String world);

  /// No description provided for @gameMinorBonusOffer.
  ///
  /// In fr, this message translates to:
  /// **'3 essais sans trouver... regarder une courte pub pour gagner un joker ?'**
  String get gameMinorBonusOffer;

  /// No description provided for @gameWatchAd.
  ///
  /// In fr, this message translates to:
  /// **'▶ Regarder la pub'**
  String get gameWatchAd;

  /// No description provided for @gameNoThanks.
  ///
  /// In fr, this message translates to:
  /// **'Non merci'**
  String get gameNoThanks;

  /// No description provided for @gameSkipLater.
  ///
  /// In fr, this message translates to:
  /// **'Passer, j\'y reviendrai'**
  String get gameSkipLater;

  /// No description provided for @gameSkipLastLevel.
  ///
  /// In fr, this message translates to:
  /// **'C\'est le dernier niveau de ce monde : il ne peut pas être gardé pour plus tard.'**
  String get gameSkipLastLevel;

  /// No description provided for @gameSkipForGood.
  ///
  /// In fr, this message translates to:
  /// **'Passer définitivement'**
  String get gameSkipForGood;

  /// No description provided for @gameSkipForGoodConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser 1 joker « Passer définitivement » ? Le niveau sera résolu et sa réponse révélée.'**
  String get gameSkipForGoodConfirm;

  /// No description provided for @gameSkipForGoodUse.
  ///
  /// In fr, this message translates to:
  /// **'UTILISER'**
  String get gameSkipForGoodUse;

  /// No description provided for @commonCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get commonCancel;

  /// No description provided for @gameTutorialFinalTransition.
  ///
  /// In fr, this message translates to:
  /// **'Cher cinéphile, tu m\'as l\'air prêt à rentrer sur le plateau, voyons si tu as bien retenu ton texte...'**
  String get gameTutorialFinalTransition;

  /// No description provided for @gameTutorialComplete.
  ///
  /// In fr, this message translates to:
  /// **'Fin du tutoriel, maintenant à toi de jouer. Caméra, moteur..... Action !'**
  String get gameTutorialComplete;

  /// No description provided for @gameWorldCompleteBoth.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Monde {world} terminé — Jokers gagnés : {major} + {minor} !'**
  String gameWorldCompleteBoth(String world, String major, String minor);

  /// No description provided for @gameWorldCompleteMajor.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Monde {world} terminé — Joker gagné : {major} !'**
  String gameWorldCompleteMajor(String world, String major);

  /// No description provided for @gameAllContentComplete.
  ///
  /// In fr, this message translates to:
  /// **'Cher cinéphile, de nouveaux niveaux arrivent très vite.'**
  String get gameAllContentComplete;

  /// No description provided for @gameTutorialCategory.
  ///
  /// In fr, this message translates to:
  /// **'Tutoriel'**
  String get gameTutorialCategory;

  /// No description provided for @onboardRule1.
  ///
  /// In fr, this message translates to:
  /// **'Le nom en 🟢 vert est le vrai personnage. Quel est ce film ?'**
  String get onboardRule1;

  /// No description provided for @onboardRule2.
  ///
  /// In fr, this message translates to:
  /// **'Le nom en 🔵 bleu est le vrai acteur de ce rôle. Le vert reste le vrai personnage.'**
  String get onboardRule2;

  /// No description provided for @onboardRule3.
  ///
  /// In fr, this message translates to:
  /// **'Le nom en 🔴 rouge est un rôle du même acteur dans un autre film. Le vert reste le vrai personnage.'**
  String get onboardRule3;

  /// No description provided for @onboardAlreadyPlayed.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai déjà joué'**
  String get onboardAlreadyPlayed;

  /// No description provided for @onboardDone.
  ///
  /// In fr, this message translates to:
  /// **'Tutoriel terminé ! La carte du cinéma est à toi.\n\nUn nouveau défi t\'attend chaque jour : reviens demain !'**
  String get onboardDone;

  /// No description provided for @onboardContinue.
  ///
  /// In fr, this message translates to:
  /// **'CONTINUER'**
  String get onboardContinue;

  /// No description provided for @homeStreakDays.
  ///
  /// In fr, this message translates to:
  /// **'📅 {days} JOURS D\'AFFILÉE !'**
  String homeStreakDays(int days);

  /// No description provided for @homeStreakReward3.
  ///
  /// In fr, this message translates to:
  /// **'+1 indice 💡'**
  String get homeStreakReward3;

  /// No description provided for @homeStreakReward7.
  ///
  /// In fr, this message translates to:
  /// **'+1 joker rouge 🔴'**
  String get homeStreakReward7;

  /// No description provided for @homeStreakReward14.
  ///
  /// In fr, this message translates to:
  /// **'+1 de chaque joker classique'**
  String get homeStreakReward14;

  /// No description provided for @homeStreakReward28.
  ///
  /// In fr, this message translates to:
  /// **'Cycle complet ! +3 jokers rouges et +3 de chaque joker classique'**
  String get homeStreakReward28;

  /// No description provided for @homeGreat.
  ///
  /// In fr, this message translates to:
  /// **'SUPER !'**
  String get homeGreat;

  /// No description provided for @homePlay.
  ///
  /// In fr, this message translates to:
  /// **'JOUER'**
  String get homePlay;

  /// No description provided for @homeWeeklyPuzzle.
  ///
  /// In fr, this message translates to:
  /// **'🧩 L\'ÉNIGME DE LA SEMAINE'**
  String get homeWeeklyPuzzle;

  /// No description provided for @homeDailyChallenge.
  ///
  /// In fr, this message translates to:
  /// **'🎯 DÉFI DU JOUR'**
  String get homeDailyChallenge;

  /// No description provided for @homeMultiplayer.
  ///
  /// In fr, this message translates to:
  /// **'⚔️ MULTIJOUEUR'**
  String get homeMultiplayer;

  /// No description provided for @homeShop.
  ///
  /// In fr, this message translates to:
  /// **'🛒 Boutique'**
  String get homeShop;

  /// No description provided for @homeHelp.
  ///
  /// In fr, this message translates to:
  /// **'❓ Comment jouer'**
  String get homeHelp;

  /// No description provided for @homeTagline.
  ///
  /// In fr, this message translates to:
  /// **'RETROUVE LE FILM DERRIÈRE LE PITCH'**
  String get homeTagline;

  /// No description provided for @homeChooseAvatar.
  ///
  /// In fr, this message translates to:
  /// **'CHOISIS TON AVATAR'**
  String get homeChooseAvatar;

  /// No description provided for @homeYourId.
  ///
  /// In fr, this message translates to:
  /// **'TON IDENTIFIANT'**
  String get homeYourId;

  /// No description provided for @homeYourNickname.
  ///
  /// In fr, this message translates to:
  /// **'Ton pseudo'**
  String get homeYourNickname;

  /// No description provided for @jokerReveal.
  ///
  /// In fr, this message translates to:
  /// **'RÉVÉLER'**
  String get jokerReveal;

  /// No description provided for @jokerEliminate.
  ///
  /// In fr, this message translates to:
  /// **'ÉLIMINER'**
  String get jokerEliminate;

  /// No description provided for @jokerActor.
  ///
  /// In fr, this message translates to:
  /// **'ACTEUR'**
  String get jokerActor;

  /// No description provided for @jokerCharacter.
  ///
  /// In fr, this message translates to:
  /// **'PERSONNAGE'**
  String get jokerCharacter;

  /// No description provided for @jokerHint.
  ///
  /// In fr, this message translates to:
  /// **'INDICE'**
  String get jokerHint;

  /// No description provided for @jokerRevealWord.
  ///
  /// In fr, this message translates to:
  /// **'RÉVÉLER UN MOT'**
  String get jokerRevealWord;

  /// No description provided for @jokerRedCharacter.
  ///
  /// In fr, this message translates to:
  /// **'PERSONNAGE (ROUGE)'**
  String get jokerRedCharacter;

  /// No description provided for @jokerWinOne.
  ///
  /// In fr, this message translates to:
  /// **'GAGNER UN JOKER'**
  String get jokerWinOne;

  /// No description provided for @jokerLockedSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'verrouillé'**
  String get jokerLockedSubtitle;

  /// No description provided for @jokerAdUnlockSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'🎬 pub → joker'**
  String get jokerAdUnlockSubtitle;

  /// No description provided for @jokerHintUsedSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'utilisé · 🎬'**
  String get jokerHintUsedSubtitle;

  /// No description provided for @jokerRedLockedToast.
  ///
  /// In fr, this message translates to:
  /// **'Plus de joker rouge pour aujourd\'hui sur ce niveau — obtiens-en via le top 10% mondial de L\'énigme de la semaine ou dans la boutique.'**
  String get jokerRedLockedToast;

  /// No description provided for @tipInputTitle.
  ///
  /// In fr, this message translates to:
  /// **'⌨️ Tuiles ou clavier ?'**
  String get tipInputTitle;

  /// No description provided for @tipInputBody.
  ///
  /// In fr, this message translates to:
  /// **'Tu peux placer les lettres avec les tuiles mélangées, ou avec un clavier AZERTY ou QWERTY où les lettres proposées s\'allument. Choisis ton mode : tu pourras le changer à tout moment dans les Paramètres.'**
  String get tipInputBody;

  /// No description provided for @nerfRevealWordTitle.
  ///
  /// In fr, this message translates to:
  /// **'📖 Titre en un seul mot'**
  String get nerfRevealWordTitle;

  /// No description provided for @nerfRevealWordBody.
  ///
  /// In fr, this message translates to:
  /// **'Ce titre ne compte qu\'un seul mot : « Révéler un mot » ne dévoilera qu\'environ un tiers de ses lettres ({count} ici), pas le mot entier.'**
  String nerfRevealWordBody(int count);

  /// No description provided for @nerfRevealWordUse.
  ///
  /// In fr, this message translates to:
  /// **'UTILISER QUAND MÊME'**
  String get nerfRevealWordUse;

  /// No description provided for @pitchDifferentColorHint.
  ///
  /// In fr, this message translates to:
  /// **'Touche un nom dont la couleur est différente du joker choisi.'**
  String get pitchDifferentColorHint;

  /// No description provided for @resultInFilm.
  ///
  /// In fr, this message translates to:
  /// **', dans {film}'**
  String resultInFilm(String film);

  /// No description provided for @resultSeeFilmSheet.
  ///
  /// In fr, this message translates to:
  /// **'Voir la fiche du film'**
  String get resultSeeFilmSheet;

  /// No description provided for @resultNextFilm.
  ///
  /// In fr, this message translates to:
  /// **'SUIVANT'**
  String get resultNextFilm;

  /// No description provided for @worldComplete.
  ///
  /// In fr, this message translates to:
  /// **'MONDE TERMINÉ !'**
  String get worldComplete;

  /// No description provided for @worldChooseNext.
  ///
  /// In fr, this message translates to:
  /// **'Choisis le prochain monde'**
  String get worldChooseNext;

  /// No description provided for @worldNumber.
  ///
  /// In fr, this message translates to:
  /// **'MONDE {n}'**
  String worldNumber(int n);

  /// No description provided for @worldStartHint.
  ///
  /// In fr, this message translates to:
  /// **'Indice de départ : les {count} prochaines devinettes appartiennent à cette catégorie.'**
  String worldStartHint(int count);

  /// No description provided for @instructionsTitle.
  ///
  /// In fr, this message translates to:
  /// **'COMMENT JOUER'**
  String get instructionsTitle;

  /// No description provided for @instructionsIntro.
  ///
  /// In fr, this message translates to:
  /// **'Devine le titre du film à partir d\'un pitch dont les personnages sont désignés par des noms \"masqués\". Utilise les jokers pour t\'aider, puis reconstitue le titre lettre par lettre.'**
  String get instructionsIntro;

  /// No description provided for @instructionsColorsHeader.
  ///
  /// In fr, this message translates to:
  /// **'SIGNIFICATION DES COULEURS'**
  String get instructionsColorsHeader;

  /// No description provided for @instrColorGreen.
  ///
  /// In fr, this message translates to:
  /// **'Vert'**
  String get instrColorGreen;

  /// No description provided for @instrColorRed.
  ///
  /// In fr, this message translates to:
  /// **'Rouge'**
  String get instrColorRed;

  /// No description provided for @instrColorBlue.
  ///
  /// In fr, this message translates to:
  /// **'Bleu'**
  String get instrColorBlue;

  /// No description provided for @instrColorOrange.
  ///
  /// In fr, this message translates to:
  /// **'Orange'**
  String get instrColorOrange;

  /// No description provided for @instrColorViolet.
  ///
  /// In fr, this message translates to:
  /// **'Violet'**
  String get instrColorViolet;

  /// No description provided for @instructionsLegendGreen.
  ///
  /// In fr, this message translates to:
  /// **'Le vrai nom du personnage dans ce film.'**
  String get instructionsLegendGreen;

  /// No description provided for @instructionsLegendRed.
  ///
  /// In fr, this message translates to:
  /// **'Un personnage d\'un AUTRE film joué par le même acteur — un piège.'**
  String get instructionsLegendRed;

  /// No description provided for @instructionsLegendBlue.
  ///
  /// In fr, this message translates to:
  /// **'Le nom du véritable acteur.'**
  String get instructionsLegendBlue;

  /// No description provided for @instructionsLegendOrange.
  ///
  /// In fr, this message translates to:
  /// **'Un AUTRE acteur ayant joué le même rôle ailleurs — ne peut pas être révélé directement, il faut d\'abord le faire passer en rouge avec un Joker Rouge.'**
  String get instructionsLegendOrange;

  /// No description provided for @instructionsLegendViolet.
  ///
  /// In fr, this message translates to:
  /// **'Un lien de parenté ou de proximité avec l\'acteur ou le personnage.'**
  String get instructionsLegendViolet;

  /// No description provided for @instructionsJokersHeader.
  ///
  /// In fr, this message translates to:
  /// **'LES JOKERS'**
  String get instructionsJokersHeader;

  /// No description provided for @instructionsMinorHeader.
  ///
  /// In fr, this message translates to:
  /// **'Mineurs'**
  String get instructionsMinorHeader;

  /// No description provided for @instructionsMajorHeader.
  ///
  /// In fr, this message translates to:
  /// **'Majeurs'**
  String get instructionsMajorHeader;

  /// No description provided for @instructionsSpecialHeader.
  ///
  /// In fr, this message translates to:
  /// **'Spécial'**
  String get instructionsSpecialHeader;

  /// No description provided for @instrJokerRevealLabel.
  ///
  /// In fr, this message translates to:
  /// **'Révéler'**
  String get instrJokerRevealLabel;

  /// No description provided for @instrJokerRevealDesc.
  ///
  /// In fr, this message translates to:
  /// **'Révèle une lettre au hasard dans la grille de réponse.'**
  String get instrJokerRevealDesc;

  /// No description provided for @instrJokerEliminateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Éliminer'**
  String get instrJokerEliminateLabel;

  /// No description provided for @instrJokerEliminateDesc.
  ///
  /// In fr, this message translates to:
  /// **'Retire 3 lettres leurres (fausses) de la réserve de lettres.'**
  String get instrJokerEliminateDesc;

  /// No description provided for @instrJokerCharacterLabel.
  ///
  /// In fr, this message translates to:
  /// **'Personnage'**
  String get instrJokerCharacterLabel;

  /// No description provided for @instrJokerCharacterDesc.
  ///
  /// In fr, this message translates to:
  /// **'Affiche le vrai nom du personnage à la place d\'un nom masqué.'**
  String get instrJokerCharacterDesc;

  /// No description provided for @instrJokerActorLabel.
  ///
  /// In fr, this message translates to:
  /// **'Acteur'**
  String get instrJokerActorLabel;

  /// No description provided for @instrJokerActorDesc.
  ///
  /// In fr, this message translates to:
  /// **'Affiche le nom du véritable acteur à la place d\'un nom masqué.'**
  String get instrJokerActorDesc;

  /// No description provided for @instrJokerHintLabel.
  ///
  /// In fr, this message translates to:
  /// **'Indice'**
  String get instrJokerHintLabel;

  /// No description provided for @instrJokerHintDesc.
  ///
  /// In fr, this message translates to:
  /// **'Révèle un indice supplémentaire sur le film, affiché sous le pitch.'**
  String get instrJokerHintDesc;

  /// No description provided for @instrJokerRevealWordLabel.
  ///
  /// In fr, this message translates to:
  /// **'Révéler un mot'**
  String get instrJokerRevealWordLabel;

  /// No description provided for @instrJokerRevealWordDesc.
  ///
  /// In fr, this message translates to:
  /// **'Révèle un mot entier de la réponse, au plus 40 % des lettres à trouver (sinon le plus court). Si le titre n\'a qu\'un seul mot, il n\'en dévoile qu\'environ un tiers des lettres.'**
  String get instrJokerRevealWordDesc;

  /// No description provided for @instrJokerRedLabel.
  ///
  /// In fr, this message translates to:
  /// **'Personnage (rouge)'**
  String get instrJokerRedLabel;

  /// No description provided for @instrJokerRedDesc.
  ///
  /// In fr, this message translates to:
  /// **'Fait passer un nom orange en rouge (les jokers Acteur/Personnage prennent ensuite le relais normalement). N\'apparaît que sur les énigmes avec un nom orange. S\'obtient de 3 façons : une pub garantie (une fois par niveau concerné), le top 10% mondial de L\'énigme de la semaine, ou la boutique.'**
  String get instrJokerRedDesc;

  /// No description provided for @instrJokerSkipLabel.
  ///
  /// In fr, this message translates to:
  /// **'Passer définitivement'**
  String get instrJokerSkipLabel;

  /// No description provided for @instrJokerSkipDesc.
  ///
  /// In fr, this message translates to:
  /// **'Résout le niveau en cours et révèle sa réponse. S\'obtient en boutique.'**
  String get instrJokerSkipDesc;

  /// No description provided for @instructionsTabJokers.
  ///
  /// In fr, this message translates to:
  /// **'Jokers'**
  String get instructionsTabJokers;

  /// No description provided for @instructionsTabModes.
  ///
  /// In fr, this message translates to:
  /// **'Modes de jeu'**
  String get instructionsTabModes;

  /// No description provided for @instructionsEarnHeader.
  ///
  /// In fr, this message translates to:
  /// **'OBTENIR DES JOKERS'**
  String get instructionsEarnHeader;

  /// No description provided for @instrEarnAd.
  ///
  /// In fr, this message translates to:
  /// **'« Gagner un joker » : une pub = un joker au hasard, mineur le plus souvent. Un joker que tu possèdes déjà en 5 exemplaires ou plus sort deux fois moins souvent.'**
  String get instrEarnAd;

  /// No description provided for @instrEarnLevels.
  ///
  /// In fr, this message translates to:
  /// **'Jeu principal : un joker mineur au niveau 5 de chaque monde, puis un mineur et un majeur à la fin du monde.'**
  String get instrEarnLevels;

  /// No description provided for @instrEarnModes.
  ///
  /// In fr, this message translates to:
  /// **'L\'énigme de la semaine (plus tu trouves tôt, plus tu gagnes) et le Défi du jour (sans faute et chrono rapide) en rapportent aussi.'**
  String get instrEarnModes;

  /// No description provided for @instrEarnShop.
  ///
  /// In fr, this message translates to:
  /// **'La boutique propose des packs de jokers.'**
  String get instrEarnShop;

  /// No description provided for @instrEarnEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Un joker à 0 reste affiché, éteint, jusqu\'à ce que tu en regagnes un.'**
  String get instrEarnEmpty;

  /// No description provided for @instrModeMainTitle.
  ///
  /// In fr, this message translates to:
  /// **'🎬 Jeu principal'**
  String get instrModeMainTitle;

  /// No description provided for @instrModeMainDesc.
  ///
  /// In fr, this message translates to:
  /// **'Retrouve le film à partir de son pitch, où les personnages sont désignés par des noms de couleur. Reconstitue le titre avec les lettres proposées. Chaque monde compte 10 niveaux, de Facile à Extrême ; un niveau peut être gardé pour plus tard.'**
  String get instrModeMainDesc;

  /// No description provided for @instrModeEnigmeTitle.
  ///
  /// In fr, this message translates to:
  /// **'🧩 L\'énigme de la semaine'**
  String get instrModeEnigmeTitle;

  /// No description provided for @instrModeEnigmeDesc.
  ///
  /// In fr, this message translates to:
  /// **'Une énigme par semaine, la même pour tous. Le texte se dévoile d\'une lettre par heure : devine le sujet (film, acteur ou personnage) le plus tôt possible, avec une tentative gratuite par jour. Les jokers sont remis la semaine suivante, à ta première visite : plus tu as trouvé tôt, plus ils sont nombreux, et le top 10 % mondial gagne un joker rouge.'**
  String get instrModeEnigmeDesc;

  /// No description provided for @instrModeDefiTitle.
  ///
  /// In fr, this message translates to:
  /// **'🎯 Défi du jour'**
  String get instrModeDefiTitle;

  /// No description provided for @instrModeDefiDesc.
  ///
  /// In fr, this message translates to:
  /// **'Un thème par jour (un « commun ») et toutes ses réponses affichées. Pour chaque indice, touche la bonne réponse le plus vite possible : chaque erreur ajoute 5 secondes. Un sans-faute et un chrono rapide rapportent des jokers.'**
  String get instrModeDefiDesc;

  /// No description provided for @instrModeMpTitle.
  ///
  /// In fr, this message translates to:
  /// **'⚔️ Multijoueur'**
  String get instrModeMpTitle;

  /// No description provided for @instrModeMpDesc.
  ///
  /// In fr, this message translates to:
  /// **'Affronte un adversaire de ton niveau en 3 manches : le premier à trouver la réponse marque le point. Ton classement Elo évolue à chaque match ; 5 parties par jour.'**
  String get instrModeMpDesc;

  /// No description provided for @instrModePartyTitle.
  ///
  /// In fr, this message translates to:
  /// **'🎉 Mode Soirée'**
  String get instrModePartyTitle;

  /// No description provided for @instrModePartyDesc.
  ///
  /// In fr, this message translates to:
  /// **'Un jeu de plateau ciné à plusieurs, entre amis ou en famille : chacun sur son téléphone (on rejoint la soirée avec un code), ou un seul téléphone posé sur la table. 3 manches et une finale, environ 25 minutes ; un maître du jeu valide les réponses. On y entre par l\'île de la Soirée, au sud de la carte.'**
  String get instrModePartyDesc;

  /// No description provided for @streakCalendarTitle.
  ///
  /// In fr, this message translates to:
  /// **'📅 CALENDRIER DE SÉRIE'**
  String get streakCalendarTitle;

  /// No description provided for @streakCalendarSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'{streak} jour(s) d\'affilée — jour {jour} sur {total}'**
  String streakCalendarSubtitle(int streak, int jour, int total);

  /// No description provided for @streakCalendarEventLine.
  ///
  /// In fr, this message translates to:
  /// **'{emoji} Jour {day} — {label} ({date}) : bonus supplémentaire !'**
  String streakCalendarEventLine(
      String emoji, int day, String label, String date);

  /// No description provided for @streakLegendMinor.
  ///
  /// In fr, this message translates to:
  /// **'Bonus mineur — 1 joker Indice'**
  String get streakLegendMinor;

  /// No description provided for @streakLegendMajor.
  ///
  /// In fr, this message translates to:
  /// **'Bonus majeur — jours {days}'**
  String streakLegendMajor(String days);

  /// No description provided for @streakLegendCycle.
  ///
  /// In fr, this message translates to:
  /// **'Cycle complet — jour {n}, bonus majeur ×3'**
  String streakLegendCycle(int n);

  /// No description provided for @streakLegendEvent.
  ///
  /// In fr, this message translates to:
  /// **'Grand événement du cinéma — bonus en plus de celui du jour'**
  String get streakLegendEvent;

  /// No description provided for @mpTitle.
  ///
  /// In fr, this message translates to:
  /// **'MULTIJOUEUR'**
  String get mpTitle;

  /// No description provided for @mpAdMatchEarned.
  ///
  /// In fr, this message translates to:
  /// **'+1 partie pour aujourd\'hui !'**
  String get mpAdMatchEarned;

  /// No description provided for @mpHistoryLastMatches.
  ///
  /// In fr, this message translates to:
  /// **'Les {n} derniers matchs.'**
  String mpHistoryLastMatches(int n);

  /// No description provided for @mpNoMatchYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun match joué pour l\'instant.'**
  String get mpNoMatchYet;

  /// No description provided for @mpRule1.
  ///
  /// In fr, this message translates to:
  /// **'Match au meilleur des 3 manches (victoire dès 2 points), 45 à 75 secondes par manche selon la longueur de la réponse.'**
  String get mpRule1;

  /// No description provided for @mpRule2.
  ///
  /// In fr, this message translates to:
  /// **'L\'indice se révèle lettre par lettre, toutes les lettres visibles pile à 35 secondes.'**
  String get mpRule2;

  /// No description provided for @mpRule3.
  ///
  /// In fr, this message translates to:
  /// **'Le premier des deux à trouver la bonne réponse gagne la manche. Si personne ne trouve à temps, vous gagnez tous les deux le point.'**
  String get mpRule3;

  /// No description provided for @mpRule4.
  ///
  /// In fr, this message translates to:
  /// **'Un match peut donc finir nul (2-2 en seulement 2 manches).'**
  String get mpRule4;

  /// No description provided for @mpRule5.
  ///
  /// In fr, this message translates to:
  /// **'Ton classement Elo évolue à la fin de chaque match.'**
  String get mpRule5;

  /// No description provided for @mpRule6.
  ///
  /// In fr, this message translates to:
  /// **'5 parties par jour, se réinitialise à 0h00 GMT.'**
  String get mpRule6;

  /// No description provided for @mpYourRank.
  ///
  /// In fr, this message translates to:
  /// **'Votre rang'**
  String get mpYourRank;

  /// No description provided for @mpTopPercent.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes dans le top {pct} % mondial'**
  String mpTopPercent(String pct);

  /// No description provided for @mpChallengePlayer.
  ///
  /// In fr, this message translates to:
  /// **'⚔️ AFFRONTER UN JOUEUR'**
  String get mpChallengePlayer;

  /// No description provided for @mpWatchAdForMatch.
  ///
  /// In fr, this message translates to:
  /// **'🎬 Regarder une pub pour +1 partie ({watched}/{max})'**
  String mpWatchAdForMatch(int watched, int max);

  /// No description provided for @mpComeBackTomorrow.
  ///
  /// In fr, this message translates to:
  /// **'Reviens demain pour de nouvelles parties !'**
  String get mpComeBackTomorrow;

  /// No description provided for @mpMatchesLeft.
  ///
  /// In fr, this message translates to:
  /// **'{n} partie(s) restante(s) aujourd\'hui'**
  String mpMatchesLeft(int n);

  /// No description provided for @mpQuotaReached.
  ///
  /// In fr, this message translates to:
  /// **'Quota du jour atteint'**
  String get mpQuotaReached;

  /// No description provided for @mpHistoryButton.
  ///
  /// In fr, this message translates to:
  /// **'📜 HISTORIQUE'**
  String get mpHistoryButton;

  /// No description provided for @mpWin.
  ///
  /// In fr, this message translates to:
  /// **'Victoire'**
  String get mpWin;

  /// No description provided for @mpLoss.
  ///
  /// In fr, this message translates to:
  /// **'Défaite'**
  String get mpLoss;

  /// No description provided for @mpDraw.
  ///
  /// In fr, this message translates to:
  /// **'Nul'**
  String get mpDraw;

  /// No description provided for @mpRoundLabel.
  ///
  /// In fr, this message translates to:
  /// **'MANCHE'**
  String get mpRoundLabel;

  /// No description provided for @mpTimeLabel.
  ///
  /// In fr, this message translates to:
  /// **'TEMPS'**
  String get mpTimeLabel;

  /// No description provided for @mpYou.
  ///
  /// In fr, this message translates to:
  /// **'Vous'**
  String get mpYou;

  /// No description provided for @mpOpponentFallback.
  ///
  /// In fr, this message translates to:
  /// **'Adversaire'**
  String get mpOpponentFallback;

  /// No description provided for @mpRoundsWon.
  ///
  /// In fr, this message translates to:
  /// **'🏅 {n} manche(s)'**
  String mpRoundsWon(int n);

  /// No description provided for @mpRoundWon.
  ///
  /// In fr, this message translates to:
  /// **'🎉 Manche gagnée !'**
  String get mpRoundWon;

  /// No description provided for @mpRoundLost.
  ///
  /// In fr, this message translates to:
  /// **'😔 Ton adversaire a trouvé le premier.'**
  String get mpRoundLost;

  /// No description provided for @mpRoundTie.
  ///
  /// In fr, this message translates to:
  /// **'🤝 Personne n\'a trouvé — vous gagnez tous les deux le point.'**
  String get mpRoundTie;

  /// No description provided for @mpMatchWin.
  ///
  /// In fr, this message translates to:
  /// **'🏆 VICTOIRE'**
  String get mpMatchWin;

  /// No description provided for @mpMatchLoss.
  ///
  /// In fr, this message translates to:
  /// **'😔 DÉFAITE'**
  String get mpMatchLoss;

  /// No description provided for @mpMatchDraw.
  ///
  /// In fr, this message translates to:
  /// **'🤝 MATCH NUL'**
  String get mpMatchDraw;

  /// No description provided for @mpNewTitle.
  ///
  /// In fr, this message translates to:
  /// **'✨ Nouveau titre !'**
  String get mpNewTitle;

  /// No description provided for @mpReplay.
  ///
  /// In fr, this message translates to:
  /// **'REJOUER'**
  String get mpReplay;

  /// No description provided for @mpQuotaReachedFull.
  ///
  /// In fr, this message translates to:
  /// **'Quota du jour atteint — reviens demain !'**
  String get mpQuotaReachedFull;

  /// No description provided for @shopTitle.
  ///
  /// In fr, this message translates to:
  /// **'BOUTIQUE'**
  String get shopTitle;

  /// No description provided for @shopUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Boutique indisponible pour le moment.'**
  String get shopUnavailable;

  /// No description provided for @shopRestore.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer mes achats'**
  String get shopRestore;

  /// No description provided for @shopRestoreDone.
  ///
  /// In fr, this message translates to:
  /// **'Vérification lancée : si tu avais acheté le retrait des pubs, il est rétabli.'**
  String get shopRestoreDone;

  /// No description provided for @shopCompareAtNote.
  ///
  /// In fr, this message translates to:
  /// **'au lieu de {price} à l\'unité'**
  String shopCompareAtNote(String price);

  /// No description provided for @shareButton.
  ///
  /// In fr, this message translates to:
  /// **'Partager'**
  String get shareButton;

  /// No description provided for @shareAskFriend.
  ///
  /// In fr, this message translates to:
  /// **'Demander à un ami'**
  String get shareAskFriend;

  /// No description provided for @shareInviteFriends.
  ///
  /// In fr, this message translates to:
  /// **'📣 Inviter des amis'**
  String get shareInviteFriends;

  /// No description provided for @shareLevelText.
  ///
  /// In fr, this message translates to:
  /// **'🎬 Plot Twist(ed) · Monde {world}-{level}\n{grid}{details}\nTu fais mieux ? 👉 {link}'**
  String shareLevelText(
      int world, int level, String grid, String details, String link);

  /// No description provided for @shareDefiText.
  ///
  /// In fr, this message translates to:
  /// **'🎯 Plot Twist(ed) · Défi du jour : {theme}\n{grid}⏱️ {time}{penalty}\nTu fais mieux ? 👉 {link}'**
  String shareDefiText(
      String theme, String grid, String time, String penalty, String link);

  /// No description provided for @shareEnigmeText.
  ///
  /// In fr, this message translates to:
  /// **'🕵️ Plot Twist(ed) · Énigme de la semaine #{number}\n{bar}\nTrouvée le jour {day}/7 en {time}\nÀ ton tour ! 👉 {link}'**
  String shareEnigmeText(
      int number, String bar, int day, String time, String link);

  /// No description provided for @shareEventText.
  ///
  /// In fr, this message translates to:
  /// **'🎃 Plot Twist(ed) · Halloween {number}/30\n{grid}{details}\nÀ ton tour 👉 {link}'**
  String shareEventText(int number, String grid, String details, String link);

  /// No description provided for @shareNoJoker.
  ///
  /// In fr, this message translates to:
  /// **'0 joker 💪'**
  String get shareNoJoker;

  /// No description provided for @shareSkipped.
  ///
  /// In fr, this message translates to:
  /// **'⏭️ passé avec un joker'**
  String get shareSkipped;

  /// No description provided for @sharePenalty.
  ///
  /// In fr, this message translates to:
  /// **' (dont {seconds} s de pénalité)'**
  String sharePenalty(int seconds);

  /// No description provided for @shareDuelWinText.
  ///
  /// In fr, this message translates to:
  /// **'⚔️ Victoire {score} en duel sur Plot Twist(ed) ! Viens m\'affronter 👉 {link}'**
  String shareDuelWinText(String score, String link);

  /// No description provided for @shareDuelLossText.
  ///
  /// In fr, this message translates to:
  /// **'⚔️ Défaite {score} en duel sur Plot Twist(ed)… Qui me venge ? 👉 {link}'**
  String shareDuelLossText(String score, String link);

  /// No description provided for @shareDuelDrawText.
  ///
  /// In fr, this message translates to:
  /// **'⚔️ Match nul {score} en duel sur Plot Twist(ed) ! À ton tour 👉 {link}'**
  String shareDuelDrawText(String score, String link);

  /// No description provided for @shareAskFriendText.
  ///
  /// In fr, this message translates to:
  /// **'🆘 Aide-moi à trouver ce film !\n\n{pitch}\n\n🔤 {mask}\n\nAttention, les noms en couleur sont piégés 😉 Joue toi aussi à Plot Twist(ed) 👉 {link}'**
  String shareAskFriendText(String pitch, String mask, String link);

  /// No description provided for @shareAskFriendEnigmeText.
  ///
  /// In fr, this message translates to:
  /// **'🆘 Aide-moi à résoudre l\'énigme de la semaine !\n\n🧩 {category}\n{text}\n\n🔤 {mask}\n\nJoue toi aussi à Plot Twist(ed) 👉 {link}'**
  String shareAskFriendEnigmeText(
      String category, String text, String mask, String link);

  /// No description provided for @shareInviteText.
  ///
  /// In fr, this message translates to:
  /// **'Je joue à Plot Twist(ed), le quiz ciné où les noms mentent 🎬 Un pitch de film, des noms piégés, un titre à retrouver. C\'est gratuit 👉 {link}'**
  String shareInviteText(String link);

  /// No description provided for @nameInfoGreen.
  ///
  /// In fr, this message translates to:
  /// **'Vert : le vrai nom du personnage'**
  String get nameInfoGreen;

  /// No description provided for @nameInfoRed.
  ///
  /// In fr, this message translates to:
  /// **'Rouge : un autre rôle du même acteur (piège)'**
  String get nameInfoRed;

  /// No description provided for @nameInfoBlue.
  ///
  /// In fr, this message translates to:
  /// **'Bleu : le nom de l\'acteur'**
  String get nameInfoBlue;

  /// No description provided for @nameInfoOrange.
  ///
  /// In fr, this message translates to:
  /// **'Orange : un autre acteur ayant joué ce rôle'**
  String get nameInfoOrange;

  /// No description provided for @nameInfoViolet.
  ///
  /// In fr, this message translates to:
  /// **'Violet : un proche de l\'acteur ou du personnage'**
  String get nameInfoViolet;

  /// No description provided for @wheelHomeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Bobine du jour'**
  String get wheelHomeLabel;

  /// No description provided for @wheelTitle.
  ///
  /// In fr, this message translates to:
  /// **'LA BOBINE DU JOUR'**
  String get wheelTitle;

  /// No description provided for @wheelSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Un tour gratuit chaque jour : tente ta chance !'**
  String get wheelSubtitle;

  /// No description provided for @wheelSpin.
  ///
  /// In fr, this message translates to:
  /// **'FAIRE TOURNER'**
  String get wheelSpin;

  /// No description provided for @wheelRespin.
  ///
  /// In fr, this message translates to:
  /// **'RELANCER LA ROUE'**
  String get wheelRespin;

  /// No description provided for @wheelComeBack.
  ///
  /// In fr, this message translates to:
  /// **'Reviens demain pour un nouveau tour gratuit !'**
  String get wheelComeBack;

  /// No description provided for @wheelYouWin.
  ///
  /// In fr, this message translates to:
  /// **'TU GAGNES'**
  String get wheelYouWin;

  /// No description provided for @wheelOdds.
  ///
  /// In fr, this message translates to:
  /// **'Chances : chaque joker mineur 15 %, chaque majeur 10 %, les 3 mineurs 15 %, les 3 majeurs 10 %.'**
  String get wheelOdds;

  /// No description provided for @homeHalloweenEvent.
  ///
  /// In fr, this message translates to:
  /// **'🎃 EVENT HALLOWEEN'**
  String get homeHalloweenEvent;

  /// No description provided for @evtTitle.
  ///
  /// In fr, this message translates to:
  /// **'L\'EVENT HALLOWEEN'**
  String get evtTitle;

  /// No description provided for @evtIntroTitle.
  ///
  /// In fr, this message translates to:
  /// **'ET SI LES MÉCHANTS AVAIENT RAISON ?'**
  String get evtIntroTitle;

  /// No description provided for @evtIntro.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi personne ne cherche jamais à comprendre les méchants ? Pour Halloween, ils racontent enfin leur version de l\'histoire. Après tout, ce n\'est pas si mal d\'être méchant…'**
  String get evtIntro;

  /// No description provided for @evtIntro2.
  ///
  /// In fr, this message translates to:
  /// **'30 films d\'horreur et d\'Halloween racontés par leur méchant : à toi de les retrouver !'**
  String get evtIntro2;

  /// No description provided for @evtRules.
  ///
  /// In fr, this message translates to:
  /// **'10 pitchs ouverts le premier jour, puis 2 de plus chaque jour. Jokers : Révéler, Éliminer et Révéler un mot. Un joker offert tous les 5 pitchs trouvés.'**
  String get evtRules;

  /// No description provided for @evtUntil.
  ///
  /// In fr, this message translates to:
  /// **'Jusqu\'au 8 novembre'**
  String get evtUntil;

  /// No description provided for @evtProgress.
  ///
  /// In fr, this message translates to:
  /// **'{found}/{total} pitchs trouvés'**
  String evtProgress(int found, int total);

  /// No description provided for @evtPlay.
  ///
  /// In fr, this message translates to:
  /// **'JOUER'**
  String get evtPlay;

  /// No description provided for @evtPitchNumber.
  ///
  /// In fr, this message translates to:
  /// **'PITCH {n}/{total}'**
  String evtPitchNumber(int n, int total);

  /// No description provided for @evtComeBack.
  ///
  /// In fr, this message translates to:
  /// **'Tu as trouvé tous les pitchs du jour ! Reviens demain pour la suite de l\'event.'**
  String get evtComeBack;

  /// No description provided for @evtAllDone.
  ///
  /// In fr, this message translates to:
  /// **'Bravo, tu as trouvé les 30 pitchs de l\'event !'**
  String get evtAllDone;

  /// No description provided for @evtOver.
  ///
  /// In fr, this message translates to:
  /// **'L\'event Halloween est terminé. Merci d\'avoir joué !'**
  String get evtOver;

  /// No description provided for @evtSkipLast.
  ///
  /// In fr, this message translates to:
  /// **'C\'est le seul pitch disponible pour l\'instant : impossible de le passer.'**
  String get evtSkipLast;

  /// No description provided for @evtSkinsTitle.
  ///
  /// In fr, this message translates to:
  /// **'AVATARS À GAGNER'**
  String get evtSkinsTitle;

  /// No description provided for @evtSkinPumpkin.
  ///
  /// In fr, this message translates to:
  /// **'Tête de citrouille : trouve ton premier pitch'**
  String get evtSkinPumpkin;

  /// No description provided for @evtSkinFire.
  ///
  /// In fr, this message translates to:
  /// **'Citrouille en feu : trouve les 30 pitchs'**
  String get evtSkinFire;

  /// No description provided for @evtWellDone.
  ///
  /// In fr, this message translates to:
  /// **'BIEN JOUÉ !'**
  String get evtWellDone;

  /// No description provided for @evtSolvedTitle.
  ///
  /// In fr, this message translates to:
  /// **'C\'ÉTAIT…'**
  String get evtSolvedTitle;

  /// No description provided for @evtRewardJoker.
  ///
  /// In fr, this message translates to:
  /// **'+1 joker {joker}'**
  String evtRewardJoker(String joker);

  /// No description provided for @evtAvatarUnlocked.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel avatar débloqué : Tête de citrouille !'**
  String get evtAvatarUnlocked;

  /// No description provided for @evtFinalReward.
  ///
  /// In fr, this message translates to:
  /// **'Les 30 pitchs ! Bonus : 1 joker de chaque + 1 joker rouge, et l\'avatar Citrouille en feu !'**
  String get evtFinalReward;

  /// No description provided for @evtNext.
  ///
  /// In fr, this message translates to:
  /// **'PITCH SUIVANT'**
  String get evtNext;

  /// No description provided for @evtBackToEvent.
  ///
  /// In fr, this message translates to:
  /// **'RETOUR À L\'EVENT'**
  String get evtBackToEvent;

  /// No description provided for @avatarEventLocked.
  ///
  /// In fr, this message translates to:
  /// **'Avatars des events'**
  String get avatarEventLocked;

  /// No description provided for @homeAdventEvent.
  ///
  /// In fr, this message translates to:
  /// **'🎄 CALENDRIER DE L\'AVENT'**
  String get homeAdventEvent;

  /// No description provided for @advTitle.
  ///
  /// In fr, this message translates to:
  /// **'CALENDRIER DE L\'AVENT'**
  String get advTitle;

  /// No description provided for @advUntil.
  ///
  /// In fr, this message translates to:
  /// **'Du 1er au 25 décembre · rattrapage jusqu\'au 3 janvier'**
  String get advUntil;

  /// No description provided for @advIntroTitle.
  ///
  /// In fr, this message translates to:
  /// **'LE PÈRE NOËL FAIT SON CINÉMA'**
  String get advIntroTitle;

  /// No description provided for @advIntro.
  ///
  /// In fr, this message translates to:
  /// **'Cette année, c\'est le Père Noël qui raconte ! Chaque jour de décembre, il te parle à sa façon d\'un film de Noël : sa tournée, ses lutins, sa liste des enfants sages… À toi de trouver le bon titre, sans tomber dans les pièges !'**
  String get advIntro;

  /// No description provided for @advIntro2.
  ///
  /// In fr, this message translates to:
  /// **'24 films de Noël, plus une case bonus le 25 : une case à ouvrir chaque jour !'**
  String get advIntro2;

  /// No description provided for @advRules.
  ///
  /// In fr, this message translates to:
  /// **'Une case s\'ouvre chaque jour à minuit : 4 titres, un seul est le bon, les 3 autres sont des pièges. Trouvée le jour même, elle rapporte 1 joker. Une case manquée se rattrape jusqu\'au 3 janvier, sans le joker. Joker : Retirer un piège (il utilise un joker Révéler).'**
  String get advRules;

  /// No description provided for @advSkinHat.
  ///
  /// In fr, this message translates to:
  /// **'Bonnet de Noël : trouve ta première case'**
  String get advSkinHat;

  /// No description provided for @advSkinFinal.
  ///
  /// In fr, this message translates to:
  /// **'Bonnet sous la neige : trouve les 25 cases'**
  String get advSkinFinal;

  /// No description provided for @advProgress.
  ///
  /// In fr, this message translates to:
  /// **'{found}/{total} cases trouvées'**
  String advProgress(int found, int total);

  /// No description provided for @advToday.
  ///
  /// In fr, this message translates to:
  /// **'AUJOURD\'HUI'**
  String get advToday;

  /// No description provided for @advCaseNumber.
  ///
  /// In fr, this message translates to:
  /// **'CASE {day}'**
  String advCaseNumber(int day);

  /// No description provided for @advCaseBonus.
  ///
  /// In fr, this message translates to:
  /// **'CASE BONUS'**
  String get advCaseBonus;

  /// No description provided for @advCaseLocked.
  ///
  /// In fr, this message translates to:
  /// **'Patience ! Cette case s\'ouvre le {day} décembre.'**
  String advCaseLocked(int day);

  /// No description provided for @advPlayDay.
  ///
  /// In fr, this message translates to:
  /// **'JOUER LA CASE {day}'**
  String advPlayDay(int day);

  /// No description provided for @advSantaSays.
  ///
  /// In fr, this message translates to:
  /// **'🎅 LE PÈRE NOËL RACONTE'**
  String get advSantaSays;

  /// No description provided for @advPickTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quel est ce film ? 3 réponses sur 4 sont des pièges !'**
  String get advPickTitle;

  /// No description provided for @advTrap.
  ///
  /// In fr, this message translates to:
  /// **'Piège !'**
  String get advTrap;

  /// No description provided for @advRemoveTrap.
  ///
  /// In fr, this message translates to:
  /// **'RETIRER UN PIÈGE'**
  String get advRemoveTrap;

  /// No description provided for @advOnTimeHint.
  ///
  /// In fr, this message translates to:
  /// **'Trouve-la aujourd\'hui : +1 joker !'**
  String get advOnTimeHint;

  /// No description provided for @advLateHint.
  ///
  /// In fr, this message translates to:
  /// **'Case rattrapée : le joker n\'est donné que le jour même.'**
  String get advLateHint;

  /// No description provided for @advAvatarUnlocked.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel avatar débloqué : Bonnet de Noël !'**
  String get advAvatarUnlocked;

  /// No description provided for @advFinalReward.
  ///
  /// In fr, this message translates to:
  /// **'Les 25 cases ! Gros lot : 5 jokers et l\'avatar Bonnet sous la neige !'**
  String get advFinalReward;

  /// No description provided for @advComeBack.
  ///
  /// In fr, this message translates to:
  /// **'Tu es à jour ! La prochaine case s\'ouvre demain.'**
  String get advComeBack;

  /// No description provided for @advAllDone.
  ///
  /// In fr, this message translates to:
  /// **'Bravo, tu as trouvé les 25 cases du calendrier ! Joyeux Noël !'**
  String get advAllDone;

  /// No description provided for @advNotYet.
  ///
  /// In fr, this message translates to:
  /// **'Le calendrier s\'ouvre le 1er décembre. À très vite !'**
  String get advNotYet;

  /// No description provided for @advOver.
  ///
  /// In fr, this message translates to:
  /// **'Le calendrier de l\'Avent est terminé. Merci d\'avoir joué, et bonne année !'**
  String get advOver;

  /// No description provided for @advNext.
  ///
  /// In fr, this message translates to:
  /// **'CASE SUIVANTE'**
  String get advNext;

  /// No description provided for @advBackToCalendar.
  ///
  /// In fr, this message translates to:
  /// **'RETOUR AU CALENDRIER'**
  String get advBackToCalendar;

  /// No description provided for @shareAdventText.
  ///
  /// In fr, this message translates to:
  /// **'🎄 Plot Twist(ed) · Calendrier de l\'Avent, case {day}\n{grid}{details}\nÀ ton tour 👉 {link}'**
  String shareAdventText(int day, String grid, String details, String link);

  /// No description provided for @lbHomeButton.
  ///
  /// In fr, this message translates to:
  /// **'Classement'**
  String get lbHomeButton;

  /// No description provided for @lbTitle.
  ///
  /// In fr, this message translates to:
  /// **'CLASSEMENT'**
  String get lbTitle;

  /// No description provided for @lbSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Les joueurs en français, classés par niveaux résolus'**
  String get lbSubtitle;

  /// No description provided for @lbTop.
  ///
  /// In fr, this message translates to:
  /// **'TOP 50'**
  String get lbTop;

  /// No description provided for @lbEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Personne pour l\'instant. Sois le premier !'**
  String get lbEmpty;

  /// No description provided for @lbLegend.
  ///
  /// In fr, this message translates to:
  /// **'À droite, l\'avancée : 16-3 veut dire 15 mondes finis et 3 niveaux du suivant.'**
  String get lbLegend;

  /// No description provided for @lbOffline.
  ///
  /// In fr, this message translates to:
  /// **'Classement indisponible pour le moment. Vérifie ta connexion.'**
  String get lbOffline;

  /// No description provided for @lbRetry.
  ///
  /// In fr, this message translates to:
  /// **'RÉESSAYER'**
  String get lbRetry;

  /// No description provided for @lbYourPlace.
  ///
  /// In fr, this message translates to:
  /// **'TA PLACE'**
  String get lbYourPlace;

  /// No description provided for @lbRankOf.
  ///
  /// In fr, this message translates to:
  /// **'{rank, plural, =1{1er sur {total}} other{{rank}e sur {total}}}'**
  String lbRankOf(int rank, int total);

  /// No description provided for @lbYou.
  ///
  /// In fr, this message translates to:
  /// **'Toi'**
  String get lbYou;

  /// No description provided for @lbNotJoined.
  ///
  /// In fr, this message translates to:
  /// **'Tu n\'apparais pas dans le classement : cette place, toi seul la vois.'**
  String get lbNotJoined;

  /// No description provided for @lbNoScore.
  ///
  /// In fr, this message translates to:
  /// **'Résous ton premier niveau pour entrer dans le classement.'**
  String get lbNoScore;

  /// No description provided for @lbWaitingFirstLevel.
  ///
  /// In fr, this message translates to:
  /// **'Tu apparaîtras dès ton premier niveau résolu.'**
  String get lbWaitingFirstLevel;

  /// No description provided for @lbJoinButton.
  ///
  /// In fr, this message translates to:
  /// **'APPARAÎTRE DANS LE CLASSEMENT'**
  String get lbJoinButton;

  /// No description provided for @lbChangeName.
  ///
  /// In fr, this message translates to:
  /// **'Changer de pseudo'**
  String get lbChangeName;

  /// No description provided for @lbLeave.
  ///
  /// In fr, this message translates to:
  /// **'Me retirer'**
  String get lbLeave;

  /// No description provided for @lbJoinTitle.
  ///
  /// In fr, this message translates to:
  /// **'APPARAÎTRE DANS LE CLASSEMENT ?'**
  String get lbJoinTitle;

  /// No description provided for @lbJoinText.
  ///
  /// In fr, this message translates to:
  /// **'Ton pseudo et ton avancée seront visibles par tous les joueurs.\nC\'est facultatif, et tu peux te retirer quand tu veux.'**
  String get lbJoinText;

  /// No description provided for @lbRenameTitle.
  ///
  /// In fr, this message translates to:
  /// **'TON PSEUDO'**
  String get lbRenameTitle;

  /// No description provided for @lbJoinConfirm.
  ///
  /// In fr, this message translates to:
  /// **'APPARAÎTRE'**
  String get lbJoinConfirm;

  /// No description provided for @lbSave.
  ///
  /// In fr, this message translates to:
  /// **'ENREGISTRER'**
  String get lbSave;

  /// No description provided for @lbNotNow.
  ///
  /// In fr, this message translates to:
  /// **'Pas maintenant'**
  String get lbNotNow;

  /// No description provided for @lbPseudoEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Choisis un pseudo.'**
  String get lbPseudoEmpty;

  /// No description provided for @lbPseudoRefused.
  ///
  /// In fr, this message translates to:
  /// **'Ce pseudo n\'est pas accepté. Choisis-en un autre (pas d\'insulte, de lien ni de numéro).'**
  String get lbPseudoRefused;

  /// No description provided for @lbFailed.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion. Réessaie dans un moment.'**
  String get lbFailed;

  /// No description provided for @lbJoined.
  ///
  /// In fr, this message translates to:
  /// **'C\'est fait : tu apparais dans le classement !'**
  String get lbJoined;

  /// No description provided for @lbLeaveTitle.
  ///
  /// In fr, this message translates to:
  /// **'TE RETIRER DU CLASSEMENT ?'**
  String get lbLeaveTitle;

  /// No description provided for @lbLeaveText.
  ///
  /// In fr, this message translates to:
  /// **'Ton pseudo et ton avancée seront effacés du classement. Ta partie, elle, ne change pas.'**
  String get lbLeaveText;

  /// No description provided for @lbLeaveConfirm.
  ///
  /// In fr, this message translates to:
  /// **'ME RETIRER'**
  String get lbLeaveConfirm;

  /// No description provided for @lbLeft.
  ///
  /// In fr, this message translates to:
  /// **'C\'est fait : tu n\'apparais plus dans le classement.'**
  String get lbLeft;

  /// No description provided for @lbSettingsLeave.
  ///
  /// In fr, this message translates to:
  /// **'Me retirer du classement'**
  String get lbSettingsLeave;

  /// Entrée du mode Soirée (jeu de plateau entre amis ou en famille) sur l'accueil
  ///
  /// In fr, this message translates to:
  /// **'🎉 MODE SOIRÉE'**
  String get homeParty;

  /// No description provided for @partyTitle.
  ///
  /// In fr, this message translates to:
  /// **'🎉 MODE SOIRÉE'**
  String get partyTitle;

  /// No description provided for @partyIntro.
  ///
  /// In fr, this message translates to:
  /// **'Un jeu de plateau ciné, entre amis ou en famille : chacun sur son téléphone, ou un seul téléphone posé entre les équipes. 3 manches et une finale, environ 25 minutes.'**
  String get partyIntro;

  /// No description provided for @partyAudience.
  ///
  /// In fr, this message translates to:
  /// **'POUR QUI ?'**
  String get partyAudience;

  /// No description provided for @partyModeFamily.
  ///
  /// In fr, this message translates to:
  /// **'👨‍👩‍👧 Famille'**
  String get partyModeFamily;

  /// No description provided for @partyModeFriends.
  ///
  /// In fr, this message translates to:
  /// **'🍿 Amis'**
  String get partyModeFriends;

  /// No description provided for @partyModeFamilyHelp.
  ///
  /// In fr, this message translates to:
  /// **'Plus de dessins animés et de films récents. Dans les manches 1 à 3, les noms des pitchs sont les vrais : le piège n\'arrive qu\'en finale.'**
  String get partyModeFamilyHelp;

  /// No description provided for @partyModeFriendsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les noms sont piégés dès la première manche, comme dans le jeu. Bonus si vous trouvez de quel film vient le nom rouge.'**
  String get partyModeFriendsHelp;

  /// No description provided for @partyPlayers.
  ///
  /// In fr, this message translates to:
  /// **'JOUEURS'**
  String get partyPlayers;

  /// No description provided for @partyTeams.
  ///
  /// In fr, this message translates to:
  /// **'ÉQUIPES'**
  String get partyTeams;

  /// Noms par défaut des 4 équipes (rouge, bleu, vert, jaune), séparés par |
  ///
  /// In fr, this message translates to:
  /// **'Les Rouges|Les Bleus|Les Verts|Les Jaunes'**
  String get partyTeamDefaultNames;

  /// No description provided for @partyTeamNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Nom de l\'équipe'**
  String get partyTeamNameHint;

  /// No description provided for @partyGm.
  ///
  /// In fr, this message translates to:
  /// **'MAÎTRE DU JEU'**
  String get partyGm;

  /// No description provided for @partyGmOddQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de joueurs impair : un joueur veut-il être maître du jeu ? Il n\'est dans aucune équipe, lit les questions et valide les réponses.'**
  String get partyGmOddQuestion;

  /// No description provided for @partyGmDedicated.
  ///
  /// In fr, this message translates to:
  /// **'Oui, un maître du jeu'**
  String get partyGmDedicated;

  /// No description provided for @partyGmRotating.
  ///
  /// In fr, this message translates to:
  /// **'Non, le rôle tourne'**
  String get partyGmRotating;

  /// No description provided for @partyGmRotatingHelp.
  ///
  /// In fr, this message translates to:
  /// **'Le rôle de maître du jeu tourne : à chaque question de la manche 2, un joueur d\'une autre équipe lit la question à voix haute.'**
  String get partyGmRotatingHelp;

  /// No description provided for @partyErrorPlayers.
  ///
  /// In fr, this message translates to:
  /// **'Il faut au moins {count} joueurs pour cette configuration.'**
  String partyErrorPlayers(int count);

  /// No description provided for @partyErrorTeamName.
  ///
  /// In fr, this message translates to:
  /// **'Chaque équipe a besoin d\'un nom.'**
  String get partyErrorTeamName;

  /// No description provided for @partyStart.
  ///
  /// In fr, this message translates to:
  /// **'LANCER LA SOIRÉE'**
  String get partyStart;

  /// No description provided for @partyNoAds.
  ///
  /// In fr, this message translates to:
  /// **''**
  String get partyNoAds;

  /// No description provided for @partyRoundLabel.
  ///
  /// In fr, this message translates to:
  /// **'MANCHE {n}'**
  String partyRoundLabel(int n);

  /// No description provided for @partyFinalLabel.
  ///
  /// In fr, this message translates to:
  /// **'FINALE'**
  String get partyFinalLabel;

  /// No description provided for @partyRound1Name.
  ///
  /// In fr, this message translates to:
  /// **'Le Pitch'**
  String get partyRound1Name;

  /// No description provided for @partyRound1Rules.
  ///
  /// In fr, this message translates to:
  /// **'Le pitch s\'affiche mot à mot. La première équipe qui buzze répond à voix haute. 3 points si elle buzze tôt, 2 au milieu, 1 à la fin. Mauvaise réponse : l\'équipe est bloquée et la main passe.'**
  String get partyRound1Rules;

  /// No description provided for @partyRound1Bonus.
  ///
  /// In fr, this message translates to:
  /// **'Bonus : +1 si l\'équipe donne aussi l\'origine du nom rouge (le film ou, si le nom est un titre de film, l\'acteur du rôle).'**
  String get partyRound1Bonus;

  /// No description provided for @partyRound2Name.
  ///
  /// In fr, this message translates to:
  /// **'Choix absurde'**
  String get partyRound2Name;

  /// No description provided for @partyRound2Rules.
  ///
  /// In fr, this message translates to:
  /// **'Chaque équipe reçoit une question à son tour. Le lecteur lit la question et les 4 réponses à voix haute ; l\'équipe interrogée choisit A, B, C ou D. 2 points par bonne réponse.'**
  String get partyRound2Rules;

  /// No description provided for @partyRound3Name.
  ///
  /// In fr, this message translates to:
  /// **'Ping-pong'**
  String get partyRound3Name;

  /// No description provided for @partyRound3Rules.
  ///
  /// In fr, this message translates to:
  /// **'Un thème. À son tour, chaque équipe a 10 secondes pour citer un film, sans répétition. Une équipe qui sèche sort du thème. Le point va à la dernière équipe qui a bien répondu : 3 points par thème.'**
  String get partyRound3Rules;

  /// No description provided for @partyFinalName.
  ///
  /// In fr, this message translates to:
  /// **'Double twist'**
  String get partyFinalName;

  /// No description provided for @partyFinalRules.
  ///
  /// In fr, this message translates to:
  /// **'Des pitchs piégés, plus durs. Trouvez le titre (5 points), puis qui se cache derrière le nom rouge : l\'acteur, ou le film d\'où vient ce nom (5 points).'**
  String get partyFinalRules;

  /// No description provided for @partyGo.
  ///
  /// In fr, this message translates to:
  /// **'C\'EST PARTI'**
  String get partyGo;

  /// No description provided for @partyQuestionOf.
  ///
  /// In fr, this message translates to:
  /// **'{n}/{total}'**
  String partyQuestionOf(int n, int total);

  /// No description provided for @partyPointsInPlay.
  ///
  /// In fr, this message translates to:
  /// **'{points, plural, =1{1 pt en jeu} other{{points} pts en jeu}}'**
  String partyPointsInPlay(int points);

  /// No description provided for @partyJudgeGm.
  ///
  /// In fr, this message translates to:
  /// **'Le maître du jeu valide.'**
  String get partyJudgeGm;

  /// No description provided for @partyJudgeOthers.
  ///
  /// In fr, this message translates to:
  /// **'Les autres équipes valident.'**
  String get partyJudgeOthers;

  /// No description provided for @partyBuzz.
  ///
  /// In fr, this message translates to:
  /// **'BUZZ !'**
  String get partyBuzz;

  /// No description provided for @partyAnswering.
  ///
  /// In fr, this message translates to:
  /// **'🔔 À {team} de répondre !'**
  String partyAnswering(String team);

  /// No description provided for @partyRight.
  ///
  /// In fr, this message translates to:
  /// **'✓ JUSTE'**
  String get partyRight;

  /// No description provided for @partyWrong.
  ///
  /// In fr, this message translates to:
  /// **'✗ FAUX'**
  String get partyWrong;

  /// No description provided for @partyBonusCheck.
  ///
  /// In fr, this message translates to:
  /// **'+1 : le film du nom rouge aussi'**
  String get partyBonusCheck;

  /// No description provided for @partyHoldToSee.
  ///
  /// In fr, this message translates to:
  /// **'👁 Appui long pour voir la réponse'**
  String get partyHoldToSee;

  /// No description provided for @partyAnswerLabel.
  ///
  /// In fr, this message translates to:
  /// **'Réponse : {answer}'**
  String partyAnswerLabel(String answer);

  /// No description provided for @partyAcceptedAlso.
  ///
  /// In fr, this message translates to:
  /// **'Accepté aussi : {names}'**
  String partyAcceptedAlso(String names);

  /// No description provided for @partyRedNameFrom.
  ///
  /// In fr, this message translates to:
  /// **'« {name} » vient de : {film}'**
  String partyRedNameFrom(String name, String film);

  /// No description provided for @partyRedNameActor.
  ///
  /// In fr, this message translates to:
  /// **'Derrière « {name} » : {actor}'**
  String partyRedNameActor(String name, String actor);

  /// No description provided for @partyNobody.
  ///
  /// In fr, this message translates to:
  /// **'Personne n\'a trouvé.'**
  String get partyNobody;

  /// No description provided for @partyTeamScored.
  ///
  /// In fr, this message translates to:
  /// **'{team} : +{points}'**
  String partyTeamScored(String team, int points);

  /// No description provided for @partySkip.
  ///
  /// In fr, this message translates to:
  /// **'PERSONNE NE TROUVE'**
  String get partySkip;

  /// No description provided for @partyNext.
  ///
  /// In fr, this message translates to:
  /// **'SUIVANT'**
  String get partyNext;

  /// No description provided for @partyItWas.
  ///
  /// In fr, this message translates to:
  /// **'C\'ÉTAIT…'**
  String get partyItWas;

  /// No description provided for @partyReaderGm.
  ///
  /// In fr, this message translates to:
  /// **'Le maître du jeu prend le téléphone.'**
  String get partyReaderGm;

  /// No description provided for @partyReaderTeam.
  ///
  /// In fr, this message translates to:
  /// **'Lecteur : un joueur de l\'équipe « {team} ».'**
  String partyReaderTeam(String team);

  /// No description provided for @partyQuestionFor.
  ///
  /// In fr, this message translates to:
  /// **'Question pour : {team}'**
  String partyQuestionFor(String team);

  /// No description provided for @partyDontLook.
  ///
  /// In fr, this message translates to:
  /// **'{team}, ne regardez pas l\'écran !'**
  String partyDontLook(String team);

  /// No description provided for @partyIAmReader.
  ///
  /// In fr, this message translates to:
  /// **'JE SUIS LE LECTEUR'**
  String get partyIAmReader;

  /// No description provided for @partyReadAloud.
  ///
  /// In fr, this message translates to:
  /// **'Lis la question et les 4 réponses à voix haute.'**
  String get partyReadAloud;

  /// No description provided for @partyHoldCorrect.
  ///
  /// In fr, this message translates to:
  /// **'👁 Appui long pour voir la bonne réponse'**
  String get partyHoldCorrect;

  /// No description provided for @partyCorrectIs.
  ///
  /// In fr, this message translates to:
  /// **'Bonne réponse : {letter}'**
  String partyCorrectIs(String letter);

  /// No description provided for @partyShowKeys.
  ///
  /// In fr, this message translates to:
  /// **'C\'EST LU : MONTRER A B C D'**
  String get partyShowKeys;

  /// No description provided for @partyChooseFor.
  ///
  /// In fr, this message translates to:
  /// **'{team}, votre réponse ?'**
  String partyChooseFor(String team);

  /// No description provided for @partyTrialQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Question d\'essai'**
  String get partyTrialQuestion;

  /// No description provided for @partyChoiceRight.
  ///
  /// In fr, this message translates to:
  /// **'Bonne réponse ! +{points}'**
  String partyChoiceRight(int points);

  /// No description provided for @partyChoiceWrong.
  ///
  /// In fr, this message translates to:
  /// **'Raté ! La bonne réponse était {letter}.'**
  String partyChoiceWrong(String letter);

  /// No description provided for @partyThemeLabel.
  ///
  /// In fr, this message translates to:
  /// **'THÈME {n}/{total}'**
  String partyThemeLabel(int n, int total);

  /// No description provided for @partyTurnOf.
  ///
  /// In fr, this message translates to:
  /// **'{team}, citez un film !'**
  String partyTurnOf(String team);

  /// No description provided for @partyNoRepeat.
  ///
  /// In fr, this message translates to:
  /// **'Pas de répétition !'**
  String get partyNoRepeat;

  /// No description provided for @partyCited.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun film cité} =1{1 film cité} other{{count} films cités}}'**
  String partyCited(int count);

  /// No description provided for @partyTimeUp.
  ///
  /// In fr, this message translates to:
  /// **'Temps écoulé !'**
  String get partyTimeUp;

  /// No description provided for @partyStopTheme.
  ///
  /// In fr, this message translates to:
  /// **'ARRÊTER LE THÈME'**
  String get partyStopTheme;

  /// No description provided for @partyThemeWinner.
  ///
  /// In fr, this message translates to:
  /// **'Point pour {team} ! +{points}'**
  String partyThemeWinner(String team, int points);

  /// No description provided for @partyThemeNobody.
  ///
  /// In fr, this message translates to:
  /// **'Personne ne marque sur ce thème.'**
  String get partyThemeNobody;

  /// No description provided for @partyReferenceList.
  ///
  /// In fr, this message translates to:
  /// **'LISTE DE RÉFÉRENCE'**
  String get partyReferenceList;

  /// No description provided for @partyReferenceToComplete.
  ///
  /// In fr, this message translates to:
  /// **'Liste de référence à compléter.'**
  String get partyReferenceToComplete;

  /// No description provided for @partyFindTitle.
  ///
  /// In fr, this message translates to:
  /// **'Trouvez le titre !'**
  String get partyFindTitle;

  /// No description provided for @partyTwistQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Qui se cache derrière « {name} » ? L\'acteur, ou le film d\'où vient ce nom.'**
  String partyTwistQuestion(String name);

  /// No description provided for @partyTwistTurn.
  ///
  /// In fr, this message translates to:
  /// **'{team} : titre trouvé ! À vous le twist.'**
  String partyTwistTurn(String team);

  /// No description provided for @partyHandPasses.
  ///
  /// In fr, this message translates to:
  /// **'La main passe !'**
  String get partyHandPasses;

  /// No description provided for @partyEndTitle.
  ///
  /// In fr, this message translates to:
  /// **'FIN DE LA SOIRÉE'**
  String get partyEndTitle;

  /// No description provided for @partyWinner.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Victoire : {team} !'**
  String partyWinner(String team);

  /// No description provided for @partyTie.
  ///
  /// In fr, this message translates to:
  /// **'🏆 Égalité !'**
  String get partyTie;

  /// No description provided for @partyRematch.
  ///
  /// In fr, this message translates to:
  /// **'REVANCHE ?'**
  String get partyRematch;

  /// No description provided for @partyHome.
  ///
  /// In fr, this message translates to:
  /// **'ACCUEIL'**
  String get partyHome;

  /// No description provided for @partyShareText.
  ///
  /// In fr, this message translates to:
  /// **'🎉 Soirée Plot Twist(ed) · {count} équipes\n{ranking}\nÀ vous de jouer 👉 {link}'**
  String partyShareText(int count, String ranking, String link);

  /// No description provided for @partyQuitTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quitter la soirée ?'**
  String get partyQuitTitle;

  /// No description provided for @partyQuitBody.
  ///
  /// In fr, this message translates to:
  /// **'La partie en cours sera perdue.'**
  String get partyQuitBody;

  /// No description provided for @partyQuitConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Quitter'**
  String get partyQuitConfirm;

  /// No description provided for @partyScores.
  ///
  /// In fr, this message translates to:
  /// **'SCORES'**
  String get partyScores;

  /// No description provided for @partyHowToPlay.
  ///
  /// In fr, this message translates to:
  /// **'COMMENT JOUER ?'**
  String get partyHowToPlay;

  /// No description provided for @partyLinkConnected.
  ///
  /// In fr, this message translates to:
  /// **'📱 Chacun son téléphone'**
  String get partyLinkConnected;

  /// No description provided for @partyLinkSingle.
  ///
  /// In fr, this message translates to:
  /// **'🎲 Un seul téléphone'**
  String get partyLinkSingle;

  /// No description provided for @partyLinkConnectedHelp.
  ///
  /// In fr, this message translates to:
  /// **'Chaque joueur ouvre Plot Twist(ed) sur son téléphone et rejoint la soirée avec un code. Il faut internet (Wi-Fi ou 4G). Finale aux dés !'**
  String get partyLinkConnectedHelp;

  /// No description provided for @partyLinkSingleHelp.
  ///
  /// In fr, this message translates to:
  /// **'Un seul téléphone posé entre les équipes, sans internet. Finale « Double twist ».'**
  String get partyLinkSingleHelp;

  /// No description provided for @partyJoinOpen.
  ///
  /// In fr, this message translates to:
  /// **'📲 REJOINDRE UNE SOIRÉE'**
  String get partyJoinOpen;

  /// No description provided for @partyYourName.
  ///
  /// In fr, this message translates to:
  /// **'TON PRÉNOM'**
  String get partyYourName;

  /// No description provided for @partyYourNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Prénom'**
  String get partyYourNameHint;

  /// No description provided for @partyConnectedRolesHelp.
  ///
  /// In fr, this message translates to:
  /// **'3 joueurs minimum, dont un maître du jeu. Les joueurs rejoignent avec le code et choisissent leur équipe ; l\'hôte est le maître du jeu par défaut, et peut en désigner un autre dans le salon.'**
  String get partyConnectedRolesHelp;

  /// No description provided for @partyCreate.
  ///
  /// In fr, this message translates to:
  /// **'CRÉER LA SOIRÉE'**
  String get partyCreate;

  /// No description provided for @partyErrorName.
  ///
  /// In fr, this message translates to:
  /// **'Il faut un prénom.'**
  String get partyErrorName;

  /// No description provided for @partyConnecting.
  ///
  /// In fr, this message translates to:
  /// **'Connexion…'**
  String get partyConnecting;

  /// No description provided for @partyErrorUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Le mode connecté n\'est pas disponible sur cet appareil. Jouez sur un seul téléphone.'**
  String get partyErrorUnavailable;

  /// No description provided for @partyErrorNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Connexion impossible. Vérifie ton réseau et réessaie.'**
  String get partyErrorNetwork;

  /// No description provided for @partyJoinTitle.
  ///
  /// In fr, this message translates to:
  /// **'REJOINDRE UNE SOIRÉE'**
  String get partyJoinTitle;

  /// No description provided for @partyCodeLabel.
  ///
  /// In fr, this message translates to:
  /// **'CODE DE LA SOIRÉE'**
  String get partyCodeLabel;

  /// No description provided for @partyJoinCodeHelp.
  ///
  /// In fr, this message translates to:
  /// **'4 lettres, affichées sur le téléphone de l\'hôte.'**
  String get partyJoinCodeHelp;

  /// No description provided for @partyJoinGo.
  ///
  /// In fr, this message translates to:
  /// **'REJOINDRE'**
  String get partyJoinGo;

  /// No description provided for @partyErrorNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucune soirée avec ce code.'**
  String get partyErrorNotFound;

  /// No description provided for @partyErrorExpired.
  ///
  /// In fr, this message translates to:
  /// **'Cette soirée date de plus de 24 heures.'**
  String get partyErrorExpired;

  /// No description provided for @partyErrorEnded.
  ///
  /// In fr, this message translates to:
  /// **'Cette soirée est terminée.'**
  String get partyErrorEnded;

  /// No description provided for @partyRoomCodeHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les autres joueurs ouvrent Plot Twist(ed), touchent l\'île de la Soirée sur la carte, puis « Rejoindre une soirée », et tapent ce code.'**
  String get partyRoomCodeHelp;

  /// No description provided for @partyRoomQrHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ou scanne ce QR code depuis « Rejoindre une soirée ». Pas encore le jeu ? L\'appareil photo du téléphone mène à son téléchargement gratuit.'**
  String get partyRoomQrHelp;

  /// No description provided for @partyJoinScan.
  ///
  /// In fr, this message translates to:
  /// **'SCANNER LE QR CODE'**
  String get partyJoinScan;

  /// No description provided for @partyScanTitle.
  ///
  /// In fr, this message translates to:
  /// **'SCANNER LE QR CODE'**
  String get partyScanTitle;

  /// No description provided for @partyScanHint.
  ///
  /// In fr, this message translates to:
  /// **'Vise le QR code affiché sur le téléphone de l\'hôte.'**
  String get partyScanHint;

  /// No description provided for @partyScanDenied.
  ///
  /// In fr, this message translates to:
  /// **'Pas d\'accès à la caméra. Reviens en arrière et tape le code.'**
  String get partyScanDenied;

  /// No description provided for @partyScanError.
  ///
  /// In fr, this message translates to:
  /// **'Caméra indisponible. Reviens en arrière et tape le code.'**
  String get partyScanError;

  /// No description provided for @partyRoomPlayers.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 joueur} other{{count} joueurs}}'**
  String partyRoomPlayers(int count);

  /// No description provided for @partyRoomTapTeam.
  ///
  /// In fr, this message translates to:
  /// **'Touche une équipe pour la rejoindre.'**
  String get partyRoomTapTeam;

  /// No description provided for @partyRoomYou.
  ///
  /// In fr, this message translates to:
  /// **'{name} (toi)'**
  String partyRoomYou(String name);

  /// No description provided for @partyRoomGmCard.
  ///
  /// In fr, this message translates to:
  /// **'🎙 Maître du jeu'**
  String get partyRoomGmCard;

  /// No description provided for @partyRoomGmHelp.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de joueurs impair : un joueur peut être maître du jeu. Il n\'est dans aucune équipe, lit les questions et valide les réponses. Sinon, le rôle tourne.'**
  String get partyRoomGmHelp;

  /// No description provided for @partyRoomGmFree.
  ///
  /// In fr, this message translates to:
  /// **'Libre : touche pour être maître du jeu'**
  String get partyRoomGmFree;

  /// No description provided for @partyRoomEmptyTeam.
  ///
  /// In fr, this message translates to:
  /// **'Personne pour l\'instant'**
  String get partyRoomEmptyTeam;

  /// No description provided for @partyRoomWaitHost.
  ///
  /// In fr, this message translates to:
  /// **'En attente du lancement par {name}…'**
  String partyRoomWaitHost(String name);

  /// No description provided for @partyRoomProblemTeam.
  ///
  /// In fr, this message translates to:
  /// **'Il faut au moins un joueur dans « {team} ».'**
  String partyRoomProblemTeam(String team);

  /// No description provided for @partyRoomProblemPlayers.
  ///
  /// In fr, this message translates to:
  /// **'Il faut au moins 2 joueurs.'**
  String get partyRoomProblemPlayers;

  /// No description provided for @partyRoomProblemTooMany.
  ///
  /// In fr, this message translates to:
  /// **'30 joueurs au plus.'**
  String get partyRoomProblemTooMany;

  /// No description provided for @partyRoomProblemNoTeam.
  ///
  /// In fr, this message translates to:
  /// **'Chaque joueur doit choisir une équipe.'**
  String get partyRoomProblemNoTeam;

  /// No description provided for @partyRoomQuitHostBody.
  ///
  /// In fr, this message translates to:
  /// **'La soirée se terminera pour tous les joueurs.'**
  String get partyRoomQuitHostBody;

  /// No description provided for @partyRoomQuitGuestBody.
  ///
  /// In fr, this message translates to:
  /// **'Tu pourras revenir avec le même code.'**
  String get partyRoomQuitGuestBody;

  /// No description provided for @partyMeTeam.
  ///
  /// In fr, this message translates to:
  /// **'Toi : {name} · {team}'**
  String partyMeTeam(String name, String team);

  /// No description provided for @partyMeGm.
  ///
  /// In fr, this message translates to:
  /// **'Toi : {name} · maître du jeu'**
  String partyMeGm(String name);

  /// No description provided for @partyWaitPilot.
  ///
  /// In fr, this message translates to:
  /// **'En attente de {name}…'**
  String partyWaitPilot(String name);

  /// No description provided for @partyYourTurnAnswer.
  ///
  /// In fr, this message translates to:
  /// **'À vous ! Répondez à voix haute.'**
  String get partyYourTurnAnswer;

  /// No description provided for @partyLocked.
  ///
  /// In fr, this message translates to:
  /// **'✗ BLOQUÉS'**
  String get partyLocked;

  /// No description provided for @partyListen.
  ///
  /// In fr, this message translates to:
  /// **'{team} : écoutez la question !'**
  String partyListen(String team);

  /// No description provided for @partyChoosing.
  ///
  /// In fr, this message translates to:
  /// **'{team} : réponse en cours…'**
  String partyChoosing(String team);

  /// No description provided for @partyReadBy.
  ///
  /// In fr, this message translates to:
  /// **'Question pour {team}, lue par {reader}'**
  String partyReadBy(String team, String reader);

  /// No description provided for @partyTheGm.
  ///
  /// In fr, this message translates to:
  /// **'le maître du jeu'**
  String get partyTheGm;

  /// No description provided for @partyCiteFilm.
  ///
  /// In fr, this message translates to:
  /// **'À vous ! Citez un film !'**
  String get partyCiteFilm;

  /// No description provided for @partyDiceName.
  ///
  /// In fr, this message translates to:
  /// **'Finale aux dés'**
  String get partyDiceName;

  /// No description provided for @partyDiceRules.
  ///
  /// In fr, this message translates to:
  /// **'Le maître du jeu lance 2 dés, une seule fois pour toute la table : le total vaut pour toutes les équipes. Le score de chaque équipe multiplié par ce total lui montre déjà des caractères du pitch. Puis un caractère de plus s\'affiche chaque seconde, pour tout le monde. Quand tout le pitch est affiché, les lettres du titre apparaissent une par une, toutes les 3 secondes. La première équipe qui tape le bon titre gagne la soirée, quel que soit son score ! Une fois dans la finale, chaque équipe peut mettre PAUSE 10 s : plus rien ne s\'affiche, et les autres équipes ne voient plus le texte.'**
  String get partyDiceRules;

  /// No description provided for @partyPauseButton.
  ///
  /// In fr, this message translates to:
  /// **'⏸ PAUSE 10 S'**
  String get partyPauseButton;

  /// No description provided for @partyPauseUsed.
  ///
  /// In fr, this message translates to:
  /// **'⏸ Pause utilisée'**
  String get partyPauseUsed;

  /// No description provided for @partyPauseOther.
  ///
  /// In fr, this message translates to:
  /// **'⏸ {team} : pause ! Texte caché {seconds} s'**
  String partyPauseOther(String team, int seconds);

  /// No description provided for @partyPauseMine.
  ///
  /// In fr, this message translates to:
  /// **'⏸ Votre pause : encore {seconds} s'**
  String partyPauseMine(int seconds);

  /// No description provided for @partyDiceRoll.
  ///
  /// In fr, this message translates to:
  /// **'🎲 LANCER LES DÉS'**
  String get partyDiceRoll;

  /// No description provided for @partyDiceRolled.
  ///
  /// In fr, this message translates to:
  /// **'{team} : {d1} + {d2} = {total}'**
  String partyDiceRolled(String team, int d1, int d2, int total);

  /// No description provided for @partyDiceWaiting.
  ///
  /// In fr, this message translates to:
  /// **'En attente du lancer de dés…'**
  String get partyDiceWaiting;

  /// No description provided for @partyDiceHeadStart.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun caractère d\'avance} =1{1 caractère d\'avance} other{{count} caractères d\'avance}}'**
  String partyDiceHeadStart(int count);

  /// No description provided for @partyDiceGetReady.
  ///
  /// In fr, this message translates to:
  /// **'Prêts ?'**
  String get partyDiceGetReady;

  /// No description provided for @partyDiceClue.
  ///
  /// In fr, this message translates to:
  /// **'L\'ÉNIGME'**
  String get partyDiceClue;

  /// No description provided for @partyDiceHint.
  ///
  /// In fr, this message translates to:
  /// **'Un caractère de plus chaque seconde. Tapez le titre !'**
  String get partyDiceHint;

  /// No description provided for @partyProposalHint.
  ///
  /// In fr, this message translates to:
  /// **'Le titre du film'**
  String get partyProposalHint;

  /// No description provided for @partyPropose.
  ///
  /// In fr, this message translates to:
  /// **'PROPOSER'**
  String get partyPropose;

  /// No description provided for @partyBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Raté ! Bloqués {seconds} s'**
  String partyBlocked(int seconds);

  /// No description provided for @partyDiceWinner.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » ! Victoire : {team} !'**
  String partyDiceWinner(String team, String title);

  /// No description provided for @partyDiceNobody.
  ///
  /// In fr, this message translates to:
  /// **'Personne n\'a trouvé : c\'était « {title} ».'**
  String partyDiceNobody(String title);

  /// No description provided for @partyRematchWait.
  ///
  /// In fr, this message translates to:
  /// **'L\'hôte peut lancer une revanche.'**
  String get partyRematchWait;

  /// No description provided for @partyEndedHostLeft.
  ///
  /// In fr, this message translates to:
  /// **'L\'hôte a quitté la soirée.'**
  String get partyEndedHostLeft;

  /// No description provided for @partyEndedHostGone.
  ///
  /// In fr, this message translates to:
  /// **'L\'hôte ne répond plus : la soirée est terminée.'**
  String get partyEndedHostGone;

  /// No description provided for @partyHostLate.
  ///
  /// In fr, this message translates to:
  /// **'L\'hôte ne répond plus… On l\'attend.'**
  String get partyHostLate;

  /// Règle du jeu, à la configuration et dans le salon. Juste avec ou sans maître du jeu dédié.
  ///
  /// In fr, this message translates to:
  /// **'Les réponses sont validées par le maître du jeu : en cas de doute, sa décision l\'emporte.'**
  String get partyRulesJudging;

  /// Sous les boutons ✓ ✗ des réponses à voix haute (manches 1 et 3, Double twist).
  ///
  /// In fr, this message translates to:
  /// **'En cas de doute, le maître du jeu tranche.'**
  String get partyJudgeCall;

  /// En tête de la liste de référence du ping-pong (manche 3).
  ///
  /// In fr, this message translates to:
  /// **'Liste indicative : c\'est le maître du jeu (ou l\'équipe adverse) qui tranche.'**
  String get partyReferenceIndicative;

  /// No description provided for @partyCiteActor.
  ///
  /// In fr, this message translates to:
  /// **'À vous ! Citez un acteur !'**
  String get partyCiteActor;

  /// No description provided for @partySoireeSection.
  ///
  /// In fr, this message translates to:
  /// **'LA SOIRÉE'**
  String get partySoireeSection;

  /// Soirée verrouillée (Noël) : « Disponible le 18 décembre ».
  ///
  /// In fr, this message translates to:
  /// **'Disponible {when}'**
  String partySoireeLocked(String when);

  /// No description provided for @partyAnswerTimer.
  ///
  /// In fr, this message translates to:
  /// **'{seconds} s pour répondre'**
  String partyAnswerTimer(int seconds);

  /// No description provided for @partyGmAnswerLabel.
  ///
  /// In fr, this message translates to:
  /// **'Réponse'**
  String get partyGmAnswerLabel;

  /// No description provided for @partyReaderWaiting.
  ///
  /// In fr, this message translates to:
  /// **'{team} : réponse en cours… La bonne réponse s\'affichera ensuite.'**
  String partyReaderWaiting(String team);

  /// No description provided for @partyPingIntroRules.
  ///
  /// In fr, this message translates to:
  /// **'10 secondes par équipe pour citer un film, sans répétition. Qui sèche sort du thème : 3 points à la dernière équipe qui a bien répondu.'**
  String get partyPingIntroRules;

  /// No description provided for @partyPingStart.
  ///
  /// In fr, this message translates to:
  /// **'COMMENCER'**
  String get partyPingStart;

  /// No description provided for @partyDiceTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total des dés : {d1} + {d2} = {total}, pour toutes les équipes'**
  String partyDiceTotal(int d1, int d2, int total);

  /// No description provided for @partyDiceRollOnce.
  ///
  /// In fr, this message translates to:
  /// **'Un seul lancer pour toute la table'**
  String get partyDiceRollOnce;

  /// No description provided for @partyDiceTitleHint.
  ///
  /// In fr, this message translates to:
  /// **'Tout le pitch est affiché : une lettre du titre toutes les 3 secondes !'**
  String get partyDiceTitleHint;

  /// No description provided for @partyDiceChars.
  ///
  /// In fr, this message translates to:
  /// **'{shown} / {total} caractères'**
  String partyDiceChars(int shown, int total);

  /// No description provided for @partyReadingTip.
  ///
  /// In fr, this message translates to:
  /// **'Suggestion : lis-la {tip}'**
  String partyReadingTip(String tip);

  /// No description provided for @partyDidYouKnow.
  ///
  /// In fr, this message translates to:
  /// **'Le saviez-vous ?'**
  String get partyDidYouKnow;

  /// No description provided for @partyRoundEnd.
  ///
  /// In fr, this message translates to:
  /// **'FIN DE LA MANCHE {n}'**
  String partyRoundEnd(int n);

  /// No description provided for @partyRound1Bullets.
  ///
  /// In fr, this message translates to:
  /// **'Le pitch s\'affiche mot à mot.\nBuzzez dès que vous avez trouvé : 3, 2 ou 1 point.\nLe maître du jeu dit Juste ou Faux.\nUn Faux : le pitch s\'arrête, la main passe.'**
  String get partyRound1Bullets;

  /// No description provided for @partyRound2Bullets.
  ///
  /// In fr, this message translates to:
  /// **'Une question pour chaque équipe, à tour de rôle.\nLe maître du jeu lit la question et les 4 réponses.\nL\'équipe interrogée choisit A, B, C ou D, puis valide.\n2 points par bonne réponse.'**
  String get partyRound2Bullets;

  /// No description provided for @partyRound3Bullets.
  ///
  /// In fr, this message translates to:
  /// **'À tour de rôle, chaque équipe cite un film du thème.\n10 secondes par tour.\nPas de répétition.\nLe maître du jeu décide si une réponse est bonne.\nPlus vous tenez longtemps, plus vous marquez.'**
  String get partyRound3Bullets;

  /// No description provided for @partyDiceBullets.
  ///
  /// In fr, this message translates to:
  /// **'Le maître du jeu lance les dés, une fois pour tout le monde.\nLe pitch se dévoile lettre après lettre.\nTrouvé ? Appuyez sur ON A TROUVÉ et répondez à voix haute.\nJuste : vous gagnez la soirée !'**
  String get partyDiceBullets;

  /// No description provided for @partyRulesButton.
  ///
  /// In fr, this message translates to:
  /// **'Règles'**
  String get partyRulesButton;

  /// No description provided for @partyRulesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Les règles'**
  String get partyRulesTitle;

  /// No description provided for @partyHoldPause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get partyHoldPause;

  /// No description provided for @partyHoldResume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get partyHoldResume;

  /// No description provided for @partyHeldBanner.
  ///
  /// In fr, this message translates to:
  /// **'⏸ Pause du maître du jeu'**
  String get partyHeldBanner;

  /// No description provided for @partySkipQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get partySkipQuestion;

  /// No description provided for @partyScoreAdjust.
  ///
  /// In fr, this message translates to:
  /// **'Score ±'**
  String get partyScoreAdjust;

  /// No description provided for @partyScoreFixTitle.
  ///
  /// In fr, this message translates to:
  /// **'Corriger les scores'**
  String get partyScoreFixTitle;

  /// No description provided for @partyEndRoundNow.
  ///
  /// In fr, this message translates to:
  /// **'Fin de manche'**
  String get partyEndRoundNow;

  /// No description provided for @partyClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get partyClose;

  /// No description provided for @partyCorrection.
  ///
  /// In fr, this message translates to:
  /// **'Correction du MJ : {team} {delta}'**
  String partyCorrection(String team, String delta);

  /// No description provided for @partyResumeButton.
  ///
  /// In fr, this message translates to:
  /// **'REPRENDRE'**
  String get partyResumeButton;

  /// No description provided for @partyConfirmChoice.
  ///
  /// In fr, this message translates to:
  /// **'Valider {letter} ?'**
  String partyConfirmChoice(String letter);

  /// No description provided for @partyYes.
  ///
  /// In fr, this message translates to:
  /// **'Oui'**
  String get partyYes;

  /// No description provided for @partyChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer'**
  String get partyChange;

  /// No description provided for @partyFoundIt.
  ///
  /// In fr, this message translates to:
  /// **'ON A TROUVÉ !'**
  String get partyFoundIt;

  /// No description provided for @partyDiceAnswering.
  ///
  /// In fr, this message translates to:
  /// **'{team} répond à voix haute…'**
  String partyDiceAnswering(String team);

  /// No description provided for @partyDiceTurnWait.
  ///
  /// In fr, this message translates to:
  /// **'Chacun son tour : une autre équipe doit proposer d\'abord.'**
  String get partyDiceTurnWait;

  /// No description provided for @partyWinTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez gagné !'**
  String get partyWinTitle;

  /// No description provided for @partyLoseTitle.
  ///
  /// In fr, this message translates to:
  /// **'Perdu… de peu !'**
  String get partyLoseTitle;

  /// No description provided for @partyFinalRanking.
  ///
  /// In fr, this message translates to:
  /// **'Classement final'**
  String get partyFinalRanking;

  /// No description provided for @partyRoomWhoGm.
  ///
  /// In fr, this message translates to:
  /// **'Qui est le maître du jeu ?'**
  String get partyRoomWhoGm;

  /// No description provided for @partyRoomWhoGmHelp.
  ///
  /// In fr, this message translates to:
  /// **'Par défaut, l\'hôte. Touchez un joueur pour le désigner.'**
  String get partyRoomWhoGmHelp;

  /// No description provided for @partyRoomMakeGm.
  ///
  /// In fr, this message translates to:
  /// **'Désigner comme maître du jeu'**
  String get partyRoomMakeGm;

  /// No description provided for @partyRoomProblemNeedMore.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Encore 1 joueur} other{Encore {count} joueurs}}'**
  String partyRoomProblemNeedMore(int count);

  /// No description provided for @partyRoomProblemNoGm.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez le maître du jeu'**
  String get partyRoomProblemNoGm;

  /// No description provided for @partyMin3Rule.
  ///
  /// In fr, this message translates to:
  /// **'3 joueurs minimum, dont un maître du jeu : celui qui tient le téléphone, lit et valide.'**
  String get partyMin3Rule;

  /// No description provided for @partyGmAlways.
  ///
  /// In fr, this message translates to:
  /// **'Le maître du jeu est celui qui tient le téléphone : il lit les questions et dit Juste ou Faux.'**
  String get partyGmAlways;

  /// No description provided for @partyBonusCheckActor.
  ///
  /// In fr, this message translates to:
  /// **'+1 : l\'acteur du rôle rouge aussi'**
  String get partyBonusCheckActor;

  /// No description provided for @partyRedNameActorBonus.
  ///
  /// In fr, this message translates to:
  /// **'Bonus : « {name} » est joué par {actor}'**
  String partyRedNameActorBonus(String name, String actor);

  /// No description provided for @partyDicePick.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez le film'**
  String get partyDicePick;

  /// No description provided for @partyDicePickHelp.
  ///
  /// In fr, this message translates to:
  /// **'Le titre est visible pour vous seul. Touchez le film à faire deviner.'**
  String get partyDicePickHelp;

  /// No description provided for @partyDiceWaitPick.
  ///
  /// In fr, this message translates to:
  /// **'Le maître du jeu choisit le film…'**
  String get partyDiceWaitPick;

  /// No description provided for @partyAdSorry.
  ///
  /// In fr, this message translates to:
  /// **'Petite pause pub de temps en temps : désolés ! Elles financent le jeu, et nous ne sommes qu\'un tout petit studio. Merci ❤️'**
  String get partyAdSorry;

  /// No description provided for @partyJokeAdTitle.
  ///
  /// In fr, this message translates to:
  /// **'Page de pub (pour rire)'**
  String get partyJokeAdTitle;

  /// No description provided for @partyJokeAdBanner.
  ///
  /// In fr, this message translates to:
  /// **'PUB POUR RIRE'**
  String get partyJokeAdBanner;

  /// No description provided for @partyJokeAdHint.
  ///
  /// In fr, this message translates to:
  /// **'À lire à voix haute, sur le ton d\'une réclame des années 80 !'**
  String get partyJokeAdHint;

  /// No description provided for @partyJokeAdListen.
  ///
  /// In fr, this message translates to:
  /// **'Écoutez le maître du jeu : c\'est une pub pour rire !'**
  String get partyJokeAdListen;

  /// No description provided for @partyJokeAdNote.
  ///
  /// In fr, this message translates to:
  /// **'Pas une vraie pub : une blague du jeu.'**
  String get partyJokeAdNote;

  /// No description provided for @partyJokeAdEnd.
  ///
  /// In fr, this message translates to:
  /// **'FIN DE LA PAGE DE PUB'**
  String get partyJokeAdEnd;

  /// No description provided for @partyAdWaiting.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Pub en cours chez 1 joueur…} other{Pub en cours chez {count} joueurs…}}'**
  String partyAdWaiting(int count);

  /// No description provided for @partyAdTestTitle.
  ///
  /// In fr, this message translates to:
  /// **'PUB (test)'**
  String get partyAdTestTitle;

  /// No description provided for @partyAdTestBody.
  ///
  /// In fr, this message translates to:
  /// **'Fausse pub pour tester le déroulé : sur le web, AdMob n\'existe pas.'**
  String get partyAdTestBody;

  /// No description provided for @partyAdClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get partyAdClose;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}

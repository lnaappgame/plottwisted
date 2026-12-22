import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_localizations.dart';
import '../continent/data/continent_data.dart';
import '../continent/logic/daily_config.dart';
import '../continent/logic/map_progress.dart';
import '../continent/v1_reprise.dart';
import '../services/app_settings.dart';
import '../services/cloud_sync_service.dart';
import '../services/daily_riddle_state.dart';
import '../services/defi_state.dart';
import '../services/enigme_state.dart';
import '../services/game_state.dart';
import '../services/multiplayer_state.dart';
import '../services/notification_service.dart';
import '../services/progress_leaderboard.dart';
import '../services/save_service.dart';
import '../services/streak_state.dart';
import '../services/share_service.dart';
import '../services/welcome_offer.dart';
import '../theme/app_theme.dart';
import 'progress_leaderboard_screen.dart';

// Page légale hébergée sur GitHub Pages (brouillon non relu par un juriste,
// à faire valider avant publication réelle sur les stores — source dans
// docs/index.html, contenu dans legal/cgu.md et
// legal/politique-de-confidentialite.md). Une seule page avec les deux
// documents sous onglets ; les ancres #cgu/#conf ouvrent directement le bon
// onglet. Hébergée ici (plutôt que sur claude.ai) car les robots de
// vérification de Google Play/AdMob recevaient un 403 sur les artifacts.
// Traduction anglaise (pour information, le français fait foi) sous /en/,
// avec les ancres #terms/#privacy.
const String _kLegalBaseUrl = 'https://lnaappgame.github.io/plottwisted/';

String _legalUrl(BuildContext context, {required bool terms}) {
  if (Localizations.localeOf(context).languageCode == 'en') {
    return '${_kLegalBaseUrl}en/#${terms ? 'terms' : 'privacy'}';
  }
  return '$_kLegalBaseUrl#${terms ? 'cgu' : 'conf'}';
}

/// Page web « Supprimer mon compte et mes données » (lien des Réglages et
/// des fenêtres d'échec de la suppression du compte), en français ou en
/// anglais selon la langue du jeu.
String accountDeletionPageUrl(String languageCode) =>
    languageCode == 'en' ? '${_kLegalBaseUrl}en/suppression/' : '${_kLegalBaseUrl}suppression/';

Future<void> _openAccountDeletionPage(BuildContext context) => launchUrl(
      Uri.parse(accountDeletionPageUrl(Localizations.localeOf(context).languageCode)),
      mode: LaunchMode.externalApplication,
    );

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _syncing = false;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final cloudSync = context.read<CloudSyncService>();
    final progressLeaderboard = context.watch<ProgressLeaderboard?>();
    final t = AppLocalizations.of(context);

    return Dialog(
      backgroundColor: colors.bgPanel2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView(
        child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.settingsTitle, textAlign: TextAlign.center, style: AppTextStyles.display(size: 24)),
            const SizedBox(height: 12),
            _SettingsRow(
              label: t.settingsLightMode, colors: colors,
              value: settings.isLightTheme,
              onChanged: (_) => context.read<AppSettings>().toggleTheme(),
            ),
            _SettingsRow(
              label: t.settingsPosterHome, colors: colors,
              value: settings.posterHome,
              onChanged: (_) => context.read<AppSettings>().togglePosterHome(),
            ),
            _SettingsRow(
              label: t.settingsSfx, colors: colors,
              value: settings.sfxOn,
              onChanged: (_) => context.read<AppSettings>().toggleSfx(),
            ),
            _SettingsRow(
              label: t.settingsVibrations, colors: colors,
              value: settings.vibrationsOn,
              onChanged: (_) => context.read<AppSettings>().toggleVibrations(),
            ),
            _SettingsRow(
              label: t.settingsColorblind, colors: colors,
              value: settings.colorblindMode,
              onChanged: (_) => context.read<AppSettings>().toggleColorblindMode(),
            ),
            _SettingsRow(
              label: t.settingsDyslexic, colors: colors,
              value: settings.dyslexicMode,
              onChanged: (_) => context.read<AppSettings>().toggleDyslexicMode(),
            ),
            _SizeSettingsRow(
              label: t.settingsTextSize, colors: colors,
              isLarge: settings.largeText,
              smallLabel: t.settingsTextSizeSmall,
              largeLabel: t.settingsTextSizeLarge,
              onChanged: (large) => context.read<AppSettings>().setLargeText(large),
            ),
            _LanguageRow(colors: colors, settings: settings, t: t),
            _InputModeRow(colors: colors, settings: settings, t: t),
            _DailyReminderRow(colors: colors),
            const SizedBox(height: 10),
            Builder(
              builder: (buttonContext) => OutlinedButton(
                style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.gold)),
                onPressed: () => ShareService.share(
                    buttonContext, t.shareInviteText(ShareService.link(ShareService.sourceInvite))),
                child: Text(t.shareInviteFriends,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton(
              onPressed: () => _onShowPrivacyOptions(context),
              child: Text(t.settingsAdPrivacy,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
            ),
            // Classement sur l'avancée : le retrait reste possible ici même
            // interrupteur éteint (droit à l'effacement) ; rien sans inscription.
            if (progressLeaderboard?.participating ?? false) ...[
              const SizedBox(height: 6),
              OutlinedButton(
                key: const ValueKey('settingsLeaveLeaderboard'),
                onPressed: () => confirmAndLeaveProgressLeaderboard(context),
                child: Text(t.lbSettingsLeave,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                _LegalLink(
                  label: t.settingsCgu, colors: colors,
                  onTap: () => launchUrl(Uri.parse(_legalUrl(context, terms: true)), mode: LaunchMode.externalApplication),
                ),
                Text('·', style: AppTextStyles.body(size: 11, color: colors.muted)),
                _LegalLink(
                  label: t.settingsPrivacyPolicy, colors: colors,
                  onTap: () => launchUrl(Uri.parse(_legalUrl(context, terms: false)), mode: LaunchMode.externalApplication),
                ),
              ],
            ),
            // Suppression du compte et des données par la page web : pour tous
            // les joueurs (classement, Multijoueur), compte Google lié ou non.
            Center(
              child: _LegalLink(
                key: const ValueKey('settingsDeleteDataLink'),
                label: t.settingsDeleteDataLink, colors: colors,
                onTap: () => _openAccountDeletionPage(context),
              ),
            ),
            if (cloudBackupAvailable) ...[
              const SizedBox(height: 12),
              _buildAccountSection(context, colors, cloudSync, t),
            ],
            const SizedBox(height: 18),
            OutlinedButton(
              style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.crimsonBright)),
              onPressed: () => _confirmReset(context),
              child: Text(t.settingsResetSave,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.crimsonBright)),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.settingsClose, style: AppTextStyles.display(size: 15, color: colors.cream)),
            ),
          ],
        ),
        ),
        ),
      ),
    );
  }

  /// Bloc "compte" : permet de lier un compte Google à la progression
  /// anonyme actuelle (pour la retrouver sur un autre appareil), ou de
  /// déclencher une sauvegarde manuelle si déjà lié.
  Widget _buildAccountSection(BuildContext context, AppColors colors, CloudSyncService cloudSync, AppLocalizations t) {
    final linked = cloudSync.isLinked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          linked
              ? t.settingsAccountLinked(cloudSync.linkedEmail ?? 'Google')
              : t.settingsAccountLocalOnly,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(size: 12, color: colors.muted),
        ),
        const SizedBox(height: 8),
        if (_syncing)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))),
          )
        else if (!linked)
          OutlinedButton(
            onPressed: () => _onConnectGoogle(context),
            child: Text(t.settingsSaveWithGoogle,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
          )
        else ...[
          OutlinedButton(
            onPressed: () => _onManualBackup(context),
            child: Text(t.settingsSaveNow,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
          ),
          const SizedBox(height: 6),
          // Règle Google Play : un compte créé dans l'appli (connexion Google
          // liée) doit pouvoir y être supprimé.
          OutlinedButton(
            key: const ValueKey('settingsDeleteAccount'),
            style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.crimsonBright)),
            onPressed: () => _onDeleteAccount(context),
            child: Text(t.settingsDeleteAccount,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.crimsonBright)),
          ),
        ],
      ],
    );
  }

  /// « Supprimer ma sauvegarde et me déconnecter » : une confirmation claire,
  /// puis suppression de la sauvegarde en ligne, de l'entrée du classement,
  /// de la fiche Multijoueur, du compte Firebase et de la connexion Google
  /// (voir CloudSyncService.deleteAccount). La partie locale reste intacte.
  Future<void> _onDeleteAccount(BuildContext context) async {
    final cloudSync = context.read<CloudSyncService>();
    final leaderboard = context.read<ProgressLeaderboard?>();
    final settings = context.read<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);

    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: colors.bgPanel2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.settingsDeleteAccountTitle,
                  textAlign: TextAlign.center, style: AppTextStyles.display(size: 18, color: AppColors.crimsonBright)),
              const SizedBox(height: 12),
              Text(t.settingsDeleteAccountBody(cloudSync.linkedEmail ?? 'Google'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 13, color: colors.cream).copyWith(height: 1.5)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('settingsDeleteAccountCancel'),
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(t.settingsCancel,
                          style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: colors.muted)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      key: const ValueKey('settingsDeleteAccountConfirm'),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(t.settingsDeleteAccountCta,
                          style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: colors.cream)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (yes != true || !context.mounted) return;

    setState(() => _syncing = true);
    final report = await cloudSync.deleteAccount(leaveLeaderboard: leaderboard?.leave);
    if (mounted) setState(() => _syncing = false);
    if (!context.mounted) return;

    switch (report.outcome) {
      case AccountDeletionOutcome.deleted:
        messenger?.showSnackBar(
          SnackBar(content: Text(t.settingsDeleteAccountDoneSnack), duration: const Duration(seconds: 4)),
        );
      case AccountDeletionOutcome.deletedWithLeftovers:
        await _showDeletionInfo(context, t.settingsDeleteAccountPartialTitle, t.settingsDeleteAccountPartialBody);
      case AccountDeletionOutcome.needsRecentLogin:
        await _showDeletionInfo(context, t.settingsDeleteAccountReauthTitle, t.settingsDeleteAccountReauthBody);
      case AccountDeletionOutcome.failed:
        await _showDeletionInfo(context, t.settingsDeleteAccountFailedTitle, t.settingsDeleteAccountFailedBody);
    }
  }

  /// Fenêtre d'information après une suppression incomplète, avec le lien
  /// vers la page web de suppression.
  Future<void> _showDeletionInfo(BuildContext context, String title, String body) async {
    final settings = context.read<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: colors.bgPanel2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, textAlign: TextAlign.center, style: AppTextStyles.display(size: 18, color: AppColors.gold)),
              const SizedBox(height: 12),
              Text(body,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 13, color: colors.cream).copyWith(height: 1.5)),
              const SizedBox(height: 18),
              OutlinedButton(
                key: const ValueKey('settingsDeleteAccountOpenPage'),
                onPressed: () => _openAccountDeletionPage(dialogContext),
                child: Text(t.settingsDeleteAccountOpenPage,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(t.settingsUnderstood, style: AppTextStyles.display(size: 15, color: colors.cream)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ouvre le sélecteur de compte Google et lie (ou restaure) la
  /// progression selon le résultat. Ne bloque jamais durablement le joueur :
  /// toute erreur réseau laisse l'app en mode local-only, comme avant.
  Future<void> _onConnectGoogle(BuildContext context) async {
    final cloudSync = context.read<CloudSyncService>();
    final saveService = context.read<SaveService>();
    final t = AppLocalizations.of(context);
    setState(() => _syncing = true);

    // Du choix du compte à la fin du rechargement, aucune sauvegarde automatique ne part (voir beginRestore).
    cloudSync.beginRestore();
    try {
      await _linkAndRestore(context, cloudSync, saveService, t);
    } finally {
      cloudSync.endRestore();
    }
    if (mounted) setState(() => _syncing = false);
  }

  Future<void> _linkAndRestore(
      BuildContext context, CloudSyncService cloudSync, SaveService saveService, AppLocalizations t) async {
    final result = await cloudSync.connectGoogleAccount();
    if (!context.mounted) return;

    switch (result) {
      case AccountLinkResult.linkedNew:
        // Compte neuf : cette sauvegarde-ci doit partir.
        cloudSync.endRestore();
        final data = await saveService.readAllForBackup();
        await cloudSync.backup(data);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.settingsGoogleLinkedSnack), duration: const Duration(seconds: 3)),
        );
        break;
      case AccountLinkResult.restoredExisting:
        final backup = await cloudSync.restore();
        if (!context.mounted) return;
        if (backup != null) {
          await saveService.writeAllFromBackup(backup);
          if (!context.mounted) return;
          // Tout l'état en mémoire reprend les données restaurées tout de
          // suite : la sauvegarde automatique (fermeture de l'app, puis
          // sauvegarde cloud) ne peut plus réécrire l'ancien état par-dessus.
          // L'énigme du jour et l'offre de bienvenue (2.2.0) comprises : sans
          // elles, l'énigme d'aujourd'hui déjà trouvée se rejouait (un joker de
          // plus) et sa série écrasait celle de la copie (relecture 2.2.0,
          // constat 2).
          await context.read<AppSettings>().reloadFromSave();
          if (!context.mounted) return;
          final daily = context.read<DailyRiddleState?>();
          final offer = context.read<WelcomeOffer?>();
          await Future.wait([
            context.read<GameState>().reloadFromSave(),
            context.read<EnigmeState>().reloadFromSave(),
            context.read<DefiState>().reloadFromSave(),
            context.read<MultiplayerState>().reloadFromSave(),
            context.read<StreakState>().reloadFromSave(),
            if (daily != null) daily.load(),
            if (offer != null) offer.restore(),
          ]);
          if (!context.mounted) return;
          await _reloadContinent(context);
          if (!context.mounted) return;
          // Les rappels suivent l'état restauré (heure du rappel, énigme du
          // jour déjà trouvée ou non, Défi fait ou non).
          final notifications = context.read<NotificationService?>();
          if (notifications != null) {
            await notifications.refreshOnResume(
                locale: context.read<AppSettings>().locale,
                advent: context.read<GameState>().advent,
                defiFaitAujourdhui: context.read<DefiState>().officielFaitAujourdhui);
          }
          if (!context.mounted) return;
          cloudSync.endRestore();
          await _showRestoreDialog(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t.settingsGoogleLinkedNoBackupSnack), duration: const Duration(seconds: 3)),
          );
        }
        break;
      case AccountLinkResult.cancelled:
        break;
      case AccountLinkResult.error:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.settingsGoogleErrorSnack), duration: const Duration(seconds: 3)),
        );
        break;
    }
  }

  /// Sauvegarde manuelle à la demande, pour un compte déjà lié.
  Future<void> _onManualBackup(BuildContext context) async {
    final cloudSync = context.read<CloudSyncService>();
    final saveService = context.read<SaveService>();
    final t = AppLocalizations.of(context);
    setState(() => _syncing = true);

    final data = await saveService.readAllForBackup();
    final ok = await cloudSync.backup(data);
    if (!context.mounted) return;
    setState(() => _syncing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? t.settingsBackupUpToDateSnack : t.settingsBackupFailedSnack),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Prévient le joueur qu'une sauvegarde cloud vient d'être rapatriée en
  /// local et qu'un redémarrage complet de l'app est nécessaire pour la
  /// voir apparaître (choix délibéré : plus sûr qu'un rechargement à chaud
  /// des 6 états en mémoire).
  /// Continent (étude § 4.4) : après une restauration Google, la carte reprend
  /// la sauvegarde restaurée. Une sauvegarde venue d'une v1 (sans carte)
  /// relance la reprise de la progression v1 sur les données restaurées.
  Future<void> _reloadContinent(BuildContext context) async {
    final MapProgress progress;
    final ContinentGame continent;
    try {
      progress = context.read<MapProgress>();
      continent = context.read<ContinentGame>();
    } catch (_) {
      return; // écran ouvert sans carte (tests)
    }
    final game = context.read<GameState>();
    await progress.reloadFromSave();
    if (progress.v1Migrated) return;
    try {
      final data = await continent.ensureLoaded(rootBundle);
      await runV1Reprise(game: game, progress: progress, data: data, analytics: game.analytics);
    } catch (_) {
      // Données de la carte illisibles : la reprise se fera au prochain lancement.
    }
  }

  Future<void> _showRestoreDialog(BuildContext context) async {
    final settings = context.read<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: colors.bgPanel2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.settingsRestoreTitle, textAlign: TextAlign.center, style: AppTextStyles.display(size: 18, color: AppColors.gold)),
              const SizedBox(height: 12),
              Text(
                t.settingsRestoreBody,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 13, color: colors.cream).copyWith(height: 1.5),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(t.settingsUnderstood, style: AppTextStyles.display(size: 15, color: colors.cream)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ouvre le formulaire RGPD de gestion des options de confidentialité des
  /// pubs (exigence Google UMP) — ou informe le joueur que ce n'est pas
  /// requis pour sa région si c'est le cas.
  Future<void> _onShowPrivacyOptions(BuildContext context) async {
    final adService = context.read<GameState>().adService;
    final required = await adService.privacyOptionsRequired;
    if (!context.mounted) return;
    if (!required) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsNoPrivacyNeeded), duration: const Duration(seconds: 2)),
      );
      return;
    }
    await adService.showPrivacyOptionsForm();
  }

  /// Double confirmation avant d'effacer la progression : une action
  /// destructive et irréversible ne doit jamais dépendre d'un seul tap.
  Future<void> _confirmReset(BuildContext context) async {
    final settings = context.read<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);

    Future<bool> ask(String title, String body, String confirmLabel) async {
      final result = await showDialog<bool>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: colors.bgPanel2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, textAlign: TextAlign.center, style: AppTextStyles.display(size: 18, color: AppColors.crimsonBright)),
                const SizedBox(height: 12),
                Text(body, textAlign: TextAlign.center, style: AppTextStyles.body(size: 13, color: colors.cream).copyWith(height: 1.5)),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(t.settingsCancel, style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: colors.muted)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.crimson),
                        onPressed: () => Navigator.of(context).pop(true),
                        child: Text(confirmLabel, style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: colors.cream)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      return result ?? false;
    }

    if (!context.mounted) return;
    final first = await ask(
      t.settingsResetConfirm1Title,
      t.settingsResetConfirm1Body,
      t.settingsResetConfirm1Cta,
    );
    if (!first || !context.mounted) return;

    final second = await ask(
      t.settingsResetConfirm2Title,
      t.settingsResetConfirm2Body,
      t.settingsResetConfirm2Cta,
    );
    if (!second || !context.mounted) return;

    await context.read<GameState>().resetProgress();
    // Plot Twisted 2 : la progression sur la carte du Continent repart aussi de zéro.
    if (context.mounted) {
      try {
        await context.read<MapProgress>().reset();
      } catch (_) {} // écran ouvert sans carte (tests)
    }
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _LanguageRow extends StatelessWidget {
  final AppColors colors;
  final AppSettings settings;
  final AppLocalizations t;
  const _LanguageRow({required this.colors, required this.settings, required this.t});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: Text(t.settingsLanguage, style: AppTextStyles.body(size: 13, color: colors.cream))),
          const SizedBox(width: 8),
          _SizeChip(
            label: t.settingsLanguageFrench,
            selected: settings.locale == 'fr',
            colors: colors,
            onTap: () => context.read<AppSettings>().setLocale('fr'),
          ),
          const SizedBox(width: 6),
          _SizeChip(
            label: t.settingsLanguageEnglish,
            selected: settings.locale == 'en',
            colors: colors,
            onTap: () => context.read<AppSettings>().setLocale('en'),
          ),
        ],
      ),
    );
  }
}

/// Tuiles mélangées ou clavier AZERTY/QWERTY pour placer les lettres (jeu
/// principal, énigme de la semaine, multijoueur).
class _InputModeRow extends StatelessWidget {
  final AppColors colors;
  final AppSettings settings;
  final AppLocalizations t;
  const _InputModeRow({required this.colors, required this.settings, required this.t});

  @override
  Widget build(BuildContext context) {
    final modes = [
      ('tiles', t.settingsInputTiles),
      ('azerty', t.settingsInputAzerty),
      ('qwerty', t.settingsInputQwerty),
    ];
    // Titre au-dessus, trois choix en dessous : sur une seule ligne, les
    // trois boutons débordaient sur les écrans étroits.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.settingsInputMode, style: AppTextStyles.body(size: 13, color: colors.cream)),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (mode, label) in modes)
                _SizeChip(
                  label: label,
                  selected: settings.inputMode == mode,
                  colors: colors,
                  onTap: () => context.read<AppSettings>().setInputMode(mode),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SizeSettingsRow extends StatelessWidget {
  final String label;
  final bool isLarge;
  final String smallLabel;
  final String largeLabel;
  final AppColors colors;
  final ValueChanged<bool> onChanged;
  const _SizeSettingsRow({
    required this.label, required this.isLarge, required this.smallLabel,
    required this.largeLabel, required this.colors, required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: Text(label, style: AppTextStyles.body(size: 13, color: colors.cream))),
          const SizedBox(width: 8),
          _SizeChip(label: smallLabel, selected: !isLarge, colors: colors, onTap: () => onChanged(false)),
          const SizedBox(width: 6),
          _SizeChip(label: largeLabel, selected: isLarge, colors: colors, onTap: () => onChanged(true)),
        ],
      ),
    );
  }
}

class _SizeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final AppColors colors;
  final VoidCallback onTap;
  const _SizeChip({required this.label, required this.selected, required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.crimson : colors.bgPanel,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? AppColors.crimson : AppColors.gold.withOpacity(0.3)),
        ),
        child: Text(label, style: AppTextStyles.body(size: 11, weight: FontWeight.w700, color: selected ? colors.cream : colors.muted)),
      ),
    );
  }
}

/// Lien texte compact (CGU / politique de confidentialité) — un TextButton
/// standard déborde sur les petits écrans à cause de son padding intégré
/// généreux (~16px de chaque côté) ; celui-ci le réduit au minimum tout en
/// gardant une zone tactile correcte.
class _LegalLink extends StatelessWidget {
  final String label;
  final AppColors colors;
  final VoidCallback onTap;
  const _LegalLink({super.key, required this.label, required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label, style: AppTextStyles.body(size: 11, color: colors.muted)),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final String label;
  final bool value;
  final AppColors colors;
  final ValueChanged<bool> onChanged;
  const _SettingsRow({required this.label, required this.value, required this.colors, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: AppTextStyles.body(size: 13, color: colors.cream))),
          Switch(value: value, onChanged: onChanged, activeColor: AppColors.crimson),
        ],
      ),
    );
  }
}

/// Rappel de l'énigme du jour (2.2.0) : le couper, le rallumer, changer son heure. Allumé, il remplace le rappel du
/// Défi de 18 h (une notification par jour au plus). Absent si l'énigme du jour n'est pas fournie (tests).
class _DailyReminderRow extends StatelessWidget {
  final AppColors colors;
  const _DailyReminderRow({required this.colors});

  Future<void> _set(BuildContext context, DailyRiddleState daily, {required bool on, int? hour}) async {
    final en = Localizations.localeOf(context).languageCode == 'en';
    final notifications = context.read<NotificationService?>();
    final game = context.read<GameState>();
    final defiDone = context.read<DefiState>().officielFaitAujourdhui;
    final messenger = ScaffoldMessenger.of(context);
    await daily.setReminder(on: on, hour: hour);
    final loc = en ? 'en' : 'fr';
    var blocked = false;
    if (on) {
      // Le téléphone refuse les notifications : l'interrupteur ne doit pas rester allumé pour rien.
      final granted = await notifications?.enableDailyRiddleReminder(locale: loc) ?? true;
      if (!granted) {
        blocked = true;
        await daily.setReminder(on: false, byPlayer: false);
        messenger.showSnackBar(SnackBar(
            key: const ValueKey('settingsReminderBlocked'),
            duration: const Duration(seconds: 6),
            content: Text(dailyReminderBlockedMessage(loc))));
      }
    } else {
      await notifications?.disableDailyRiddleReminder(locale: loc, defiFaitAujourdhui: defiDone, advent: game.advent);
    }
    game.analytics.logReminderOptin(accepted: on, hour: daily.reminderHour, place: 'settings', systemBlocked: blocked);
  }

  @override
  Widget build(BuildContext context) {
    final daily = context.watch<DailyRiddleState?>();
    if (daily == null || !daily.loaded) return const SizedBox.shrink();
    final en = Localizations.localeOf(context).languageCode == 'en';
    String h(int x) => en ? (x == 12 ? '12 PM' : (x < 12 ? '$x AM' : '${x - 12} PM')) : '$x h';
    return Column(
      key: const ValueKey('settingsDailyReminder'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsRow(
          label: en ? '🔔 Daily riddle reminder' : "🔔 Rappel de l'énigme du jour",
          colors: colors,
          value: daily.reminderOn,
          onChanged: (on) => _set(context, daily, on: on),
        ),
        if (daily.reminderOn)
          Wrap(
            spacing: 6,
            children: [
              for (final x in kDailyReminderHours)
                ChoiceChip(
                  key: ValueKey('settingsDailyHour$x'),
                  label: Text(h(x)),
                  selected: daily.reminderHour == x,
                  showCheckmark: false,
                  onSelected: (_) => _set(context, daily, on: true, hour: x),
                ),
            ],
          ),
      ],
    );
  }
}

// Liaison du compte Google puis restauration depuis les Réglages, sans Firebase : un faux compte en ligne, de faux
// rappels, et les vrais états du jeu d'un téléphone (« B ») dont le disque est simulé.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/screens/settings_screen.dart';
import 'package:cine_devinette/services/advent_calendar.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/cloud_backup_codec.dart';
import 'package:cine_devinette/services/cloud_sync_service.dart';
import 'package:cine_devinette/services/daily_riddle_state.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/multiplayer_matchmaking_service.dart';
import 'package:cine_devinette/services/multiplayer_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/notification_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/streak_state.dart';

/// Le compte Google et sa copie en ligne, sans Firebase. Seuls le choix du compte et les deux accès à Firestore sont
/// simulés : `backup()` et `restore()` sont ceux du vrai service.
class FakeGoogleCloud extends CloudSyncService {
  bool linked = false;

  /// Ce que donne le choix du compte.
  AccountLinkResult linkResult = AccountLinkResult.restoredExisting;

  /// Le document Firestore du compte, dans la forme envoyée ; null : aucune copie.
  Map<String, dynamic>? remote;

  /// Les documents envoyés par `backup()`.
  final List<Map<String, dynamic>> sent = [];

  /// Appelée pendant la lecture de la copie, le compte déjà lié : pour simuler ce qui arrive pendant la roue d'attente.
  Future<void> Function()? duringFetch;

  @override
  bool get isLinked => linked;

  @override
  String? get linkedEmail => linked ? 'bob@example.com' : null;

  @override
  Future<AccountLinkResult> connectGoogleAccount() async {
    if (linkResult == AccountLinkResult.linkedNew || linkResult == AccountLinkResult.restoredExisting) linked = true;
    return linkResult;
  }

  @override
  Future<Map<String, dynamic>?> fetchBackupDocument() async {
    await duringFetch?.call();
    return remote;
  }

  @override
  Future<bool> sendBackupDocument(Map<String, dynamic> document) async {
    sent.add(document);
    remote = document;
    return true;
  }
}

/// Les rappels, sans le téléphone : note ce que vaut le rappel de l'énigme du jour chaque fois qu'ils sont reposés
/// (null : c'est le rappel du Défi qui est posé).
class FakeReminders extends NotificationService {
  final List<({int hour, bool solvedToday, int streak})?> reposed = [];

  @override
  Future<void> refreshOnResume(
      {required String locale, required AdventCalendar advent, bool defiFaitAujourdhui = false}) async {
    reposed.add(dailyRiddleReminder?.call());
  }
}

/// Le document Firestore laissé par un autre téléphone (« A ») : une partie commencée et, si [dailyDays] > 0, autant
/// d'énigmes du jour trouvées d'affilée jusqu'à [now] compris, avec le rappel réglé sur [reminderHour] (null : jamais
/// répondu). Écrit par les vraies classes d'état, sur un disque simulé qui est vidé ensuite.
Future<Map<String, dynamic>> phoneADocument({required DateTime now, int dailyDays = 0, int? reminderHour}) async {
  SharedPreferences.setMockInitialValues({});
  final save = SaveService();
  final settings = AppSettings(saveService: save);
  final game = GameState(adService: NoAdService(), saveService: save, settings: settings)
    ..grantJokers(reveal: 7, hint: 2)
    ..enterWorld(3)
    ..loadPuzzle();
  game.onLetterTap(game.pool.first);
  await game.flushSave();
  game.dispose();
  await save.saveSettings(settings.toJson());
  if (dailyDays > 0) {
    var clock = now;
    final daily = DailyRiddleState(saveService: save, clock: () => clock);
    await daily.load();
    for (var back = dailyDays - 1; back >= 0; back--) {
      clock = now.subtract(Duration(days: back));
      await daily.solve(daily.today);
    }
    if (reminderHour != null) await daily.answerReminder(accepted: true, hour: reminderHour);
  }
  final document = encodeBackupForFirestore(await save.readAllForBackup());
  SharedPreferences.setMockInitialValues({});
  return document;
}

/// Le téléphone « B » : ses états en mémoire, comme main.dart les construit, et l'écran des Réglages.
class RestoreHarness {
  RestoreHarness({required this.now});

  /// L'heure du téléphone (réglable).
  DateTime now;

  final save = SaveService();
  late final settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false;
  late final game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  late final enigme = EnigmeState(saveService: save, settings: settings);
  late final defi = DefiState(saveService: save);
  late final multiplayer =
      MultiplayerState(saveService: save, matchmaking: MultiplayerMatchmakingService(), settings: settings);
  late final streak = StreakState(saveService: save);
  late final daily = DailyRiddleState(saveService: save, clock: () => now);
  final cloud = FakeGoogleCloud();
  final reminders = FakeReminders();

  /// Lancement de l'appli : états lus sur le disque, rappel branché comme dans main.dart.
  Future<void> launch() async {
    await daily.load();
    reminders.dailyRiddleReminder = () => daily.reminderOn
        ? (hour: daily.reminderHour, solvedToday: daily.solvedToday, streak: daily.currentStreak)
        : null;
  }

  /// La mise en arrière-plan telle que main.dart la fait (didChangeAppLifecycleState) : écriture immédiate des états,
  /// puis sauvegarde en ligne si un compte est lié.
  Future<void> background() async {
    game.flushSave();
    enigme.flushSave();
    defi.flushSave();
    multiplayer.flushSave();
    if (cloud.isLinked) await save.readAllForBackup().then(cloud.backup);
  }

  /// L'accueil, avec un bouton qui ouvre les Réglages comme la carte le fait (fenêtre refermable).
  Widget app() => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider.value(value: enigme),
          ChangeNotifierProvider.value(value: defi),
          ChangeNotifierProvider.value(value: multiplayer),
          ChangeNotifierProvider.value(value: streak),
          ChangeNotifierProvider.value(value: daily),
          Provider<NotificationService>.value(value: reminders),
          Provider.value(value: save),
          Provider<CloudSyncService>.value(value: cloud),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const ValueKey('openSettings'),
                  onPressed: () => showDialog<void>(context: context, builder: (_) => const SettingsScreen()),
                  child: const Text('Réglages'),
                ),
              ),
            ),
          ),
        ),
      );

  /// Affiche l'accueil, ouvre les Réglages et touche « Sauvegarder avec Google ». Au retour, le choix du compte et
  /// tout ce qui le suit sans attendre (lecture de la copie, écriture, rechargement) sont faits.
  Future<void> linkGoogle(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(game.dispose);
    await tester.pumpWidget(app());
    await tester.tap(find.byKey(const ValueKey('openSettings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('🔗 Sauvegarder avec Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🔗 Sauvegarder avec Google'));
    // La roue d'attente tourne tant que la fenêtre « Progression restaurée » est ouverte : pas de pumpAndSettle.
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Ferme la fenêtre « Progression restaurée », puis laisse partir les écritures différées (600 ms) des états.
  Future<void> closeRestoreDialog(WidgetTester tester) async {
    await tester.tap(find.text('COMPRIS'));
    await tester.pumpAndSettle();
    await settle(tester);
  }

  /// Laisse partir les écritures différées (600 ms) des états rechargés.
  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(seconds: 1));
}

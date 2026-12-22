import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform, visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'advent_calendar.dart';

/// Rappels locaux — jamais de serveur, purement basés sur le calendrier
/// déterministe des modes "Défi du jour" (chaque jour) et "L'énigme de la
/// semaine" (chaque lundi). Le jeu principal et le Multijoueur n'en ont pas
/// pour l'instant : les autres modes suffisent à faire revenir le joueur, et
/// pour le Multijoueur l'idée retenue ("ton temps vient d'être battu,
/// revanche ?") suppose d'enregistrer les parties, ce qui n'est pas encore
/// fait. Jamais bloquant : toute erreur (plateforme non supportée,
/// permission refusée...) est silencieusement absorbée.
class NotificationService {
  static const String _channelId = 'rappels';
  static const String _channelName = 'Rappels de jeu';
  static const String _channelDescription = "Rappels pour Défi du jour et L'énigme de la semaine";

  static const int _idDefiDuJour = 1;
  static const int _idEnigmeSemaine = 2;

  /// Anciens identifiants du rappel de l'énigme du jour (2.2.0 d'essai : une notification datée + une répétée, ce
  /// qui sonnait en double et le jour même d'une énigme trouvée). Annulés chez les joueurs qui mettent à jour.
  static const int _idEnigmeDuJourAncien = 3;
  static const int _idEnigmeDuJourSuiteAncien = 4;

  /// Rappel de l'énigme du jour (2.2.0) : des rappels UNIQUES et datés, un par jour sur [dailyRiddleAhead] jours, aux
  /// identifiants 30 à 43 (jour d'avance k = identifiant 30 + k). Jamais de répétition : le plugin jette la date d'une
  /// notification répétée et la rejoue chaque jour à l'heure, énigme trouvée ou non.
  static const int _idEnigmeDuJourBase = 30;
  static const int dailyRiddleAhead = 14;

  /// Le rappel de l'énigme du jour tel que le joueur l'a choisi, lu au moment de planifier : null tant qu'il ne l'a
  /// pas accepté (ou s'il l'a coupé). Accepté, il REMPLACE le rappel du Défi de 18 h : jamais deux notifications le
  /// même jour. Branché par main.dart sur DailyRiddleState.
  ({int hour, bool solvedToday, int streak})? Function()? dailyRiddleReminder;

  ({int hour, bool solvedToday, int streak})? get _daily => dailyRiddleReminder?.call();

  /// Le joueur a coupé le rappel de l'énigme du jour dans les Paramètres : le Défi de 18 h ne revient pas (couper
  /// veut dire couper). Faux tant qu'il n'a jamais répondu à la proposition (comportement d'avant : le Défi reste).
  bool Function()? dailyRiddleReminderCut;

  bool get _dailyCut => dailyRiddleReminderCut?.call() ?? false;

  /// Plus grand numéro de case de l'Avent (id = 100 + jour) : de quoi les annuler toutes sans le calendrier.
  static const int _adventMaxDay = 25;

  /// Rappels du calendrier de l'Avent : un par case, id = base + jour.
  static const int _idAventBase = 100;

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// L'heure du téléphone (remplaçable par les tests).
  final DateTime Function() _clock;

  NotificationService({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  /// Les poses du rappel de l'énigme du jour passent l'une après l'autre : deux reposes qui se croisent (retour au
  /// premier plan + énigme trouvée) laisseraient sinon un rappel périmé.
  Future<void> _dailyQueue = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() job) {
    final done = _dailyQueue.then((_) => job());
    _dailyQueue = done.then((_) {}, onError: (_) {});
    return done;
  }

  /// Charge utile des rappels de l'énigme du jour : les toucher ouvre l'énigme du jour.
  static const String dailyReminderPayload = 'daily';

  void Function({required bool cold})? _openDailyHandler;
  bool? _pendingOpenCold;

  /// L'interface qui ouvre l'énigme du jour quand le joueur touche un rappel (lancement à froid ou appli ouverte).
  /// Une demande arrivée avant que l'interface soit prête attend ici.
  set onOpenDaily(void Function({required bool cold})? handler) {
    _openDailyHandler = handler;
    final cold = _pendingOpenCold;
    if (handler != null && cold != null) {
      _pendingOpenCold = null;
      handler(cold: cold);
    }
  }

  void Function({required bool cold})? get onOpenDaily => _openDailyHandler;

  /// Un rappel touché : seuls ceux de l'énigme du jour mènent quelque part.
  @visibleForTesting
  void handleNotificationPayload(String? payload, {required bool cold}) {
    if (payload != dailyReminderPayload) return;
    final h = _openDailyHandler;
    if (h == null) {
      _pendingOpenCold = cold;
    } else {
      h(cold: cold);
    }
  }

  bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (!_supported || _initialized) return;
    try {
      tzdata.initializeTimeZones();
      // Silhouette blanche (res/drawable/ic_stat_clap.xml), jamais l'icône en
      // couleur du jeu : Android la peint en rond blanc dans le volet.
      const androidInit = AndroidInitializationSettings('ic_stat_clap');
      const iosInit = DarwinInitializationSettings();
      await _plugin.initialize(
        settings: const InitializationSettings(android: androidInit, iOS: iosInit),
        // Appli déjà ouverte (ou en arrière-plan) : le joueur touche un rappel de l'énigme du jour.
        onDidReceiveNotificationResponse: (response) => handleNotificationPayload(response.payload, cold: false),
      );
      _initialized = true;
      // Appli fermée : c'est le rappel touché qui l'a lancée.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        handleNotificationPayload(launch?.notificationResponse?.payload, cold: true);
      }
    } catch (_) {
      // Jamais bloquant pour le démarrage de l'app.
    }
  }

  /// Demande la permission, puis planifie tous les rappels (Défi du jour,
  /// énigme de la semaine, cases de l'Avent). Au lancement pour un joueur
  /// existant ; à la fin du tutoriel pour un nouveau joueur (1.0.16 : jamais
  /// de demande système pendant la prise en main, c'est le rendez-vous du
  /// lendemain). Sans effet si la permission est refusée.
  Future<void> askAndSchedule({required String locale, required AdventCalendar advent, bool defiFaitAujourdhui = false}) async {
    await init();
    final granted = await requestPermission();
    if (!granted) return;
    remindersArmed = true;
    await _scheduleAll(locale: locale, defiFaitAujourdhui: defiFaitAujourdhui, advent: advent);
  }

  /// Tous les rappels quotidiens, d'un seul tenant (les poses passent l'une après l'autre).
  ///
  /// « Une par jour, pas plus » : avec le rappel de l'énigme du jour, ni le Défi de 18 h, ni l'énigme de la semaine,
  /// ni les cases de l'Avent ne sont posés (ils sont annulés). Sans lui : le Défi de 18 h, sauf si le joueur a coupé le
  /// rappel de l'énigme du jour dans les Paramètres (couper veut dire couper), puis la semaine et l'Avent comme
  /// avant. Sans [advent] (appelant qui ne connaît pas le calendrier), la semaine et l'Avent ne sont pas touchés
  /// quand le rappel est coupé.
  Future<void> _scheduleAll({required String locale, required bool defiFaitAujourdhui, AdventCalendar? advent}) =>
      _serial(() async {
        final daily = _daily;
        if (daily != null) {
          await cancelReminder(_idDefiDuJour);
          await _scheduleDailyRiddle(daily, locale: locale);
          await cancelReminder(_idEnigmeSemaine);
          for (var d = 1; d <= _adventMaxDay; d++) {
            await cancelReminder(_idAventBase + d);
          }
          return;
        }
        await _cancelDailyRiddle();
        if (_dailyCut) {
          await cancelReminder(_idDefiDuJour);
        } else {
          await scheduleDailyDefiReminder(locale: locale, sauterAujourdhui: defiFaitAujourdhui);
        }
        if (advent != null) {
          await scheduleWeeklyEnigmeReminder(locale: locale);
          await scheduleAdventReminders(advent.reminderTimes(), locale: locale);
        }
      });

  /// Le joueur accepte le rappel de l'énigme du jour (ou le rallume dans les Réglages) : permission, puis rappel posé
  /// à la place des autres rappels quotidiens. Faux si la permission est refusée (rien n'est posé).
  Future<bool> enableDailyRiddleReminder({required String locale}) async {
    await init();
    if (!await requestPermission()) return false;
    remindersArmed = true;
    await _scheduleAll(locale: locale, defiFaitAujourdhui: false);
    return true;
  }

  /// Rappel de l'énigme du jour coupé (Paramètres) : plus aucun rappel quotidien (le Défi de 18 h ne revient pas),
  /// l'énigme de la semaine et l'Avent redeviennent ce qu'ils étaient.
  Future<void> disableDailyRiddleReminder({required String locale, bool defiFaitAujourdhui = false, AdventCalendar? advent}) async {
    if (!remindersArmed) {
      await _serial(_cancelDailyRiddle);
      return;
    }
    await _scheduleAll(locale: locale, defiFaitAujourdhui: defiFaitAujourdhui, advent: advent);
  }

  /// L'énigme du jour vient d'être trouvée (ou l'heure a changé) : les rappels sont reposés, à partir de demain si
  /// celle d'aujourd'hui est trouvée.
  Future<void> refreshDailyRiddleReminder({required String locale}) => _serial(() async {
        final daily = _daily;
        if (!remindersArmed || daily == null) return;
        await _scheduleDailyRiddle(daily, locale: locale);
      });

  Future<void> _cancelDailyRiddle() async {
    await cancelReminder(_idEnigmeDuJourAncien);
    await cancelReminder(_idEnigmeDuJourSuiteAncien);
    for (var k = 0; k < dailyRiddleAhead; k++) {
      await cancelReminder(_idEnigmeDuJourBase + k);
    }
  }

  /// Annule les rappels de l'énigme du jour déjà posés, puis pose ceux des [dailyRiddleAhead] prochains jours : le
  /// premier avec la série du joueur, les suivants sans chiffre (une série écrite d'avance serait fausse le jour venu).
  Future<void> _scheduleDailyRiddle(({int hour, bool solvedToday, int streak}) daily, {required String locale}) async {
    if (!_supported) return;
    await _cancelDailyRiddle();
    final slots = dailyRiddleSlots(_clock(), hour: daily.hour, solvedToday: daily.solvedToday);
    for (var i = 0; i < slots.length; i++) {
      final texts = dailyRiddleTexts(locale, i == 0 ? daily.streak : 0);
      await postDailyRiddleReminder(
          id: _idEnigmeDuJourBase + slots[i].dayOffset, title: texts.title, body: texts.body, when: slots[i].when);
    }
  }

  /// Les rappels à poser : un par jour de calendrier à [hour] h locale, aujourd'hui compris seulement si l'énigme
  /// n'est pas trouvée et que l'heure n'est pas passée. Jours calculés en date de calendrier (`DateTime(a, m, j + k,
  /// heure)`), jamais en ajoutant 24 h : un changement d'heure ne décale pas le rappel.
  @visibleForTesting
  static List<({int dayOffset, DateTime when})> dailyRiddleSlots(DateTime now, {required int hour, required bool solvedToday}) {
    final out = <({int dayOffset, DateTime when})>[];
    for (var k = 0; k < dailyRiddleAhead; k++) {
      final when = DateTime(now.year, now.month, now.day + k, hour);
      if (k == 0 && (solvedToday || !when.isAfter(now))) continue;
      out.add((dayOffset: k, when: when));
    }
    return out;
  }

  /// Pose UN rappel unique daté (jamais répété). Séparé pour que les tests relèvent la liste des rappels posés.
  @visibleForTesting
  Future<void> postDailyRiddleReminder(
      {required int id, required String title, required String body, required DateTime when}) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        payload: dailyReminderPayload,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {}
  }

  /// Textes du rappel de l'énigme du jour (maquette du 21/12) ; la série seulement si elle compte au moins un jour.
  @visibleForTesting
  static ({String title, String body}) dailyRiddleTexts(String locale, int streak) {
    final en = locale == 'en';
    final title = en ? "🎬 Today's riddle is waiting" : "🎬 L'énigme du jour t'attend";
    if (streak <= 0) {
      return (title: title, body: en ? 'Same riddle for everyone. Takes 30 seconds.' : 'La même pour tous les joueurs. 30 secondes.');
    }
    return (
      title: title,
      body: en ? '🔥 Your streak: $streak ${streak == 1 ? 'day' : 'days'}.' : '🔥 Ta série : $streak ${streak == 1 ? 'jour' : 'jours'}.'
    );
  }

  /// Vrai une fois la permission accordée et les rappels posés. Tant qu'il est
  /// faux (nouveau joueur avant la fin du tutoriel, permission refusée), la
  /// reprise ne crée aucun rappel.
  bool remindersArmed = false;

  /// Notifications encore autorisées dans les réglages du téléphone ? (Un
  /// joueur qui les a coupées ne voit jamais un rappel recréé.)
  Future<bool> notificationsEnabled() async {
    if (!_supported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _plugin
                .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
                ?.areNotificationsEnabled() ??
            false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Annule un rappel par son identifiant.
  Future<void> cancelReminder(int id) async {
    if (!_supported) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// Retour au premier plan (`AppLifecycleState.resumed`) : sur Android 11, une
  /// alarme inexacte peut partir jusqu'à 75 % du délai restant en retard (un
  /// rappel de 18 h posé à 13 h 42 peut sortir à 21 h 13 ; Android 12+ limite
  /// à 1 h). On annule puis repose les mêmes rappels (mêmes identifiants,
  /// même heure, même mode inexact) pour que le délai restant soit court.
  /// Ne fait rien si les rappels n'ont pas été armés (tutoriel en cours,
  /// permission refusée) ou si le joueur les a coupés.
  Future<void> refreshOnResume({required String locale, required AdventCalendar advent, bool defiFaitAujourdhui = false}) async {
    if (!remindersArmed) return;
    if (!await notificationsEnabled()) {
      remindersArmed = false;
      return;
    }
    final advents = advent.reminderTimes();
    await cancelReminder(_idDefiDuJour);
    await cancelReminder(_idEnigmeSemaine);
    for (final day in advents.keys) {
      await cancelReminder(_idAventBase + day);
    }
    await _scheduleAll(locale: locale, defiFaitAujourdhui: defiFaitAujourdhui, advent: advent);
  }

  /// Demande la permission d'envoyer des notifications (obligatoire à partir
  /// d'Android 13). Retourne `false` si refusée, non supportée, ou en cas
  /// d'erreur — l'appelant doit alors simplement s'abstenir de planifier.
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
        return granted ?? false;
      }
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  NotificationDetails get _details => const NotificationDetails(
        android: AndroidNotificationDetails(_channelId, _channelName,
            channelDescription: _channelDescription, importance: Importance.defaultImportance),
        iOS: DarwinNotificationDetails(),
      );

  /// Planifie (ou replanifie) le rappel quotidien de Défi du jour, chaque
  /// jour à [heure]h locale. Idempotent — à rappeler à chaque démarrage de
  /// l'app plutôt que de dépendre de la persistance des alarmes après un
  /// redémarrage du téléphone (non garantie sans receiver natif dédié).
  ///
  /// [sauterAujourdhui] : le défi officiel du jour est déjà terminé, le
  /// premier rappel est posé demain (la répétition quotidienne suit). Sans
  /// ça, un joueur qui jouait le matin recevait quand même « Un nouveau défi
  /// t'attend » à 18 h (retour d'un testeur, 23/11).
  Future<void> scheduleDailyDefiReminder({int heure = 18, String locale = 'fr', bool sauterAujourdhui = false}) async {
    if (!_supported) return;
    try {
      await _plugin.zonedSchedule(
        id: _idDefiDuJour,
        title: locale == 'en' ? '🎯 Daily Challenge' : '🎯 Défi du jour',
        body: locale == 'en'
            ? "A new challenge awaits — come give it a try!"
            : "Un nouveau défi t'attend — viens le tenter !",
        scheduledDate: _prochaineOccurrence(heure: heure, apresAujourdhui: sauterAujourdhui),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  /// Planifie (ou replanifie) le rappel hebdomadaire de L'énigme de la
  /// semaine, chaque lundi à [heure]h locale.
  Future<void> scheduleWeeklyEnigmeReminder({int heure = 9, String locale = 'fr'}) async {
    if (!_supported) return;
    try {
      await _plugin.zonedSchedule(
        id: _idEnigmeSemaine,
        title: locale == 'en' ? '🧩 The Weekly Puzzle has started' : "🧩 L'énigme de la semaine a commencé",
        body: locale == 'en'
            ? 'A new puzzle awaits you. Can you beat last week?'
            : 'Une nouvelle énigme vous attend. Ferez-vous mieux que la semaine dernière ?',
        scheduledDate: _prochaineOccurrence(heure: heure, jourSemaine: DateTime.monday),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    } catch (_) {}
  }

  /// Planifie (ou replanifie) les rappels du calendrier de l'Avent : un
  /// rappel unique (pas de répétition) par case, à la date donnée par
  /// [times] (jour de la case → heure locale du rappel, voir
  /// AdventCalendar.reminderTimes). Appelé seulement si la permission de
  /// notifier est accordée, comme les autres rappels.
  Future<void> scheduleAdventReminders(Map<int, DateTime> times, {String locale = 'fr'}) async {
    if (!_supported) return;
    for (final e in times.entries) {
      try {
        await _plugin.zonedSchedule(
          id: _idAventBase + e.key,
          title: locale == 'en' ? '🎄 Movie Advent Calendar' : "🎄 Calendrier de l'Avent ciné",
          body: locale == 'en' ? "Today's door is open 🎄" : 'La case du jour est ouverte 🎄',
          scheduledDate: tz.TZDateTime.from(e.value, tz.local),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (_) {}
    }
  }

  /// Annule le rappel de la case [day] (trouvée avant 18 h).
  Future<void> cancelAdventReminder(int day) async {
    if (!_supported) return;
    try {
      await _plugin.cancel(id: _idAventBase + day);
    } catch (_) {}
  }

  /// Prochaine occurrence future de [heure]h locale (aujourd'hui si pas
  /// encore passée, sinon le jour suivant), optionnellement calée sur un
  /// jour de la semaine précis ([jourSemaine], 1 = lundi comme [DateTime.monday]).
  ///
  /// Construit d'abord un [DateTime] "local" au sens de Dart (donc au fuseau
  /// réel de l'appareil), puis le convertit en [tz.TZDateTime] via `.from()`
  /// qui préserve l'instant absolu — peu importe que [tz.local] corresponde
  /// ou non au vrai fuseau de l'appareil (le paquet `timezone` ne le détecte
  /// pas tout seul et vaut UTC par défaut, ce qui décalerait l'heure si on
  /// construisait directement un TZDateTime dans ce fuseau).
  tz.TZDateTime _prochaineOccurrence({required int heure, int? jourSemaine, bool apresAujourdhui = false}) =>
      tz.TZDateTime.from(prochaineOccurrenceLocale(_clock(), heure: heure, jourSemaine: jourSemaine, apresAujourdhui: apresAujourdhui), tz.local);

  /// Le calcul, en heure locale de l'appareil, séparé pour les tests.
  /// [apresAujourdhui] (rappel quotidien seulement) : jamais aujourd'hui,
  /// même si l'heure n'est pas encore passée.
  @visibleForTesting
  static DateTime prochaineOccurrenceLocale(DateTime now, {required int heure, int? jourSemaine, bool apresAujourdhui = false}) {
    // Jours de calendrier (`DateTime(a, m, j + k, heure)`), jamais +24 h : la veille d'un changement d'heure, le
    // rappel du lendemain tomberait à une heure de décalage.
    DateTime jourSuivant(DateTime d, int n) => DateTime(d.year, d.month, d.day + n, heure);
    var candidat = DateTime(now.year, now.month, now.day, heure);
    if (jourSemaine != null) {
      while (candidat.weekday != jourSemaine) {
        candidat = jourSuivant(candidat, 1);
      }
    } else if (apresAujourdhui && !candidat.isBefore(now)) {
      candidat = jourSuivant(candidat, 1);
    }
    if (candidat.isBefore(now)) {
      candidat = jourSuivant(candidat, jourSemaine != null ? 7 : 1);
    }
    return candidat;
  }

  /// Le défi officiel du jour vient d'être terminé : le rappel de 18 h est
  /// reposé à partir de demain. Sans effet si les rappels ne sont pas armés.
  Future<void> reporterRappelDefi({required String locale}) async {
    // Rappel de l'énigme du jour accepté (ou coupé par le joueur) : il n'y a plus de rappel du Défi à reporter.
    if (!remindersArmed || _daily != null || _dailyCut) return;
    await cancelReminder(_idDefiDuJour);
    await scheduleDailyDefiReminder(locale: locale, sauterAujourdhui: true);
  }

}

// Rappel de l'énigme du jour : des rappels UNIQUES et datés (identifiants 30 à 43), jamais répétés. Un faux plugin
// tient la liste des rappels posés, comme le fait le téléphone (annuler retire, poser sur le même identifiant remplace).
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/advent_calendar.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cine_devinette/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePhoneNotifications extends NotificationService {
  FakePhoneNotifications({super.clock});

  /// Ce que le téléphone a en attente : identifiant -> (date locale, texte).
  final Map<int, ({DateTime when, String title, String body})> pending = {};
  final List<String> calls = [];
  bool grant = true;

  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => grant;
  @override
  Future<bool> notificationsEnabled() async => true;
  @override
  Future<void> cancelReminder(int id) async {
    pending.remove(id);
    calls.add('cancel:$id');
  }

  @override
  Future<void> postDailyRiddleReminder({required int id, required String title, required String body, required DateTime when}) async {
    // Un petit délai : les poses qui se croisent le montreraient.
    await Future<void>.delayed(Duration.zero);
    pending[id] = (when: when, title: title, body: body);
  }

  @override
  Future<void> scheduleDailyDefiReminder({int heure = 18, String locale = 'fr', bool sauterAujourdhui = false}) async =>
      calls.add(sauterAujourdhui ? 'defi-demain' : 'defi');
  @override
  Future<void> scheduleWeeklyEnigmeReminder({int heure = 9, String locale = 'fr'}) async => calls.add('enigme');
  @override
  Future<void> scheduleAdventReminders(Map<int, DateTime> times, {String locale = 'fr'}) async =>
      calls.add('advent:${times.length}');

  /// Les rappels de l'énigme du jour, par jour de calendrier.
  Map<DateTime, int> perDay() {
    final out = <DateTime, int>{};
    for (final p in pending.values) {
      final d = DateTime(p.when.year, p.when.month, p.when.day);
      out[d] = (out[d] ?? 0) + 1;
    }
    return out;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AdventCalendar advent;
  late DateTime now;
  late bool solved;
  late int streak;
  late int hour;
  late FakePhoneNotifications n;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final save = SaveService();
    advent = GameState(adService: AdService(), saveService: save, settings: AppSettings(saveService: save)).advent;
    now = DateTime(2026, 12, 22, 12, 0);
    solved = false;
    streak = 3;
    hour = 19;
    n = FakePhoneNotifications(clock: () => now)
      ..dailyRiddleReminder = (() => (hour: hour, solvedToday: solved, streak: streak));
  });

  Future<void> arm() => n.enableDailyRiddleReminder(locale: 'fr');

  test('non trouvée à midi, rappel à 19 h : exactement un rappel aujourd\'hui, avec la série', () async {
    await arm();
    final today = DateTime(2026, 12, 22);
    expect(n.perDay()[today], 1);
    final first = n.pending[30]!;
    expect(first.when, DateTime(2026, 12, 22, 19));
    expect(first.body, contains('🔥 Ta série : 3 jours'));
    // les suivants sont génériques (une série écrite d'avance serait fausse)
    for (var k = 1; k < NotificationService.dailyRiddleAhead; k++) {
      expect(n.pending[30 + k]!.body, isNot(contains('série')), reason: 'jour +$k');
    }
  });

  test('un rappel par jour sur 14 jours, jamais deux le même jour', () async {
    await arm();
    expect(n.pending.length, NotificationService.dailyRiddleAhead);
    expect(n.perDay().values.every((c) => c == 1), isTrue);
    expect(n.pending.keys.toSet(), {for (var k = 0; k < 14; k++) 30 + k});
  });

  test('énigme trouvée à midi + rappel à 19 h : rien ce jour-là, le premier est demain', () async {
    solved = true;
    await arm();
    expect(n.perDay()[DateTime(2026, 12, 22)], isNull);
    expect(n.pending.containsKey(30), isFalse);
    expect(n.pending[31]!.when, DateTime(2026, 12, 23, 19));
    expect(n.pending[31]!.body, startsWith('🔥 Ta série'), reason: 'le premier rappel cite la série');
    expect(n.perDay().values.every((c) => c == 1), isTrue);
  });

  test('trouvée après la pose : la reposition retire le rappel du jour', () async {
    await arm();
    expect(n.pending.containsKey(30), isTrue);
    solved = true;
    await n.refreshDailyRiddleReminder(locale: 'fr');
    expect(n.pending.containsKey(30), isFalse);
    expect(n.perDay()[DateTime(2026, 12, 22)], isNull);
  });

  test('heure déjà passée : pas de rappel aujourd\'hui', () async {
    now = DateTime(2026, 12, 22, 20, 30);
    await arm();
    expect(n.perDay()[DateTime(2026, 12, 22)], isNull);
    expect(n.pending[31]!.when, DateTime(2026, 12, 23, 19));
  });

  test('le lendemain, non trouvée : exactement un rappel ce jour-là', () async {
    await arm();
    now = DateTime(2026, 12, 23, 9, 0);
    solved = false;
    await n.refreshOnResume(locale: 'fr', advent: advent);
    expect(n.perDay()[DateTime(2026, 12, 23)], 1);
    expect(n.perDay().values.every((c) => c == 1), isTrue);
    expect(n.pending.length, NotificationService.dailyRiddleAhead);
  });

  test('reposé à chaque retour au premier plan : jamais de doublon', () async {
    await arm();
    for (var i = 0; i < 3; i++) {
      await n.refreshOnResume(locale: 'fr', advent: advent);
    }
    expect(n.pending.length, NotificationService.dailyRiddleAhead);
    expect(n.perDay().values.every((c) => c == 1), isTrue);
  });

  test('changement d\'heure (mars et octobre) : même heure locale chaque jour, jamais +24 h', () {
    for (final start in [DateTime(2027, 3, 20, 12), DateTime(2027, 10, 20, 12)]) {
      final slots = NotificationService.dailyRiddleSlots(start, hour: 19, solvedToday: false);
      expect(slots.length, NotificationService.dailyRiddleAhead);
      for (final s in slots) {
        expect(s.when.hour, 19, reason: '${s.when}');
        expect(s.when.minute, 0);
      }
      final days = slots.map((s) => DateTime(s.when.year, s.when.month, s.when.day)).toSet();
      expect(days.length, slots.length, reason: 'un rappel par jour de calendrier');
    }
    // le même calcul pour le Défi de 18 h
    final veille = DateTime(2027, 3, 27, 20);
    expect(NotificationService.prochaineOccurrenceLocale(veille, heure: 18).hour, 18);
  });

  test('les anciens identifiants 3 et 4 (rappel répété) sont annulés', () async {
    await arm();
    expect(n.calls, containsAll(['cancel:3', 'cancel:4']));
    // sans rappel de l'énigme du jour (coupé), ils le sont aussi
    n.calls.clear();
    n.dailyRiddleReminder = () => null;
    await n.refreshOnResume(locale: 'fr', advent: advent);
    expect(n.calls, containsAll(['cancel:3', 'cancel:4']));
  });

  test('deux reposes qui se croisent (retour au premier plan + énigme trouvée) : le résultat est celui de la dernière', () async {
    await arm();
    final a = n.refreshOnResume(locale: 'fr', advent: advent);
    solved = true;
    final b = n.refreshDailyRiddleReminder(locale: 'fr');
    await Future.wait([a, b]);
    expect(n.pending.containsKey(30), isFalse);
    expect(n.perDay().values.every((c) => c == 1), isTrue);
  });

  test('rappel coupé : tout est annulé', () async {
    await arm();
    n.dailyRiddleReminder = () => null;
    await n.disableDailyRiddleReminder(locale: 'fr');
    expect(n.pending, isEmpty);
  });
}

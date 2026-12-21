// Énigme du jour (2.2.0) : les choix encore ouverts, en un seul endroit.
//
// Maquette https://claude.ai/artifact/VwGSvgNpxDWbRh89GnV9Z3 : cinq questions posées à Damien le 21/12/2026. En attendant
// ses réponses, chaque valeur ci-dessous est la recommandation de la maquette (consigne de PT prime du 21/12) ; quand il
// aura répondu, on change la valeur ici.
import '../../models/joker.dart';
import 'daily_riddle.dart';

/// Question 1, le format : 4 titres au choix (recommandé). Les autres réponses possibles (la page d'énigme classique avec
/// ses jokers, un storyboard par jour) demandent un autre écran : à coder si Damien les choisit.
enum DailyFormat { qcm }

const DailyFormat kDailyFormat = DailyFormat.qcm;

/// Nombre de titres proposés (le bon + les pièges, tirés du même monde, jamais de la même saga).
const int kDailyChoices = 4;

/// Question 2, la source : la même énigme que la page web /plottwisted/jouer/ et les vidéos TikTok (recommandé), ou une
/// énigme propre à l'appli (même calendrier, décalé de [kDailyAppOnlyOffset] jours : jamais celle de la page le même
/// jour).
enum DailySource { webCalendar, appOnly }

const DailySource kDailySource = DailySource.webCalendar;
const int kDailyAppOnlyOffset = 135;

/// Question 3, la place : un bandeau en haut de la carte (recommandé). L'autre réponse (une île de plus autour du
/// continent) se code dans iles.json et islands.dart.
enum DailyPlace { banner }

const DailyPlace kDailyPlace = DailyPlace.banner;

/// Tant que l'énigme du jour n'est pas trouvée, l'appli s'ouvre sur le continent (et non sur la dernière région jouée),
/// pour que le bandeau se voie dès l'arrivée.
const bool kDailyHoldsLaunchOnContinent = true;

/// Question 4, la récompense : 1 joker par énigme (rattrapage compris) ; tous les 7 jours d'affilée, 3 jokers et 1 joker
/// rouge de plus (recommandé).
const DailyRewards kDailyRewards = DailyRewards();

/// Le joker du jour, tour à tour selon le numéro du jour ; le bonus de la semaine prend les suivants.
const List<JokerKind> kDailyJokerCycle = [
  JokerKind.hint,
  JokerKind.reveal,
  JokerKind.eliminate,
  JokerKind.actor,
  JokerKind.character,
];

/// Le joker du jour [day].
JokerKind dailyJokerOf(int day) => kDailyJokerCycle[day % kDailyJokerCycle.length];

/// Les jokers ordinaires d'une énigme trouvée, par sorte : le joker du jour, puis ceux du bonus de la semaine sur les
/// sortes suivantes du cycle. Les jokers rouges sont à part (DailySolve.redJokers).
Map<JokerKind, int> dailyJokerKinds(int day, DailySolve r, {DailyRewards rewards = kDailyRewards}) {
  final out = <JokerKind, int>{};
  final start = day % kDailyJokerCycle.length;
  for (var k = 0; k < r.jokers; k++) {
    final i = k < rewards.jokersPerRiddle ? start : start + 1 + (k - rewards.jokersPerRiddle);
    out.update(kDailyJokerCycle[i % kDailyJokerCycle.length], (v) => v + 1, ifAbsent: () => 1);
  }
  return out;
}

/// Question 5, le rappel : 19 h proposé d'abord (recommandé), et les autres heures au choix.
const int kDailyReminderDefaultHour = 19;
const List<int> kDailyReminderHours = [8, 12, 19, 21];

/// Ce que lit le joueur quand il dit « oui » au rappel mais que le téléphone refuse les notifications (le rappel
/// n'est alors pas posé et le réglage reste éteint).
String dailyReminderBlockedMessage(String locale) => locale == 'en'
    ? 'Notifications are turned off for Plot Twist(ed). Turn them on in your phone settings.'
    : 'Les notifications sont coupées pour Plot Twist(ed). Active-les dans les réglages du téléphone.';

// Rappel dès la 1re énigme du jour (voir daily_riddle_state_test.dart) et jokers de bienvenue d'un joueur NEUF
// (2.2.0, « premier quart d'heure ») : crédités une seule fois à la fin du tutoriel, nombre et type réglables à
// distance (Remote Config, embarqué 1/1/1), mesure `welcome_jokers` en texte, ligne du texte de fin de tutoriel.
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/models/joker.dart';
import 'package:cine_devinette/services/ad_service.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/remote_flags.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/welcome_jokers.dart';
import 'package:cine_devinette/services/welcome_offer.dart';
import 'package:cine_devinette/widgets/joker_style.dart';

class _FakeSource implements RemoteFlagSource {
  final Map<String, int> server;
  bool failFetch;
  bool fetched = false;
  _FakeSource({this.server = const {}, this.failFetch = false});

  @override
  Future<void> configure(Duration minimumFetchInterval) async {}
  @override
  Future<void> setDefaults(Map<String, dynamic> defaults) async {}
  @override
  Future<void> fetchAndActivate() async {
    if (failFetch) throw StateError('hors ligne');
    fetched = true;
  }

  @override
  bool getBool(String key) => RemoteFlags.defaults[key] as bool;
  @override
  int getInt(String key) => fetched && server.containsKey(key) ? server[key]! : RemoteFlags.defaults[key] as int;
}

late List<(String, Map<String, Object>)> _events;

void _solve(GameState g) {
  for (var i = 0; i < g.slots.length; i++) {
    final s = g.slots[i];
    if (s.isSpace || s.isAuto || g.guess[i] != null) continue;
    final tile = g.pool.firstWhere((t) => t.letter == s.char && !t.used && !t.eliminated);
    g.onLetterTap(tile);
  }
}

Future<GameState> _player({required bool fresh}) async {
  final save = SaveService();
  final settings = AppSettings(saveService: save);
  await settings.restore();
  if (fresh) settings.beginOnboarding();
  final ads = AdService();
  ads.adsHeld = settings.onboardingActive;
  final game = GameState(adService: ads, saveService: save, settings: settings, playSeconds: () => 60);
  await game.restore();
  return game;
}

/// Les 4 énigmes du tutoriel ; renvoie le dernier statut.
String _finishTutorial(GameState g) {
  g.enterWorld(0);
  g.startOnboardingMeasure();
  var status = '';
  for (var level = 1; level <= 4; level++) {
    g.loadPuzzle();
    _solve(g);
    expect(g.validate(), 'solved');
    status = g.advanceAfterSolve();
  }
  return status;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AnalyticsService.resetForTests();
    AnalyticsService.supportedOverride = true;
    _events = [];
    AnalyticsService.sender = (name, params) async => _events.add((name, params));
    AnalyticsService.consentDecided(true);
    WelcomeJokers.current = WelcomeJokers.embedded;
  });
  tearDown(() {
    AnalyticsService.resetForTests();
    WelcomeJokers.current = WelcomeJokers.embedded;
  });

  group('valeur embarquée et lecture tolérante', () {
    test('1 Révéler, 1 Éliminer, 1 Personnage par défaut ; trois clés Remote Config', () {
      expect(WelcomeJokers.embedded, const WelcomeJokers(reveal: 1, eliminate: 1, character: 1));
      expect(WelcomeJokers.current, WelcomeJokers.embedded);
      expect(RemoteFlags.defaults[RemoteFlags.welcomeJokersReveal], 1);
      expect(RemoteFlags.defaults[RemoteFlags.welcomeJokersEliminate], 1);
      expect(RemoteFlags.defaults[RemoteFlags.welcomeJokersCharacter], 1);
      expect(RemoteFlags.welcomeJokersReveal, 'welcome_jokers_reveal');
      expect(RemoteFlags.welcomeJokersEliminate, 'welcome_jokers_eliminate');
      expect(RemoteFlags.welcomeJokersCharacter, 'welcome_jokers_character');
    });

    test('valeurs absurdes : bornées de 0 à 5', () {
      final w = WelcomeJokers.tolerant(-3, 99, 2);
      expect((w.reveal, w.eliminate, w.character), (0, WelcomeJokers.maxEach, 2));
      expect(WelcomeJokers.tolerant(0, 0, 0).isEmpty, isTrue);
      expect(WelcomeJokers.embedded.entries, [(JokerKind.reveal, 1), (JokerKind.eliminate, 1), (JokerKind.character, 1)]);
    });

    test('première session hors ligne : valeurs embarquées ; une lecture reçue les remplace', () async {
      await loadRemoteFlags(WelcomeOffer(), source: _FakeSource(failFetch: true));
      expect(WelcomeJokers.current, WelcomeJokers.embedded);
      final source = _FakeSource(server: {
        RemoteFlags.welcomeJokersReveal: 2,
        RemoteFlags.welcomeJokersEliminate: 0,
        RemoteFlags.welcomeJokersCharacter: 7,
      });
      await loadRemoteFlags(WelcomeOffer(), source: source);
      expect(WelcomeJokers.current, const WelcomeJokers(reveal: 2, eliminate: 0, character: WelcomeJokers.maxEach));
    });
  });

  group('crédit à la fin du tutoriel', () {
    test('joueur neuf : 1 Révéler + 1 Éliminer + 1 Personnage, une fois, et un événement en texte', () async {
      final g = await _player(fresh: true);
      expect(_finishTutorial(g), 'tutorial-complete');
      expect(g.welcomeGift, WelcomeJokers.embedded);
      expect(g.revealCount, 2, reason: 'le Révéler du tutoriel + celui du cadeau');
      expect(g.eliminateCount, 1);
      expect(g.characterCount, 1);
      await Future<void>.delayed(Duration.zero);
      final ev = _events.where((e) => e.$1 == 'welcome_jokers').toList();
      expect(ev, hasLength(1));
      expect(ev.single.$2, {'reveal': '1', 'eliminate': '1', 'character': '1'});
    });

    test('réglage à distance 2 / 0 / 1 : crédité tel quel', () async {
      WelcomeJokers.current = const WelcomeJokers(reveal: 2, eliminate: 0, character: 1);
      final g = await _player(fresh: true);
      _finishTutorial(g);
      expect(g.revealCount, 3);
      expect(g.eliminateCount, 0);
      expect(g.characterCount, 1);
      await Future<void>.delayed(Duration.zero);
      expect(_events.where((e) => e.$1 == 'welcome_jokers').single.$2, {'reveal': '2', 'eliminate': '0', 'character': '1'});
    });

    test('réglage à 0 / 0 / 0 : aucun joker, aucun événement, aucune ligne', () async {
      WelcomeJokers.current = const WelcomeJokers(reveal: 0, eliminate: 0, character: 0);
      final g = await _player(fresh: true);
      _finishTutorial(g);
      expect(g.welcomeGift, isNull);
      expect(g.eliminateCount, 0);
      expect(g.characterCount, 0);
      await Future<void>.delayed(Duration.zero);
      expect(_events.where((e) => e.$1 == 'welcome_jokers'), isEmpty);
    });

    test('joueur qui n\'est pas neuf (pas de premier lancement) : rien', () async {
      final g = await _player(fresh: false);
      expect(_finishTutorial(g), 'tutorial-complete');
      expect(g.welcomeGift, isNull);
      expect(g.eliminateCount, 0);
      expect(g.characterCount, 0);
      await Future<void>.delayed(Duration.zero);
      expect(_events.where((e) => e.$1 == 'welcome_jokers'), isEmpty);
    });

    test('« J\'ai déjà joué » : rien non plus', () async {
      final g = await _player(fresh: true);
      g.enterWorld(0);
      g.loadPuzzle();
      g.skipOnboarding();
      expect(g.welcomeGift, isNull);
      expect(g.eliminateCount, 0);
    });
  });

  group('la ligne du texte de fin de tutoriel', () {
    test('FR et EN : 3 jokers, noms dans l\'ordre ; au singulier ; avec un nombre ; vide à 0', () async {
      final fr = await AppLocalizations.delegate.load(const Locale('fr'));
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(welcomeGiftLine(fr, WelcomeJokers.embedded), 'Cadeau de bienvenue : 3 jokers (Révéler, Éliminer, Personnage).');
      expect(welcomeGiftLine(en, WelcomeJokers.embedded), 'Welcome gift: 3 jokers (Reveal, Eliminate, Character).');
      expect(welcomeGiftLine(fr, const WelcomeJokers(reveal: 0, eliminate: 1, character: 0)),
          'Cadeau de bienvenue : 1 joker (Éliminer).');
      expect(welcomeGiftLine(en, const WelcomeJokers(reveal: 2, eliminate: 0, character: 1)),
          'Welcome gift: 3 jokers (2 × Reveal, Character).');
      expect(welcomeGiftLine(fr, const WelcomeJokers(reveal: 0, eliminate: 0, character: 0)), '');
    });
  });
}

// Constat F (relecture 2.2.0, constat 4) : l'interrupteur à distance est relu
// au retour au premier plan, avec un intervalle d'une heure ; la règle
// « 1re session = valeurs embarquées, éteint par défaut » est gardée.
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/services/remote_flags.dart';
import 'package:cine_devinette/services/welcome_offer.dart';

class _FakeSource implements RemoteFlagSource {
  bool serverOn = false;
  int serverZones = 3;
  bool failFetch = false;
  Duration? interval;
  int fetches = 0;
  // Valeurs activées sur l'appareil (aucune en première session).
  bool? activatedOn;
  int? activatedZones;

  @override
  Future<void> configure(Duration minimumFetchInterval) async => interval = minimumFetchInterval;
  @override
  Future<void> setDefaults(Map<String, dynamic> defaults) async {}
  @override
  Future<void> fetchAndActivate() async {
    fetches++;
    if (failFetch) throw StateError('hors ligne');
    activatedOn = serverOn;
    activatedZones = serverZones;
  }

  @override
  bool getBool(String key) => activatedOn ?? (RemoteFlags.defaults[key] as bool);
  @override
  int getInt(String key) => key == RemoteFlags.welcomeOfferAfterZones
      ? activatedZones ?? (RemoteFlags.defaults[key] as int)
      : RemoteFlags.defaults[key] as int; // les jokers de bienvenue : voir test/quart_heure_jokers_test.dart
}

void main() {
  test('intervalle d\'une heure ; éteint par défaut ; hors ligne en première session : éteint', () async {
    final offer = WelcomeOffer();
    final source = _FakeSource()..failFetch = true;
    await loadRemoteFlags(offer, source: source);
    expect(source.interval, const Duration(hours: 1));
    expect(offer.enabled, isFalse);
    expect(offer.afterZones, WelcomeOffer.defaultAfterZones);
  });

  test('retour au premier plan : un interrupteur allumé puis coupé agit sans lancement à froid', () async {
    final offer = WelcomeOffer();
    final source = _FakeSource()..serverOn = true;
    await loadRemoteFlags(offer, source: source); // lancement
    expect(offer.enabled, isTrue);

    source.serverOn = false; // Prime coupe l'offre (prix faux)
    await refreshRemoteFlags(offer, source: source); // retour au premier plan
    expect(offer.enabled, isFalse);
    expect(source.fetches, 2);

    source.serverOn = true;
    source.serverZones = 0;
    await refreshRemoteFlags(offer, source: source);
    expect(offer.enabled, isTrue);
    expect(offer.afterZones, 0);
  });

  test('une lecture en échec au retour ne rallume ni n\'éteint rien', () async {
    final offer = WelcomeOffer();
    final source = _FakeSource()..serverOn = true;
    await loadRemoteFlags(offer, source: source);
    source.failFetch = true;
    source.serverOn = false;
    await refreshRemoteFlags(offer, source: source);
    expect(offer.enabled, isTrue, reason: 'dernière valeur reçue gardée');
  });

  test('deux lectures en même temps : une seule', () async {
    final offer = WelcomeOffer();
    final source = _FakeSource();
    await Future.wait([loadRemoteFlags(offer, source: source), refreshRemoteFlags(offer, source: source)]);
    expect(source.fetches, 1);
  });
}

// Constat G (relecture 2.2.0, constat 10) : les jours sans pub temporaires
// sont bornés contre une horloge reculée ; le « sans pub » définitif, non.
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/services/no_ad_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('jours sans pub : valables, expirés, ou impossibles (horloge reculée)', () {
    final ads = NoAdService();
    final now = DateTime.now();
    ads.adFreeUntil = now.add(const Duration(days: 3));
    expect(ads.isCurrentlyAdFree, isTrue);
    ads.adFreeUntil = now.add(const Duration(days: 7, hours: 14)); // fuseau voyagé : tolérance d'un jour
    expect(ads.isCurrentlyAdFree, isTrue);
    ads.adFreeUntil = now.subtract(const Duration(minutes: 1));
    expect(ads.isCurrentlyAdFree, isFalse);
    // Horloge reculée d'un an : la date de fin dépasse tout ce qu'on vend.
    ads.adFreeUntil = now.add(const Duration(days: 365));
    expect(ads.isCurrentlyAdFree, isFalse);
    ads.adFreeUntil = now.add(const Duration(days: 9));
    expect(ads.isCurrentlyAdFree, isFalse);
    // Horloge remise à l'heure : la date n'a pas été effacée, le sans-pub revient.
    ads.adFreeUntil = now.add(const Duration(days: 2));
    expect(ads.isCurrentlyAdFree, isTrue);
  });

  test('le « sans pub » définitif ne dépend pas de la date', () {
    final ads = NoAdService()
      ..isAdFree = true
      ..adFreeUntil = DateTime.now().add(const Duration(days: 400));
    expect(ads.isCurrentlyAdFree, isTrue);
    ads.adFreeUntil = null;
    expect(ads.isCurrentlyAdFree, isTrue);
  });
}

// Constat H (relecture sauvegarde, constat 8) : un `shownAt` illisible ne
// fait pas perdre `owned`.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/services/welcome_offer.dart';


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shownAt illisible (texte, liste) : owned est quand même lu', () async {
    for (final bad in <Object?>['abc', [1, 2], {'a': 1}, true]) {
      final offer = WelcomeOffer(enabled: true);
      SharedPreferences.setMockInitialValues({
        WelcomeOffer.storageKey: jsonEncode({'v': 1, 'shownAt': bad, 'owned': true})
      });
      await offer.restore();
      expect(offer.owned, isTrue, reason: 'shownAt = $bad');
      expect(offer.shownAt, isNull, reason: 'shownAt = $bad');
      expect(offer.canShowWindow(productReady: true), isFalse);
    }
  });

  test('états normaux inchangés ; owned doit être exactement vrai', () async {
    final offer = WelcomeOffer(enabled: true);
    SharedPreferences.setMockInitialValues({
      WelcomeOffer.storageKey: jsonEncode({'v': 1, 'shownAt': 1800000000000, 'owned': false})
    });
    await offer.restore();
    expect(offer.owned, isFalse);
    expect(offer.shownAt, DateTime.fromMillisecondsSinceEpoch(1800000000000, isUtc: true));

    final strange = WelcomeOffer(enabled: true);
    SharedPreferences.setMockInitialValues({
      WelcomeOffer.storageKey: jsonEncode({'v': 1, 'shownAt': 'x', 'owned': 'true'})
    });
    await strange.restore();
    expect(strange.owned, isFalse, reason: 'une chaîne n\'est pas un « acheté »');
  });
}

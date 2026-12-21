// Offre de bienvenue dans la copie de secours en ligne (2.2.0). Chez Apple, le pack est un consommable (décision de
// PT prime du 22/12) : il ne revient jamais par « Restaurer les achats ». La limite « une seule fois » repose donc sur
// l'état sauvegardé du jeu, qui doit suivre le joueur d'un téléphone à l'autre et ne jamais oublier un achat.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/services/cloud_backup_codec.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/welcome_offer.dart';

final _shownA = DateTime.utc(2026, 12, 20, 10);
final _shownB = DateTime.utc(2026, 12, 21, 18);

Future<WelcomeOffer> _offerOnDisk() async {
  final offer = WelcomeOffer();
  await offer.restore();
  return offer;
}

void _phoneState({DateTime? shownAt, bool owned = false}) => SharedPreferences.setMockInitialValues({
      WelcomeOffer.storageKey: jsonEncode({'v': 1, 'shownAt': shownAt?.millisecondsSinceEpoch, 'owned': owned}),
    });

void main() {
  test('la section « offer » part dans la copie, et passe Firestore telle quelle', () async {
    SharedPreferences.setMockInitialValues({});
    final offer = WelcomeOffer()
      ..markShown(_shownA)
      ..markOwned();
    await offer.flushSave();
    final copy = await SaveService().readAllForBackup();
    expect(copy['offer'], {'v': 1, 'shownAt': _shownA.millisecondsSinceEpoch, 'owned': true});
    expect(decodeBackupFromFirestore(encodeBackupForFirestore(copy))['offer'], copy['offer']);
  });

  test('nouveau téléphone, offre vue plus tard et pas achetée : l\'achat de la copie et la 1re date l\'emportent',
      () async {
    _phoneState(shownAt: _shownB);
    await SaveService().writeAllFromBackup({
      'offer': {'v': 1, 'shownAt': _shownA.millisecondsSinceEpoch, 'owned': true},
    });
    final offer = await _offerOnDisk();
    expect((offer.owned, offer.shownAt), (true, _shownA));
    expect(offer.canShowWindow(productReady: true), isFalse);
  });

  test('achat fait sur ce téléphone, copie plus ancienne sans achat : l\'achat n\'est jamais oublié', () async {
    _phoneState(shownAt: _shownB, owned: true);
    await SaveService().writeAllFromBackup({
      'offer': {'v': 1, 'shownAt': null, 'owned': false},
    });
    final offer = await _offerOnDisk();
    expect((offer.owned, offer.shownAt), (true, _shownB));
  });

  test('copie sans section (version d\'avant) : l\'état de ce téléphone reste tel quel', () async {
    _phoneState(shownAt: _shownB, owned: true);
    await SaveService().writeAllFromBackup({'save': <String, dynamic>{}});
    final offer = await _offerOnDisk();
    expect((offer.owned, offer.shownAt), (true, _shownB));
  });

  test('ni copie ni état sur ce téléphone : rien n\'est écrit, l\'offre reste à découvrir', () async {
    SharedPreferences.setMockInitialValues({});
    await SaveService().writeAllFromBackup({'save': <String, dynamic>{}});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(WelcomeOffer.storageKey), isNull);
    final offer = await _offerOnDisk();
    expect((offer.owned, offer.shownAt), (false, null));
  });

  test('valeurs abîmées : jamais d\'erreur, un achat n\'est retenu que s\'il est sûr', () {
    expect(SaveService.mergeWelcomeOffer({'shownAt': 'x', 'owned': 'yes'}, {'shownAt': 5.0}),
        {'shownAt': 5, 'owned': false, 'v': 1});
    expect(SaveService.mergeWelcomeOffer(null, 'pas un objet'), {'v': 1, 'shownAt': null, 'owned': false});
    expect(SaveService.mergeWelcomeOffer(null, {'owned': true})['owned'], isTrue);
  });
}

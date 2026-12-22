// Constat C (relecture 2.2.0, constat 8) : un article inconnu de cette
// version n'est ni livré, ni acquitté, ni consommé, ni mémorisé : il reste
// en attente pour la version qui saura le livrer.
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/achats_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Android : article inconnu, neuf ou restauré : rien n\'est acquitté ni mémorisé', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final store = FakeStoreService();
    await store.handlePurchaseUpdates([
      androidPurchase('pack_du_futur', status: PurchaseStatus.purchased, orderId: 'GPA.70'),
      androidPurchase('pack_du_futur', orderId: 'GPA.71'),
    ]);
    expect(store.delivered, isEmpty);
    expect(store.restored, isEmpty);
    expect(store.acknowledged, isEmpty, reason: 'acquitter retirerait l\'achat à la version qui sait le livrer');
    expect(store.consumed, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('cine_devinette_processed_purchase_ids_v1') ?? const [], isEmpty);

    // La version qui connaît l'article le reçoit ensuite : livré, acquitté.
    await store.handlePurchaseUpdates([androidPurchase('welcome_pack', orderId: 'GPA.72')]);
    expect(store.delivered, ['welcome_pack']);
    expect(store.acknowledged, ['GPA.72']);
  });

  test('iPhone : article inconnu : la transaction n\'est pas terminée', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final store = FakeStoreService();
    await store.handlePurchaseUpdates([applePurchase('pack_du_futur', PurchaseStatus.purchased, id: 'ios-70')]);
    expect(store.delivered, isEmpty);
    expect(store.acknowledged, isEmpty);
  });
}

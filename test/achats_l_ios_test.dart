// Constat L : l'offre est un CONSOMMABLE chez Apple (plottwisted_welcome_pack).
// Le parcours iPhone de bout en bout : achat, livraison, transaction terminée,
// anti-doublon, plus de fenêtre ni de bandeau chez un propriétaire.
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/models/shop_item.dart';
import 'package:cine_devinette/services/welcome_offer.dart';

import 'support/achats_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('achat : buyNonConsumable (le plugin StoreKit envoie le même appel que buyConsumable), identifiant Apple', () async {
    final store = FakeStoreService()..ready(idOf: (i) => i.storeId);
    await store.buy(kWelcomePack);
    expect(store.boughtNonConsumable, ['plottwisted_welcome_pack']);
    expect(store.boughtConsumable, isEmpty);
  });

  test('livré une fois, transaction terminée ; revenue au lancement suivant : jamais relivrée, terminée à nouveau', () async {
    final store = FakeStoreService();
    await store.handlePurchaseUpdates([applePurchase('plottwisted_welcome_pack', PurchaseStatus.purchased, id: '2000001')]);
    expect(store.delivered, ['welcome_pack']);
    expect(store.acknowledged, ['2000001'], reason: 'terminée : StoreKit ne la représentera plus');

    // Tuée entre la livraison et la fin : au lancement, StoreKit la renvoie (Transaction.updates).
    final relaunch = FakeStoreService();
    await relaunch.init(); // relit la mémoire des achats traités, comme au lancement
    await relaunch.handlePurchaseUpdates([applePurchase('plottwisted_welcome_pack', PurchaseStatus.purchased, id: '2000001')]);
    expect(relaunch.delivered, isEmpty, reason: 'identifiant mémorisé');
    expect(relaunch.acknowledged, ['2000001']);
  });

  test('transaction à terminer qui échoue : rien n\'est relivré, pas d\'exception vers le flux', () async {
    final store = FakeStoreService()..ackFailures = 1;
    await store.handlePurchaseUpdates([applePurchase('plottwisted_welcome_pack', PurchaseStatus.purchased, id: '2000002')]);
    expect(store.delivered, ['welcome_pack']);
    await store.handlePurchaseUpdates([applePurchase('plottwisted_welcome_pack', PurchaseStatus.purchased, id: '2000002')]);
    expect(store.delivered, ['welcome_pack']);
    expect(store.acknowledged, ['2000002']);
  });

  test('un propriétaire ne revoit ni la fenêtre ni le bandeau ; un 2e paiement reste livré (vrai paiement)', () async {
    final offer = WelcomeOffer(enabled: true)..markShown(DateTime.now());
    expect(offer.remaining(DateTime.now(), productReady: true), isNotNull);
    offer.markOwned();
    expect(offer.canShowWindow(productReady: true), isFalse);
    expect(offer.remaining(DateTime.now(), productReady: true), isNull);

    // Un 2e achat (nouvelle transaction) est un paiement réel : il est livré, pas avalé.
    final store = FakeStoreService();
    await store.handlePurchaseUpdates([applePurchase('plottwisted_welcome_pack', PurchaseStatus.purchased, id: 'A')]);
    await store.handlePurchaseUpdates([applePurchase('plottwisted_welcome_pack', PurchaseStatus.purchased, id: 'B')]);
    expect(store.delivered, ['welcome_pack', 'welcome_pack']);
  });

  test('« Restaurer » sur iPhone ne rend pas l\'offre : le consommable n\'est pas un droit (rien ne revient)', () async {
    final store = FakeStoreService()..ready(idOf: (i) => i.storeId);
    store.restoreFeed = () => const []; // Transaction.currentEntitlements : aucun consommable
    await store.restore();
    expect(store.delivered, isEmpty);
    expect(store.restored, isEmpty);
  });
}

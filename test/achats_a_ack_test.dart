// Constat A (relecture 2.2.0, constat 5) : un acquittement Android qui
// échoue est retenté au retour au premier plan, sans jamais relivrer.
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/achats_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('acquittement refusé : livré une fois, puis acquitté au retour au premier plan, jamais relivré', () async {
    final store = FakeStoreService()..ackFailures = 1;
    await store.init();
    store.ready(idOf: (i) => i.storeId);
    final paid = androidPurchase('welcome_pack', status: PurchaseStatus.purchased, orderId: 'GPA.50');
    store.restoreFeed = () => [androidPurchase('welcome_pack', orderId: 'GPA.50')];

    await store.handlePurchaseUpdates([paid]);
    expect(store.delivered, ['welcome_pack']);
    expect(store.acknowledged, isEmpty, reason: 'le store a refusé');

    final restoresBefore = store.restoreCalls;
    await store.reloadIfNeeded(); // retour au premier plan
    expect(store.restoreCalls, restoresBefore + 1, reason: 'la restauration ramène l\'achat non acquitté');
    expect(store.delivered, ['welcome_pack'], reason: 'jamais relivré : l\'identifiant de commande est mémorisé');
    expect(store.restored, isEmpty);
    expect(store.acknowledged, ['GPA.50']);

    // Acquitté : plus rien à retenter.
    await store.reloadIfNeeded();
    expect(store.restoreCalls, restoresBefore + 1);
  });

  test('l\'acquittement échoue encore, ou la restauration échoue : le nouvel essai reste dû', () async {
    final store = FakeStoreService()..ackFailures = 2;
    await store.init();
    store.ready(idOf: (i) => i.storeId);
    store.restoreFeed = () => [androidPurchase('welcome_pack', orderId: 'GPA.51')];
    await store.handlePurchaseUpdates([androidPurchase('welcome_pack', status: PurchaseStatus.purchased, orderId: 'GPA.51')]);
    expect(store.acknowledged, isEmpty);

    await store.reloadIfNeeded(); // 2e refus
    expect(store.acknowledged, isEmpty);
    expect(store.delivered, ['welcome_pack']);

    store.restoreFailures = 1;
    await store.reloadIfNeeded(); // la restauration échoue
    expect(store.acknowledged, isEmpty);

    await store.reloadIfNeeded(); // enfin
    expect(store.acknowledged, ['GPA.51']);
    expect(store.delivered, ['welcome_pack']);
  });

  test('un seul échec d\'acquittement ne bloque pas les achats suivants du même lot', () async {
    final store = FakeStoreService()..ackFailures = 1;
    await store.handlePurchaseUpdates([
      androidPurchase('remove_ads', status: PurchaseStatus.purchased, orderId: 'GPA.52'),
      androidPurchase('jokers_pack_100_noads', status: PurchaseStatus.purchased, orderId: 'GPA.53'),
    ]);
    expect(store.delivered, ['remove_ads', 'jokers_pack_100_noads']);
    expect(store.acknowledged, ['GPA.53'], reason: 'le premier est refusé, le second passe');
  });
}

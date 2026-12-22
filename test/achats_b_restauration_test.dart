// Constat B (relecture 2.2.0, constat 7) : la restauration du lancement en
// échec, et un produit manquant dans une réponse non vide, sont retentés.
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/models/shop_item.dart';

import 'support/achats_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Android : restauration du lancement en échec : retentée au retour au premier plan, puis plus', () async {
    final store = FakeStoreService()..restoreFailures = 1;
    store.catalog = [for (final i in kAllShopItems) product(i.storeId, '1,99 €', 1.99)];
    store.restoreFeed = () => [androidPurchase('welcome_pack', orderId: 'GPA.60')]; // payé, jamais livré
    await store.init();
    expect(store.restoreCalls, 1);
    expect(store.delivered, isEmpty, reason: 'la restauration a échoué');
    expect(store.products, isNotEmpty);

    await store.reloadIfNeeded();
    expect(store.restoreCalls, 2, reason: 'nouvel essai, bien que les prix soient connus');
    expect(store.delivered, ['welcome_pack']);
    expect(store.acknowledged, ['GPA.60']);

    await store.reloadIfNeeded();
    expect(store.restoreCalls, 2, reason: 'réussie : une seule fois par lancement');
  });

  test('un produit manquant dans une réponse non vide est redemandé, au plus toutes les 10 minutes', () async {
    final store = FakeStoreService();
    store.catalog = [for (final i in kAllShopItems) if (i != kWelcomePack) product(i.storeId, '1,99 €', 1.99)];
    await store.init();
    expect(store.queries, 1);
    expect(store.isReady(kWelcomePack), isFalse);

    await store.reloadIfNeeded();
    expect(store.queries, 1, reason: 'trop tôt : pas de nouvelle demande à chaque retour au premier plan');

    store.catalog = [for (final i in kAllShopItems) product(i.storeId, '1,99 €', 1.99)];
    store.fakeNow = store.fakeNow.add(const Duration(minutes: 11));
    await store.reloadIfNeeded();
    expect(store.queries, 2);
    expect(store.isReady(kWelcomePack), isTrue);

    store.fakeNow = store.fakeNow.add(const Duration(hours: 5));
    await store.reloadIfNeeded();
    expect(store.queries, 2, reason: 'tout est connu : plus rien à redemander');
  });
}

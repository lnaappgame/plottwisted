// Constat D (relecture 2.2.0, constat 12) : l'identifiant demandé au store
// est partout celui de la plateforme (storeId), prix barré compris.
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/models/shop_item.dart';

import 'support/achats_fakes.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  // Un article qui, lui, a un identifiant Apple : le prix barré (somme des
  // articles de référence) doit suivre l'identifiant de la plateforme.
  const bundle = ShopItem(
    productId: 'bundle_x',
    productIdIos: 'plottwisted_bundle_x',
    label: 'Lot',
    labelUs: 'Bundle',
    compareAtProductIds: ['jokers_pack_10', 'welcome_pack'],
  );

  test('iPhone : prix barré calculé avec les identifiants Apple, de l\'article et des articles de référence', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final store = FakeStoreService()
      ..available = true
      ..products = {
        'plottwisted_bundle_x': product('plottwisted_bundle_x', '2,99 €', 2.99),
        'jokers_pack_10': product('jokers_pack_10', '2,99 €', 2.99),
        'plottwisted_welcome_pack': product('plottwisted_welcome_pack', '1,99 €', 1.99),
      };
    expect(store.isReady(bundle), isTrue);
    expect(store.compareAtPriceFor(bundle), '4,98 €');
  });

  test('Android : inchangé, identifiants Google', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final store = FakeStoreService()
      ..available = true
      ..products = {
        'bundle_x': product('bundle_x', '2,99 €', 2.99),
        'jokers_pack_10': product('jokers_pack_10', '2,99 €', 2.99),
        'welcome_pack': product('welcome_pack', '1,99 €', 1.99),
      };
    expect(store.compareAtPriceFor(bundle), '4,98 €');
  });
}

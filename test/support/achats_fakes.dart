// Faux store et achats-types communs aux tests de corrections des achats
// (2.2.0, branche corr-achats-2.2.0). Même principe que _FakeStore de
// welcome_offer_test.dart, avec en plus des pannes réglables.
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show PurchaseStateWrapper, PurchaseWrapper;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'package:cine_devinette/models/shop_item.dart';
import 'package:cine_devinette/services/purchase_service.dart';

/// Un achat tel que Google Play le renvoie.
GooglePlayPurchaseDetails androidPurchase(String productId,
    {PurchaseStatus status = PurchaseStatus.restored,
    String orderId = 'GPA.1',
    bool acknowledged = false,
    bool pendingPayment = false}) {
  final details = GooglePlayPurchaseDetails.fromPurchase(PurchaseWrapper(
    orderId: orderId,
    packageName: 'com.lnaapp.plottwisted',
    purchaseTime: 0,
    purchaseToken: 'jeton-$orderId',
    signature: '',
    products: [productId],
    isAutoRenewing: false,
    originalJson: '{}',
    isAcknowledged: acknowledged,
    purchaseState: pendingPayment ? PurchaseStateWrapper.pending : PurchaseStateWrapper.purchased,
  )).single;
  return details..status = status;
}

/// Un achat tel que l'App Store (StoreKit 2) le renvoie.
PurchaseDetails applePurchase(String productId, PurchaseStatus status, {String id = 'tx-1', bool toComplete = true}) =>
    PurchaseDetails(
      purchaseID: id,
      productID: productId,
      verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: ''),
      transactionDate: '0',
      status: status,
    )..pendingCompletePurchase = toComplete;

ProductDetails product(String id, String price, double raw, {String currency = 'EUR'}) =>
    ProductDetails(id: id, title: id, description: '', price: price, rawPrice: raw, currencyCode: currency);

/// Le service, sans le vrai store, avec des pannes réglables.
class FakeStoreService extends PurchaseService {
  final acknowledged = <String?>[];
  final consumed = <String?>[];
  final boughtNonConsumable = <String>[];
  final boughtConsumable = <String>[];
  final delivered = <String>[];
  final restored = <String>[];

  /// Les prochains acquittements échouent (le store répond une erreur).
  int ackFailures = 0;

  /// Les prochaines restaurations lèvent une erreur.
  int restoreFailures = 0;
  int restoreCalls = 0;
  int queries = 0;

  /// Ce que le store rend à une restauration réussie.
  List<PurchaseDetails> Function() restoreFeed = () => const [];

  List<ProductDetails> catalog = [];
  DateTime fakeNow = DateTime(2027, 1, 10, 12);

  FakeStoreService() {
    onPurchaseComplete = (item) => delivered.add(item.productId);
    onPurchaseRestored = (item) => restored.add(item.productId);
    clock = () => fakeNow;
  }

  @override
  Stream<List<PurchaseDetails>> get purchaseUpdates => const Stream.empty();
  @override
  Future<bool> storeIsAvailable() async => true;
  @override
  Future<ProductDetailsResponse> queryStoreProducts(Set<String> ids) async {
    queries++;
    return ProductDetailsResponse(
      productDetails: [
        for (final p in catalog)
          if (ids.contains(p.id)) p
      ],
      notFoundIDs: [
        for (final id in ids)
          if (!catalog.any((p) => p.id == id)) id
      ],
    );
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    if (ackFailures > 0) {
      ackFailures--;
      throw StateError('acquittement refusé');
    }
    acknowledged.add(purchase.purchaseID);
  }

  @override
  Future<void> consumePurchase(PurchaseDetails purchase) async => consumed.add(purchase.purchaseID);

  @override
  Future<void> restoreStorePurchases() async {
    restoreCalls++;
    if (restoreFailures > 0) {
      restoreFailures--;
      throw StateError('restauration impossible');
    }
    await handlePurchaseUpdates(restoreFeed());
  }

  @override
  Future<bool> buyConsumableOnStore(PurchaseParam param, {required bool autoConsume}) async {
    boughtConsumable.add(param.productDetails.id);
    return true;
  }

  @override
  Future<bool> buyNonConsumableOnStore(PurchaseParam param) async {
    boughtNonConsumable.add(param.productDetails.id);
    return true;
  }

  /// Le store a répondu : tous les articles ont un prix, l'offre comprise.
  void ready({bool withOffer = true, required String Function(ShopItem) idOf}) {
    available = true;
    catalog = [
      for (final i in kAllShopItems)
        if (withOffer || i != kWelcomePack) product(idOf(i), '1,99 €', 1.99),
    ];
    products = {for (final p in catalog) p.id: p};
  }
}

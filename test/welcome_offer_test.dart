// 2.2.0 : l'offre de bienvenue (validée par Damien le 20/12/2026). Un achat
// unique à prix du store : 30 jokers, 3 jokers rouges, 7 jours sans pub plein
// écran. Une fenêtre, une seule fois, après la fête d'une région terminée ;
// puis 48 heures en tête de la Boutique. Éteinte tant que Remote Config ne
// l'allume pas.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show PurchaseStateWrapper, PurchaseWrapper;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/data/continent_map.dart';
import 'package:cine_devinette/continent/data/fun_quiz.dart';
import 'package:cine_devinette/continent/data/pictos.dart';
import 'package:cine_devinette/continent/logic/ad_policy.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/welcome_offer_ui.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/models/joker.dart';
import 'package:cine_devinette/models/shop_item.dart';
import 'package:cine_devinette/screens/shop_screen.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/purchase_delivery.dart';
import 'package:cine_devinette/services/purchase_service.dart';
import 'package:cine_devinette/services/remote_flags.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/welcome_offer.dart';

PurchaseDetails _purchase(String productId, PurchaseStatus status, {String id = 'tx-1', bool toComplete = false}) =>
    PurchaseDetails(
      purchaseID: id,
      productID: productId,
      verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: ''),
      transactionDate: '0',
      status: status,
    )..pendingCompletePurchase = toComplete;

/// Un achat tel que Google Play le renvoie (voir purchase_restore_test.dart).
GooglePlayPurchaseDetails _android(String productId,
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

ProductDetails _product(String id, String price, double raw, {String currency = 'EUR'}) =>
    ProductDetails(id: id, title: id, description: '', price: price, rawPrice: raw, currencyCode: currency);

/// Le service, sans le vrai store.
class _FakeStore extends PurchaseService {
  final acknowledged = <String?>[];
  final consumed = <String?>[];
  final boughtNonConsumable = <String>[];
  final boughtConsumable = <String>[];
  Set<String> queried = {};
  List<ProductDetails> catalog = [];

  @override
  Stream<List<PurchaseDetails>> get purchaseUpdates => const Stream.empty();
  @override
  Future<bool> storeIsAvailable() async => true;
  @override
  Future<ProductDetailsResponse> queryStoreProducts(Set<String> ids) async {
    queried = ids;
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
  Future<void> completePurchase(PurchaseDetails purchase) async => acknowledged.add(purchase.purchaseID);
  @override
  Future<void> consumePurchase(PurchaseDetails purchase) async => consumed.add(purchase.purchaseID);
  @override
  Future<void> restoreStorePurchases() async {}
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

  /// Le store a répondu : l'offre et le pack de 10 ont leur prix.
  void ready({bool withOffer = true, String currency = 'EUR'}) {
    available = true;
    products = {
      'jokers_pack_10': _product(
          'jokers_pack_10', currency == 'EUR' ? '2,99 €' : r'$2.79', currency == 'EUR' ? 2.99 : 2.79,
          currency: currency),
      if (withOffer)
        kWelcomePack.storeId:
            _product(kWelcomePack.storeId, currency == 'EUR' ? '1,99 €' : r'$1.99', 1.99, currency: currency),
    };
  }
}

ContinentData? _mapData;

/// La vraie carte du jeu (pour compter les zones conquises).
ContinentData _map() => _mapData ??= ContinentData(
      map: ContinentMap.parse(File('assets/continent/map.json').readAsStringSync(),
          english: File('assets/continent/noms_en.json').readAsStringSync()),
      islands: MapIsland.parseList(File('assets/continent/iles.json').readAsStringSync()),
      pictos: PictoRiddle.parseList(File('assets/pictos/pictos.json').readAsStringSync()),
      fun: FunQuiz.parse([
        for (final f in (jsonDecode(File(FunQuiz.indexPath).readAsStringSync()) as Map)['fichiers'] as List)
          File('assets/fun/$f').readAsStringSync()
      ]),
    );

/// Une progression où [n] zones écrites sont conquises.
MapProgress _withZones(int n) {
  final progress = MapProgress()..coachDone = true;
  final data = _map();
  for (final z in data.map.zones.where((z) => z.isWritten).take(n)) {
    for (final r in data.riddlesOf(z.id)) {
      progress.setStatus(r.key, RiddleStatus.found);
    }
  }
  return progress;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('l\'article', () {
    test('achat unique, non consommable, hors de la liste de la boutique', () {
      expect(kWelcomePack.oneTime, isTrue);
      expect(kWelcomePack.isConsumable, isFalse);
      expect(kWelcomePack.removesAdsForever, isFalse, reason: '7 jours, pas pour toujours');
      expect(kShopItems.contains(kWelcomePack), isFalse);
      expect(kAllShopItems, [...kShopItems, kWelcomePack]);
      // Les articles d'avant ne changent pas de nature.
      expect(kShopItems.where((i) => !i.isConsumable).map((i) => i.productId),
          ['remove_ads', 'jokers_pack_30_noads', 'jokers_pack_100_noads']);
    });

    test('contenu validé : 30 jokers (6 de chaque), 3 rouges, 7 jours sans pub plein écran', () {
      final j = kWelcomePack.jokers;
      expect([j.reveal, j.eliminate, j.actor, j.character, j.hint], [6, 6, 6, 6, 6]);
      expect(j.redJoker, 3);
      expect(j.skip, 0);
      expect(j.total, 33);
      expect(kWelcomePack.removeAdsForHours, 7 * 24);
    });

    test('un identifiant par plateforme : welcome_pack sur Play, plottwisted_welcome_pack chez Apple', () {
      expect(kWelcomePack.storeIdOn(TargetPlatform.android), 'welcome_pack');
      expect(kWelcomePack.storeIdOn(TargetPlatform.iOS), 'plottwisted_welcome_pack');
      // Les articles d'origine de PT gardent leur nom court sur les deux stores.
      for (final item in kShopItems) {
        expect(item.storeIdOn(TargetPlatform.iOS), item.productId);
      }
    });

    test('le store reçoit l\'identifiant de sa plateforme, et l\'achat revenu est reconnu', () async {
      for (final (platform, id) in [
        (TargetPlatform.android, 'welcome_pack'),
        (TargetPlatform.iOS, 'plottwisted_welcome_pack')
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        SharedPreferences.setMockInitialValues({});
        final store = _FakeStore()..catalog = [_product(id, '1,99 €', 1.99)];
        await store.init();
        expect(store.queried.contains(id), isTrue, reason: '$platform');
        expect(store.queried.where((q) => q.contains('welcome')), [id],
            reason: '$platform : un seul identifiant demandé');
        expect(store.isReady(kWelcomePack), isTrue);
        expect(store.priceFor(kWelcomePack), '1,99 €');
        final delivered = <String>[];
        store.onPurchaseComplete = (item) => delivered.add(item.productId);
        await store.handlePurchaseUpdates([_purchase(id, PurchaseStatus.purchased)]);
        expect(delivered, ['welcome_pack'], reason: '$platform');
      }
    });

    test('article absent du store (pas encore créé) : la boutique marche, l\'offre n\'est pas prête', () async {
      final store = _FakeStore()..catalog = [_product('jokers_pack_10', '2,99 €', 2.99)];
      await store.init();
      expect(store.available, isTrue);
      expect(store.isReady(kWelcomePack), isFalse);
      expect(store.priceFor(kShopItems.firstWhere((i) => i.productId == 'jokers_pack_10')), '2,99 €');
    });

    test('repère de prix : trois packs de 10, écrits comme le store ; jamais deux devises mêlées', () {
      final ten = kShopItems.firstWhere((i) => i.productId == 'jokers_pack_10');
      final eur = _FakeStore()..ready();
      expect(eur.priceTimes(ten, 3, sameCurrencyAs: kWelcomePack), '8,97 €');
      final usd = _FakeStore()..ready(currency: 'USD');
      expect(usd.priceTimes(ten, 3, sameCurrencyAs: kWelcomePack), r'$8.37');
      final mixed = _FakeStore()..ready();
      mixed.products[kWelcomePack.storeId] = _product(kWelcomePack.storeId, r'$1.99', 1.99, currency: 'USD');
      expect(mixed.priceTimes(ten, 3, sameCurrencyAs: kWelcomePack), isNull);
      expect((_FakeStore()..available = true).priceTimes(ten, 3), isNull, reason: 'pack de 10 pas chargé');
    });
  });

  group('l\'état de l\'offre', () {
    final t0 = DateTime.utc(2027, 1, 10, 21, 7);

    test('éteinte par défaut : rien ne se montre, même avec l\'article prêt', () {
      final offer = WelcomeOffer();
      expect(offer.enabled, isFalse);
      expect(RemoteFlags.defaults[RemoteFlags.welcomeOffer], isFalse, reason: 'valeur embarquée de Remote Config');
      expect(offer.canShowWindow(productReady: true), isFalse);
      offer.markShown(t0);
      expect(offer.remaining(t0, productReady: true), isNull);
    });

    test('allumée : la fenêtre une seule fois, puis 48 heures dans la Boutique, puis plus rien', () {
      final offer = WelcomeOffer(enabled: true);
      expect(offer.canShowWindow(productReady: false), isFalse, reason: 'sans prix du store, rien à vendre');
      expect(offer.remaining(t0, productReady: true), isNull, reason: 'pas de bandeau avant la fenêtre');
      expect(offer.canShowWindow(productReady: true), isTrue);
      offer.markShown(t0);
      expect(offer.canShowWindow(productReady: true), isFalse, reason: 'une seule fois');
      expect(offer.remaining(t0, productReady: true), const Duration(hours: 48));
      expect(offer.remaining(t0.add(const Duration(hours: 14, minutes: 35)), productReady: true),
          const Duration(hours: 33, minutes: 25));
      expect(offer.remaining(t0.add(const Duration(hours: 47, minutes: 59)), productReady: true),
          const Duration(minutes: 1));
      expect(offer.remaining(t0.add(const Duration(hours: 48)), productReady: true), isNull);
      expect(offer.remaining(t0.add(const Duration(days: 30)), productReady: true), isNull);
      // Montrée une 2e fois par erreur : les 48 heures ne repartent pas.
      offer.markShown(t0.add(const Duration(hours: 40)));
      expect(offer.shownAt, t0);
    });

    test('achetée, éteinte à distance ou article absent : le bandeau disparaît', () {
      final later = t0.add(const Duration(hours: 1));
      final bought = WelcomeOffer(enabled: true)..markShown(t0);
      bought.markOwned();
      expect(bought.remaining(later, productReady: true), isNull);
      expect(bought.canShowWindow(productReady: true), isFalse);
      final off = WelcomeOffer(enabled: true)..markShown(t0);
      off.enabled = false;
      expect(off.remaining(later, productReady: true), isNull);
      final noProduct = WelcomeOffer(enabled: true)..markShown(t0);
      expect(noProduct.remaining(later, productReady: false), isNull);
      // Déjà achetée avant d'avoir vu la fenêtre (restauration) : jamais de fenêtre.
      expect((WelcomeOffer(enabled: true)..markOwned()).canShowWindow(productReady: true), isFalse);
    });

    test('horloge du téléphone reculée : jamais plus de 48 heures', () {
      final offer = WelcomeOffer(enabled: true)..markShown(t0);
      expect(offer.remaining(t0.subtract(const Duration(days: 3)), productReady: true), const Duration(hours: 48));
    });

    test('l\'état survit à la fermeture du jeu, à part de la partie', () async {
      final offer = WelcomeOffer(enabled: true)..markShown(t0);
      offer.markOwned();
      await offer.flushSave();
      final again = WelcomeOffer();
      await again.restore();
      expect(again.shownAt, t0);
      expect(again.owned, isTrue);
      expect(again.enabled, isFalse, reason: 'l\'interrupteur ne se sauvegarde pas : il vient de Remote Config');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {WelcomeOffer.storageKey});
    });

    test('compte à rebours : heures et minutes, arrondi à la minute du dessus', () {
      expect(WelcomeOffer.countdown(const Duration(hours: 33, minutes: 25)), '33 h 25');
      expect(WelcomeOffer.countdown(const Duration(hours: 33, minutes: 25), english: true), '33h 25m');
      expect(WelcomeOffer.countdown(const Duration(hours: 1, seconds: 30), english: true), '1h 01m');
      expect(WelcomeOffer.countdown(const Duration(minutes: 12, seconds: 10), english: true), '13 min');
      expect(WelcomeOffer.countdown(const Duration(hours: 48)), '48 h 00');
      expect(WelcomeOffer.countdown(const Duration(hours: 1, seconds: 30)), '1 h 01');
      expect(WelcomeOffer.countdown(const Duration(minutes: 12, seconds: 10)), '13 min');
      expect(WelcomeOffer.countdown(const Duration(seconds: 5)), '1 min');
    });
  });

  group('les achats : les quatre cas limites d\'Android, plus l\'iPhone', () {
    ({_FakeStore store, List<String> delivered, List<String> restored}) setUpStore() {
      final store = _FakeStore();
      final delivered = <String>[], restored = <String>[];
      store.onPurchaseComplete = (item) => delivered.add(item.productId);
      store.onPurchaseRestored = (item) => restored.add(item.productId);
      return (store: store, delivered: delivered, restored: restored);
    }

    test('achat neuf : livré une seule fois, acquitté, jamais consommé', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final s = setUpStore();
      final bought = _android('welcome_pack', status: PurchaseStatus.purchased, orderId: 'GPA.10');
      await s.store.handlePurchaseUpdates([bought]);
      expect(s.delivered, ['welcome_pack']);
      expect(s.store.acknowledged, ['GPA.10']);
      expect(s.store.consumed, isEmpty, reason: 'achat unique : le consommer le rendrait rachetable');
      // Cas « déjà livré » : Google le renvoie (acquittement pas encore vu) : pas relivré.
      await s.store
          .handlePurchaseUpdates([_android('welcome_pack', status: PurchaseStatus.purchased, orderId: 'GPA.10')]);
      expect(s.delivered, ['welcome_pack']);
      expect(s.restored, isEmpty);
    });

    test('restauré, déjà livré (réinstallation, autre appareil) : noté acheté, rien n\'est redonné', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final s = setUpStore();
      await s.store.handlePurchaseUpdates([_android('welcome_pack', orderId: 'GPA.11', acknowledged: true)]);
      expect(s.delivered, isEmpty, reason: 'ni jokers ni jours sans pub une seconde fois');
      expect(s.restored, ['welcome_pack']);
      expect(s.store.acknowledged, isEmpty);
      expect(s.store.consumed, isEmpty);
    });

    test('payé mais jamais livré (jeu tué pendant le paiement) : livré en entier une fois, puis acquitté', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final s = setUpStore();
      await s.store.handlePurchaseUpdates([_android('welcome_pack', orderId: 'GPA.12')]);
      expect(s.delivered, ['welcome_pack']);
      expect(s.restored, isEmpty);
      expect(s.store.acknowledged, ['GPA.12']);
      await s.store.handlePurchaseUpdates([_android('welcome_pack', orderId: 'GPA.12')]);
      expect(s.delivered, ['welcome_pack'], reason: 'pas relivré');
    });

    test('paiement en attente : ni livré ni acquitté ; livré quand il est payé', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final s = setUpStore();
      await s.store.handlePurchaseUpdates([_android('welcome_pack', orderId: 'GPA.13', pendingPayment: true)]);
      await s.store.handlePurchaseUpdates([_purchase('welcome_pack', PurchaseStatus.pending, id: 'GPA.13')]);
      expect(s.delivered, isEmpty);
      expect(s.restored, isEmpty);
      expect(s.store.acknowledged, isEmpty);
      await s.store.handlePurchaseUpdates([_android('welcome_pack', orderId: 'GPA.13')]);
      expect(s.delivered, ['welcome_pack']);
      expect(s.store.acknowledged, ['GPA.13']);
    });

    test('annulé ou en erreur (sans identifiant d\'article) : rien, et l\'achat suivant passe', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final s = setUpStore();
      await s.store.handlePurchaseUpdates([
        _purchase('', PurchaseStatus.canceled, id: ''),
        _purchase('', PurchaseStatus.error, id: ''),
      ]);
      expect(s.delivered, isEmpty);
      expect(s.restored, isEmpty);
      s.store.ready();
      await s.store.buy(kWelcomePack);
      expect(s.store.boughtNonConsumable, ['welcome_pack'], reason: 'rien ne reste bloqué « en cours »');
      expect(s.store.boughtConsumable, isEmpty);
      await s.store
          .handlePurchaseUpdates([_android('welcome_pack', status: PurchaseStatus.purchased, orderId: 'GPA.14')]);
      expect(s.delivered, ['welcome_pack']);
    });

    test('iPhone : acheté puis restauré : livré une fois, puis seulement noté acheté', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final s = setUpStore();
      await s.store.handlePurchaseUpdates(
          [_purchase('plottwisted_welcome_pack', PurchaseStatus.purchased, id: 'ios-1', toComplete: true)]);
      expect(s.delivered, ['welcome_pack']);
      expect(s.store.acknowledged, ['ios-1'], reason: 'transaction terminée après la livraison');
      await s.store.handlePurchaseUpdates(
          [_purchase('plottwisted_welcome_pack', PurchaseStatus.restored, id: 'ios-2', toComplete: true)]);
      expect(s.delivered, ['welcome_pack']);
      expect(s.restored, ['welcome_pack']);
    });
  });

  group('la livraison', () {
    ({GameState game, NoAdService ads, WelcomeOffer offer}) setUpGame() {
      final save = SaveService();
      final ads = NoAdService();
      final game = GameState(adService: ads, saveService: save, settings: AppSettings(saveService: save));
      return (game: game, ads: ads, offer: WelcomeOffer(enabled: true));
    }

    test('achat : 6 jokers de chaque type, 3 rouges, 7 jours sans pub plein écran, offre notée achetée', () {
      final g = setUpGame();
      final before = {for (final k in JokerKind.values) k: g.game.countOf(k)};
      final red = g.game.redJokerCount, skip = g.game.skipJokerCount;
      final now = DateTime.now();
      deliverPurchase(kWelcomePack,
          gameState: g.game, adService: g.ads, analytics: AnalyticsService(), welcomeOffer: g.offer, now: now);
      for (final k in const [
        JokerKind.reveal,
        JokerKind.eliminate,
        JokerKind.actor,
        JokerKind.character,
        JokerKind.hint
      ]) {
        expect(g.game.countOf(k), before[k]! + 6, reason: '$k');
      }
      expect(g.game.redJokerCount, red + 3);
      expect(g.game.skipJokerCount, skip);
      expect(g.ads.isAdFree, isFalse, reason: 'pas de retrait définitif');
      expect(g.ads.adFreeUntil, now.add(const Duration(days: 7)));
      expect(g.ads.isCurrentlyAdFree, DateTime.now().isBefore(now.add(const Duration(days: 7))));
      expect(g.offer.owned, isTrue);
    });

    test('des jours sans pub déjà acquis plus loin ne sont pas raccourcis', () {
      final g = setUpGame();
      final far = DateTime(2030);
      g.ads.adFreeUntil = far;
      deliverPurchase(kWelcomePack,
          gameState: g.game,
          adService: g.ads,
          analytics: AnalyticsService(),
          welcomeOffer: g.offer,
          now: DateTime(2027));
      expect(g.ads.adFreeUntil, far);
    });

    test('restauration : l\'offre est notée achetée, sans jokers ni jours sans pub', () {
      final g = setUpGame();
      final before = {for (final k in JokerKind.values) k: g.game.countOf(k)};
      final red = g.game.redJokerCount;
      restorePurchase(kWelcomePack, gameState: g.game, adService: g.ads, welcomeOffer: g.offer);
      expect({for (final k in JokerKind.values) k: g.game.countOf(k)}, before);
      expect(g.game.redJokerCount, red);
      expect(g.ads.adFreeUntil, isNull, reason: 'sinon « Restaurer » chaque semaine = sans pub à vie');
      expect(g.ads.isAdFree, isFalse);
      expect(g.offer.owned, isTrue);
      // Les autres articles se restaurent comme avant.
      restorePurchase(kShopItems.firstWhere((i) => i.productId == 'remove_ads'),
          gameState: g.game, adService: g.ads, welcomeOffer: WelcomeOffer());
      expect(g.ads.isAdFree, isTrue);
    });

    test('un pack de la boutique ne touche pas à l\'offre', () {
      final g = setUpGame();
      deliverPurchase(kShopItems.firstWhere((i) => i.productId == 'jokers_pack_10'),
          gameState: g.game, adService: g.ads, analytics: AnalyticsService(), welcomeOffer: g.offer);
      expect(g.offer.owned, isFalse);
      expect(g.ads.adFreeUntil, isNull);
    });
  });

  group('la fenêtre et le bandeau', () {
    Widget app(
        {required WelcomeOffer offer,
        required PurchaseService store,
        String lang = 'fr',
        required Widget home,
        MapProgress? progress,
        bool adFreeForever = false}) {
      final save = SaveService();
      final settings = AppSettings(saveService: save);
      return MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(
              create: (_) => GameState(
                  adService: NoAdService()..isAdFree = adFreeForever, saveService: save, settings: settings)),
          ChangeNotifierProvider.value(value: offer),
          Provider<PurchaseService>.value(value: store),
          ChangeNotifierProvider<MapProgress>.value(value: progress ??= _withZones(3)),
          Provider<ContinentGame>.value(value: ContinentGame(progress, data: _map())),
        ],
        child: MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );
    }

    Widget opener({bool regionCelebrated = false}) => Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const ValueKey('ouvrir'),
                onPressed: () => maybeShowWelcomeOffer(context, regionCelebrated: regionCelebrated),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        );

    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('ouvrir')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> tearDownApp(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5)); // sauvegardes différées, bandeau d'information
    }

    // Décision de PT prime du 22/12 : un joueur déjà sans pub pour toujours ne se voit pas promettre 7 jours sans pub.
    testWidgets('joueur déjà sans pub pour toujours : ni la ligne « 7 jours sans pub », ni dans le merci', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final offer = WelcomeOffer(enabled: true);
      final store = _FakeStore()..ready();
      await tester.pumpWidget(app(offer: offer, store: store, home: opener(), adFreeForever: true));
      await open(tester);
      expect(find.byType(WelcomeOfferDialog), findsOneWidget);
      expect(find.text('30 jokers'), findsOneWidget);
      expect(find.text('3 jokers rouges'), findsOneWidget);
      expect(find.text('7 jours sans pub plein écran'), findsNothing);
      expect(find.text('Les vidéos à bonus restent là si tu en veux'), findsNothing);
      final context = tester.element(find.byType(WelcomeOfferDialog));
      expect(welcomeThanksText(context).$2, "30 jokers et 3 jokers rouges : c'est à toi. Merci !");
      await tearDownApp(tester);
    });

    testWidgets('fenêtre : textes validés, prix du store, « Plus tard » la ferme pour de bon', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final offer = WelcomeOffer(enabled: true);
      final store = _FakeStore()..ready();
      await tester.pumpWidget(app(offer: offer, store: store, home: opener()));
      await open(tester);

      expect(find.byType(WelcomeOfferDialog), findsOneWidget);
      expect(offer.shownAt, isNotNull, reason: 'les 48 heures commencent');
      for (final text in [
        'OFFRE DE BIENVENUE · UNE SEULE FOIS',
        'LE PACK DE BIENVENUE',
        'Tes premières zones sont conquises. De quoi partir à l\'assaut des suivantes :',
        '30 jokers',
        '3 jokers rouges',
        'Chacun débloque un nom orange',
        '7 jours sans pub plein écran',
        'Les vidéos à bonus restent là si tu en veux',
        'J\'EN PROFITE',
        '1,99 €',
        'Les 30 jokers seuls : 8,97 € par packs de 10',
        'Plus tard',
        'Elle reste 48 h dans la Boutique, puis elle disparaît.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.textContaining('6 de chaque : '), findsOneWidget);
      // « Plus tard » est aussi large que le bouton d'achat.
      expect(tester.getSize(find.byKey(const ValueKey('offerLater'))).width,
          tester.getSize(find.byKey(const ValueKey('offerBuy'))).width);
      expect(tester.takeException(), isNull, reason: 'rien ne déborde sur un téléphone');

      await tester.tap(find.byKey(const ValueKey('offerLater')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(store.boughtNonConsumable, isEmpty);
      expect(offer.owned, isFalse);
      // Elle ne revient pas.
      await open(tester);
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      await tearDownApp(tester);
    });

    testWidgets('fenêtre : éteinte ou sans prix, elle ne s\'ouvre pas et les 48 heures ne partent pas', (tester) async {
      final off = WelcomeOffer();
      await tester.pumpWidget(app(offer: off, store: _FakeStore()..ready(), home: opener()));
      await open(tester);
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(off.shownAt, isNull);
      await tearDownApp(tester);

      final noPrice = WelcomeOffer(enabled: true);
      await tester.pumpWidget(app(offer: noPrice, store: _FakeStore()..ready(withOffer: false), home: opener()));
      await open(tester);
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(noPrice.shownAt, isNull, reason: 'elle pourra se montrer quand le store aura répondu');
      await tearDownApp(tester);
    });

    testWidgets('fenêtre : l\'achat passe par le store, et la livraison la referme', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final offer = WelcomeOffer(enabled: true);
      final store = _FakeStore()..ready();
      await tester.pumpWidget(app(offer: offer, store: store, home: opener()));
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('offerBuy')));
      await tester.pump();
      expect(store.boughtNonConsumable, ['welcome_pack']);
      expect(find.byType(WelcomeOfferDialog), findsOneWidget, reason: 'elle attend la réponse du store');
      // Annulé dans la fenêtre de Google : rien ne change, on peut encore dire « Plus tard ».
      await store.handlePurchaseUpdates([_purchase('', PurchaseStatus.canceled, id: '')]);
      await tester.pump();
      expect(find.byType(WelcomeOfferDialog), findsOneWidget);
      // Payé et livré.
      offer.markOwned();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(find.text('30 jokers, 3 jokers rouges et 7 jours sans pub plein écran : c\'est à toi. Merci !'),
          findsOneWidget);
      await tearDownApp(tester);
    });

    testWidgets('fenêtre en anglais', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _FakeStore()..ready(currency: 'USD');
      await tester.pumpWidget(app(offer: WelcomeOffer(enabled: true), store: store, lang: 'en', home: opener()));
      await open(tester);
      for (final text in [
        'WELCOME OFFER · ONE TIME ONLY',
        'THE WELCOME PACK',
        "You've conquered your first zones. Here's a boost for the next ones:",
        '3 red jokers',
        'Each one unlocks an orange name',
        '7 days without full-screen ads',
        'Bonus videos stay available if you want them',
        'GET IT',
        r'$1.99',
        r'The 30 jokers alone: $8.37 in packs of 10',
        'Later',
        "It stays in the Shop for 48 hours, then it's gone.",
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('offerLater')));
      await tester.pump(const Duration(milliseconds: 400));
      await tearDownApp(tester);
    });

    testWidgets('bandeau : compte à rebours pendant 48 heures, puis plus rien', (tester) async {
      final t0 = DateTime.utc(2027, 1, 10, 21, 7);
      var now = t0.add(const Duration(hours: 14, minutes: 35));
      final offer = WelcomeOffer(enabled: true)..markShown(t0);
      final store = _FakeStore()..ready();
      await tester.pumpWidget(app(
          offer: offer,
          store: store,
          home: Scaffold(body: Padding(padding: const EdgeInsets.all(20), child: WelcomeOfferBanner(now: () => now)))));
      expect(find.byKey(const ValueKey('offerBanner')), findsOneWidget);
      expect(find.text('🎁 PACK DE BIENVENUE'), findsOneWidget);
      expect(find.text('30 jokers · 3 jokers rouges · 7 jours sans pub plein écran'), findsOneWidget);
      expect(find.text('⏳ encore 33 h 25'), findsOneWidget);
      expect(find.text('1,99 €'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('offerBannerBuy')));
      await tester.pump();
      expect(store.boughtNonConsumable, ['welcome_pack']);
      // Le temps passe : le compte à rebours suit, puis le bandeau disparaît tout seul.
      now = t0.add(const Duration(hours: 47, minutes: 30));
      await tester.pump(const Duration(seconds: 21));
      expect(find.text('⏳ encore 30 min'), findsOneWidget);
      now = t0.add(const Duration(hours: 48, minutes: 1));
      await tester.pump(const Duration(seconds: 21));
      expect(find.byKey(const ValueKey('offerBanner')), findsNothing);
      await tearDownApp(tester);
    });

    testWidgets('Boutique : le bandeau en tête pendant l\'offre, absent une fois achetée', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final offer = WelcomeOffer(enabled: true)..markShown(DateTime.now().subtract(const Duration(hours: 1)));
      final store = _FakeStore()..ready();
      await tester.pumpWidget(app(offer: offer, store: store, home: const Scaffold(body: ShopScreen())));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('offerBanner')), findsOneWidget);
      expect(find.textContaining('⏳ encore 4'), findsOneWidget);
      // En tête : au-dessus du premier article de la liste.
      final banner = tester.getTopLeft(find.byKey(const ValueKey('offerBanner'))).dy;
      final first = tester.getTopLeft(find.text(kShopItems.first.label)).dy;
      expect(banner, lessThan(first));
      expect(tester.takeException(), isNull);
      // L'offre n'est pas un article de la liste.
      expect(find.text(kWelcomePack.label), findsNothing);
      offer.markOwned();
      await tester.pump();
      expect(find.byKey(const ValueKey('offerBanner')), findsNothing);
      await tearDownApp(tester);
    });

    testWidgets('Boutique sans offre (éteinte) : exactement comme avant', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final offer = WelcomeOffer()..markShown(DateTime.now());
      await tester
          .pumpWidget(app(offer: offer, store: _FakeStore()..ready(), home: const Scaffold(body: ShopScreen())));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('offerBanner')), findsNothing);
      expect(find.text(kShopItems.first.label), findsOneWidget);
      await tearDownApp(tester);
    });
  });

  group('le moment, réglable à distance', () {
    test('valeur embarquée : 3 zones conquises ; réglée sur 0, seulement la fête d\'une région terminée', () {
      expect(RemoteFlags.defaults[RemoteFlags.welcomeOfferAfterZones], 3);
      expect(RemoteFlags.defaults[RemoteFlags.welcomeOffer], isFalse, reason: 'l\'interrupteur reste éteint');
      final offer = WelcomeOffer(enabled: true);
      expect(offer.afterZones, 3);
      expect(offer.isMoment(regionCelebrated: false, zonesConquered: 2), isFalse);
      expect(offer.isMoment(regionCelebrated: false, zonesConquered: 3), isTrue);
      offer.afterZones = 0;
      expect(offer.isMoment(regionCelebrated: true, zonesConquered: 0), isTrue);
      expect(offer.isMoment(regionCelebrated: false, zonesConquered: 50), isFalse,
          reason: 'une zone conquise ne suffit plus');
    });

    test('réglée sur 3 zones : dès la 3e zone conquise, et encore après', () {
      final offer = WelcomeOffer(enabled: true);
      expect(offer.isMoment(regionCelebrated: false, zonesConquered: 2), isFalse);
      expect(offer.isMoment(regionCelebrated: false, zonesConquered: 3), isTrue);
      expect(offer.isMoment(regionCelebrated: false, zonesConquered: 40), isTrue,
          reason: 'joueur déjà loin à l\'allumage');
      expect(offer.isMoment(regionCelebrated: true, zonesConquered: 12), isTrue,
          reason: 'une région terminée compte aussi');
      // Une valeur absurde venue de la console ne casse rien : comme 0.
      offer.afterZones = -5;
      expect(offer.afterZones, 0);
    });

    test('la phrase suit ce que le joueur vient de réussir', () {
      final region = WelcomeOffer(enabled: true)..afterZones = 0;
      expect(region.ledeFor(regionCelebrated: true, regionsDone: 1, zonesConquered: 12), WelcomeLede.firstRegion);
      expect(region.ledeFor(regionCelebrated: true, regionsDone: 3, zonesConquered: 30), WelcomeLede.anotherRegion);
      final zones = WelcomeOffer(enabled: true);
      expect(zones.ledeFor(regionCelebrated: false, regionsDone: 0, zonesConquered: 3), WelcomeLede.firstZones);
      expect(zones.ledeFor(regionCelebrated: false, regionsDone: 2, zonesConquered: 25), WelcomeLede.anotherZone);
      expect(zones.ledeFor(regionCelebrated: true, regionsDone: 1, zonesConquered: 12), WelcomeLede.firstRegion);
    });

    testWidgets('les quatre phrases, en français et en anglais', (tester) async {
      for (final (lang, expected) in [
        (
          'fr',
          [
            'Ta première région est conquise. De quoi partir à l\'assaut des suivantes :',
            'Encore une région conquise. De quoi partir à l\'assaut des suivantes :',
            'Tes premières zones sont conquises. De quoi partir à l\'assaut des suivantes :',
            'Encore une zone conquise. De quoi partir à l\'assaut des suivantes :',
          ]
        ),
        (
          'en',
          [
            "You've conquered your first region. Here's a boost for the next ones:",
            "Another region conquered. Here's a boost for the next ones:",
            "You've conquered your first zones. Here's a boost for the next ones:",
            "Another zone conquered. Here's a boost for the next ones:",
          ]
        ),
      ]) {
        await tester.pumpWidget(MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
                builder: (context) =>
                    ListView(children: [for (final l in WelcomeLede.values) Text(welcomeLedeText(context, l))])),
          ),
        ));
        await tester.pump();
        expect([for (final w in tester.widgetList<Text>(find.byType(Text))) w.data], expected, reason: lang);
      }
    });

    testWidgets('au retour d\'une zone conquise : rien à 0, la fenêtre dès que le nombre de zones est atteint',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Widget opener() => Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const ValueKey('zone'),
                  onPressed: () => maybeShowWelcomeOffer(context, regionCelebrated: false),
                  child: const Text('zone conquise'),
                ),
              ),
            ),
          );
      Future<void> zone(WidgetTester tester) async {
        await tester.tap(find.byKey(const ValueKey('zone')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      final save = SaveService();
      Widget app(WelcomeOffer offer, MapProgress progress) {
        final settings = AppSettings(saveService: save);
        return MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
                create: (_) => GameState(adService: NoAdService(), saveService: save, settings: settings)),
            ChangeNotifierProvider.value(value: offer),
            Provider<PurchaseService>.value(value: _FakeStore()..ready()),
            ChangeNotifierProvider<MapProgress>.value(value: progress),
            Provider<ContinentGame>.value(value: ContinentGame(progress, data: _map())),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: opener(),
          ),
        );
      }

      Future<void> tearDownApp() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      }

      // 1. Réglée sur 0 (la fête de région seulement) : une zone conquise n'ouvre rien, même avec 5 zones.
      final byRegion = WelcomeOffer(enabled: true)..afterZones = 0;
      await tester.pumpWidget(app(byRegion, _withZones(5)));
      await zone(tester);
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(byRegion.shownAt, isNull);
      await tearDownApp();

      // 2. Valeur embarquée (3) : rien à 2 zones, la fenêtre à 3, avec la phrase des premières zones.
      final early = WelcomeOffer(enabled: true);
      await tester.pumpWidget(app(early, _withZones(2)));
      await zone(tester);
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(early.shownAt, isNull);
      await tearDownApp();
      await tester.pumpWidget(app(early, _withZones(3)));
      await zone(tester);
      expect(find.byType(WelcomeOfferDialog), findsOneWidget);
      expect(
          find.text('Tes premières zones sont conquises. De quoi partir à l\'assaut des suivantes :'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('offerLater')));
      await tester.pump(const Duration(milliseconds: 400));
      // Une seule fois : la zone suivante ne la rouvre pas.
      await zone(tester);
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      await tearDownApp();

      // 2 bis. Pas de pub plein écran juste avant la fenêtre : la carte le sait avant de l'ouvrir, et rien ne
      // change tant qu'elle ne l'a pas ouverte. Le compteur de pubs n'est pas remis à zéro.
      final fresh = WelcomeOffer(enabled: true);
      final progress = _withZones(3);
      final sinceAd = progress.riddlesSinceAd;
      expect(sinceAd, 15, reason: 'une pub forcée serait due (5 énigmes au moins)');
      await tester.pumpWidget(app(fresh, progress));
      final ctx = tester.element(find.byKey(const ValueKey('zone')));
      expect(welcomeOfferAboutToOpen(ctx, regionCelebrated: false), isTrue);
      expect(
          ContinentAdPolicy.shouldShowAfterConquest(
              now: DateTime.utc(2027, 1, 10),
              firstLaunchDay: DateTime.utc(2027, 1, 1),
              riddlesFoundSinceLastAd: progress.riddlesSinceAd,
              offerWindowNext: welcomeOfferAboutToOpen(ctx, regionCelebrated: false)),
          isFalse);
      expect(fresh.shownAt, isNull, reason: 'demander ne montre rien');
      expect(progress.riddlesSinceAd, sinceAd, reason: 'le compteur de pubs n\'est pas touché');
      // Une fois la fenêtre vue, la pub forcée reprend son cours normal à la conquête suivante.
      await zone(tester);
      expect(find.byType(WelcomeOfferDialog), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('offerLater')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(welcomeOfferAboutToOpen(ctx, regionCelebrated: false), isFalse);
      expect(
          ContinentAdPolicy.shouldShowAfterConquest(
              now: DateTime.utc(2027, 1, 10),
              firstLaunchDay: DateTime.utc(2027, 1, 1),
              riddlesFoundSinceLastAd: progress.riddlesSinceAd,
              offerWindowNext: welcomeOfferAboutToOpen(ctx, regionCelebrated: false)),
          isTrue);
      await tearDownApp();
      // Offre éteinte : la pub n'est jamais retenue.
      await tester.pumpWidget(app(WelcomeOffer(), _withZones(3)));
      expect(welcomeOfferAboutToOpen(tester.element(find.byKey(const ValueKey('zone'))), regionCelebrated: false),
          isFalse);
      await tearDownApp();

      // 3. Joueur déjà loin quand l'offre s'allume : à sa prochaine zone, avec l'autre phrase.
      final late = WelcomeOffer(enabled: true);
      await tester.pumpWidget(app(late, _withZones(9)));
      await zone(tester);
      expect(find.byType(WelcomeOfferDialog), findsOneWidget);
      expect(find.text('Encore une zone conquise. De quoi partir à l\'assaut des suivantes :'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('offerLater')));
      await tester.pump(const Duration(milliseconds: 400));
      await tearDownApp();
    });
  });
}

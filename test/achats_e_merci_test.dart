// Constats E (relecture 2.2.0, constat 2) et F (volet fenêtre) : le même merci
// partout où l'offre est achetée ; fenêtre qui ne s'ouvre pas par-dessus une
// autre ; offre éteinte à distance pendant que la fenêtre est ouverte.
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/ui/welcome_offer_ui.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/models/shop_item.dart';
import 'package:cine_devinette/screens/shop_screen.dart';
import 'package:cine_devinette/services/analytics_service.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/purchase_delivery.dart';
import 'package:cine_devinette/services/purchase_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/welcome_offer.dart';

import 'support/achats_fakes.dart';

const _thanksFr = '30 jokers, 3 jokers rouges et 7 jours sans pub plein écran : c\'est à toi. Merci !';
const _thanksEn = '30 jokers, 3 red jokers and 7 days without full-screen ads: all yours. Thank you!';

Widget _app({required WelcomeOffer offer, required PurchaseService store, required Widget home, String lang = 'fr'}) {
  final save = SaveService();
  final settings = AppSettings(saveService: save);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: offer),
      Provider<PurchaseService>.value(value: store),
    ],
    child: MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
}

FakeStoreService _store() => FakeStoreService()..ready(idOf: (i) => i.storeId);

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}


/// Un test d'écran sur Android : la plateforme simulée est remise à zéro à la fin du corps du test (et pas seulement
/// dans tearDown, trop tard pour la vérification de flutter_test).
void _testWidgetsAndroid(String description, WidgetTesterCallback callback) =>
    testWidgets(description, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await callback(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  _testWidgetsAndroid('Boutique : achat par le bandeau, le merci s\'affiche dans la boutique', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 892));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final offer = WelcomeOffer(enabled: true)..markShown(DateTime.now().subtract(const Duration(hours: 1)));
    await tester.pumpWidget(_app(offer: offer, store: _store(), home: const Scaffold(body: ShopScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('shopNotice')), findsNothing);

    offer.markOwned(); // livré
    await tester.pump();
    expect(find.byKey(const ValueKey('offerBanner')), findsNothing);
    final notice = tester.widget<Text>(find.byKey(const ValueKey('shopNotice'))).data!;
    expect(notice, contains(_thanksFr), reason: 'la même phrase que la fenêtre');
    expect(offer.thanksDue, isFalse, reason: 'dit une seule fois');
    await _end(tester);
    expect(offer.thanksWatchers, 0);
  });

  _testWidgetsAndroid('carte : achat livré sans fenêtre ni Boutique (paiement lent, lancement suivant) : le merci s\'affiche',
      (tester) async {
    final offer = WelcomeOffer(enabled: true);
    await tester.pumpWidget(_app(
        offer: offer,
        store: _store(),
        lang: 'en',
        home: const WelcomeThanksHost(child: Scaffold(body: Text('carte')))));
    offer.markOwned();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_thanksEn), findsOneWidget);
    expect(find.text('🎁 Welcome pack'), findsOneWidget);
    await _end(tester);
  });

  _testWidgetsAndroid('livré avant que l\'écran existe (lancement) : le merci s\'affiche à la première image', (tester) async {
    final offer = WelcomeOffer(enabled: true)..markOwned();
    await tester.pumpWidget(_app(
        offer: offer, store: _store(), home: const WelcomeThanksHost(child: Scaffold(body: Text('carte')))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_thanksFr), findsOneWidget);
    await _end(tester);
  });

  _testWidgetsAndroid('une restauration ne remercie pas', (tester) async {
    final offer = WelcomeOffer(enabled: true);
    await tester.pumpWidget(_app(
        offer: offer, store: _store(), home: const WelcomeThanksHost(child: Scaffold(body: Text('carte')))));
    offer.markOwned(thanks: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_thanksFr), findsNothing);
    await _end(tester);
  });

  _testWidgetsAndroid('la carte ne double pas le merci quand la Boutique est ouverte', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 892));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final offer = WelcomeOffer(enabled: true)..markShown(DateTime.now());
    await tester.pumpWidget(_app(
        offer: offer, store: _store(), home: const WelcomeThanksHost(child: Scaffold(body: ShopScreen()))));
    await tester.pump(const Duration(milliseconds: 300));
    offer.markOwned();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('shopNotice')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await _end(tester);
  });

  _testWidgetsAndroid('feuille de paiement encore devant (jeu pas au premier plan) : le merci attend le retour', (tester) async {
    final offer = WelcomeOffer(enabled: true);
    await tester.pumpWidget(_app(
        offer: offer, store: _store(), home: const WelcomeThanksHost(child: Scaffold(body: Text('carte')))));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    offer.markOwned();
    await tester.pump(const Duration(seconds: 6));
    expect(find.text(_thanksFr), findsNothing, reason: 'il s\'éteindrait sous la feuille de paiement');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_thanksFr), findsOneWidget);
    await _end(tester);
  });

  group('la fenêtre', () {
    Widget opener(WelcomeOffer offer, {required void Function(BuildContext) grab}) => Scaffold(
          body: Builder(builder: (context) {
            grab(context);
            return const SizedBox();
          }),
        );

    _testWidgetsAndroid('pas par-dessus une autre fenêtre : reportée, sans marquer l\'offre vue', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final offer = WelcomeOffer(enabled: true)..afterZones = 0; // moment : la fête d'une région
      late BuildContext screen;
      await tester.pumpWidget(_app(offer: offer, store: _store(), home: opener(offer, grab: (c) => screen = c)));
      showDialog<void>(context: screen, builder: (_) => const AlertDialog(title: Text('Jokers')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await maybeShowWelcomeOffer(screen, regionCelebrated: true);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(offer.shownAt, isNull, reason: 'les 48 heures ne partent pas');
      expect(offer.canShowWindow(productReady: true), isTrue, reason: 'prochaine conquête');

      Navigator.of(screen).pop(); // l'autre fenêtre se ferme
      await tester.pump(const Duration(milliseconds: 400));
      maybeShowWelcomeOffer(screen, regionCelebrated: true);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WelcomeOfferDialog), findsOneWidget);
      expect(offer.shownAt, isNotNull);
      await tester.tap(find.byKey(const ValueKey('offerLater')));
      await tester.pump(const Duration(milliseconds: 400));
      await _end(tester);
    });

    _testWidgetsAndroid('éteinte à distance pendant qu\'elle est ouverte : elle se ferme ; un achat en cours reste livré',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final offer = WelcomeOffer(enabled: true)..afterZones = 0;
      late BuildContext screen;
      await tester.pumpWidget(_app(offer: offer, store: _store(), home: opener(offer, grab: (c) => screen = c)));
      maybeShowWelcomeOffer(screen, regionCelebrated: true);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WelcomeOfferDialog), findsOneWidget);

      offer.enabled = false;
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      expect(offer.owned, isFalse);
      expect(offer.shownAt, isNotNull);
      await _end(tester);
    });

    _testWidgetsAndroid('allumée pendant qu\'elle est fermée : rien ne bouge avant le moment suivant', (tester) async {
      final offer = WelcomeOffer()..afterZones = 0;
      late BuildContext screen;
      await tester.pumpWidget(_app(offer: offer, store: _store(), home: opener(offer, grab: (c) => screen = c)));
      offer.enabled = true;
      await tester.pump();
      expect(find.byType(WelcomeOfferDialog), findsNothing);
      await _end(tester);
    });
  });

  test('livraison et restauration ne dépendent pas de l\'interrupteur : offre éteinte, l\'achat payé est livré', () async {
    final save = SaveService();
    final ads = NoAdService();
    final game = GameState(adService: ads, saveService: save, settings: AppSettings(saveService: save));
    final offer = WelcomeOffer(enabled: false);
    final store = FakeStoreService()
      ..onPurchaseComplete = (item) {
        deliverPurchase(item,
          gameState: game, adService: ads, analytics: AnalyticsService(), welcomeOffer: offer);
      }
      ..onPurchaseRestored = (item) {
        restorePurchase(item, gameState: game, adService: ads, welcomeOffer: offer);
      };
    final red = game.redJokerCount;
    await store.handlePurchaseUpdates([androidPurchase('welcome_pack', status: PurchaseStatus.purchased, orderId: 'GPA.80')]);
    expect(game.redJokerCount, red + 3);
    expect(offer.owned, isTrue);
    expect(offer.thanksDue, isTrue);
    expect(store.acknowledged, ['GPA.80']);

    // Restaurée : notée achetée, sans merci.
    final other = WelcomeOffer(enabled: false);
    final store2 = FakeStoreService()
      ..onPurchaseRestored = (item) {
        restorePurchase(item, gameState: game, adService: ads, welcomeOffer: other);
      };
    await store2.handlePurchaseUpdates([androidPurchase('welcome_pack', orderId: 'GPA.81', acknowledged: true)]);
    expect(other.owned, isTrue);
    expect(other.thanksDue, isFalse);
  });
}

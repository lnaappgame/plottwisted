// Banc de captures de l'offre de bienvenue (2.2.0), sans téléphone : le vrai code, aux tailles des stores, en FR et en EN.
// Sert à relire la fenêtre et le bandeau en grand, et donne la capture qu'Apple demande pour l'examen de l'achat.
//
//   flutter test test/store/vitrine_offre_test.dart --dart-define=CAPTURE=true [--dart-define=OUT=<dossier>]
//
// Le store est un faux : les prix affichés ici sont des exemples (1,99 € et 2,99 € ; $1.99 et $2.79 en anglais).
// Sans CAPTURE, le test déroule les écrans sans rien écrire.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/data/continent_data.dart';
import 'package:cine_devinette/continent/logic/continent_rules.dart';
import 'package:cine_devinette/continent/logic/map_progress.dart';
import 'package:cine_devinette/continent/ui/continent_screen.dart';
import 'package:cine_devinette/continent/ui/welcome_offer_ui.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/models/shop_item.dart';
import 'package:cine_devinette/screens/shop_screen.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/defi_state.dart';
import 'package:cine_devinette/services/enigme_state.dart';
import 'package:cine_devinette/services/game_state.dart';
import 'package:cine_devinette/services/no_ad_service.dart';
import 'package:cine_devinette/services/purchase_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/sound_service.dart';
import 'package:cine_devinette/services/streak_state.dart';
import 'package:cine_devinette/services/welcome_offer.dart';
import 'package:cine_devinette/theme/app_theme.dart';

import 'vitrine_support.dart';

const _out = String.fromEnvironment('OUT', defaultValue: 'build/vitrine-offre');

late ContinentData _shared;

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _HangingHttpClient();
}

class _HangingHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('Url') || name.contains('open') || name.contains('get') || name.contains('post')) {
      return Completer<HttpClientRequest>().future;
    }
    return null;
  }
}

/// Un store qui a déjà répondu, avec des prix d'exemple dans la devise de la langue.
class _ExampleStore extends PurchaseService {
  _ExampleStore(String locale) {
    final eur = locale == 'fr';
    ProductDetails p(String id, String fr, String en, double rawFr, double rawEn) => ProductDetails(
        id: id,
        title: id,
        description: '',
        price: eur ? fr : en,
        rawPrice: eur ? rawFr : rawEn,
        currencyCode: eur ? 'EUR' : 'USD');
    available = true;
    products = {
      'remove_ads': p('remove_ads', '4,99 €', r'$4.99', 4.99, 4.99),
      'jokers_pack_10': p('jokers_pack_10', '2,99 €', r'$2.79', 2.99, 2.79),
      kWelcomePack.storeId: p(kWelcomePack.storeId, '1,99 €', r'$1.99', 1.99, 1.99),
    };
  }

  @override
  Stream<List<PurchaseDetails>> get purchaseUpdates => const Stream.empty();
  @override
  Future<bool> storeIsAvailable() async => true;
  @override
  Future<void> restoreStorePurchases() async {}
  @override
  Future<bool> buyNonConsumableOnStore(PurchaseParam param) async => true;
  @override
  Future<bool> buyConsumableOnStore(PurchaseParam param, {required bool autoConsume}) async => true;
}

class _Harness {
  final String locale;
  _Harness(this.locale);
  final shotKey = GlobalKey();
  final SaveService save = SaveService();
  late final AppSettings settings = AppSettings(saveService: save)
    ..sfxOn = false
    ..vibrationsOn = false
    ..locale = locale;
  late final GameState game = GameState(adService: NoAdService(), saveService: save, settings: settings);
  final MapProgress progress = MapProgress()..coachDone = true;
  late final ContinentGame continent = ContinentGame(progress, data: _shared)..locale = locale;
  final WelcomeOffer offer = WelcomeOffer(enabled: true);
  late final PurchaseService store = _ExampleStore(locale);

  Widget app() => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider(create: (_) => EnigmeState(saveService: save, settings: settings)),
          ChangeNotifierProvider(create: (_) => DefiState(saveService: save)),
          ChangeNotifierProvider(create: (_) => StreakState(saveService: save)),
          Provider(create: (_) => SoundService()),
          Provider.value(value: save),
          ChangeNotifierProvider.value(value: progress),
          Provider.value(value: continent),
          ChangeNotifierProvider.value(value: offer),
          Provider<PurchaseService>.value(value: store),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme:
              withVitrineFallback(buildAppTheme(isLight: settings.isLightTheme, dyslexicMode: settings.dyslexicMode)),
          builder: (context, child) =>
              vitrineFrame(shotKey: shotKey, settings: settings, context: context, child: child!),
          home: const ContinentHome(),
        ),
      );

  /// Une partie où la 3e zone vient d'être conquise : la zone de départ, les
  /// premières images, puis une autre zone écrite de la première région.
  void seed() {
    final map = _shared.map;
    final start = map.startZone, premiere = map.premiereZone!;
    final third = map.zonesOf(start.regionId).firstWhere((z) => z.isWritten && z.id != start.id);
    for (final z in [start, premiere, third]) {
      for (final r in _shared.riddlesOf(z.id)) {
        progress.setStatus(r.key, RiddleStatus.found);
      }
    }
    progress.setLastZone(third.id);
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {int tries = 80}) async {
  for (var i = 0; i < tries && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    await loadVitrineFonts();
    _shared = await ContinentData.load(rootBundle);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('offre de bienvenue : Play, iPhone 6,9 pouces et iPad 13 pouces, en FR et en EN', (tester) async {
    for (final d in [playPhone, iphone69, ipad13]) {
      for (final locale in ['fr', 'en']) {
        final h = _Harness(locale)..seed();
        useDevice(tester, d);
        final previous = HttpOverrides.current;
        HttpOverrides.global = _NoNetwork();
        await tester.pumpWidget(h.app());
        await _waitFor(tester, find.byKey(const ValueKey('continent-view')));
        await vitrineSettle(tester);
        Future<void> shot(String name) => vitrineShot(tester,
            shotKey: h.shotKey, d: d, out: '$_out/${d.name}/$locale/$name', label: '${d.name} $locale $name');
        final ctx = tester.element(find.byType(ContinentScreen, skipOffstage: false));

        // 1. La fenêtre, sur la carte, au retour de la 3e zone conquise.
        expect(h.continent.rules.conquered.length, 3);
        unawaited(maybeShowWelcomeOffer(ctx, regionCelebrated: false));
        await tester.pump();
        await _waitFor(tester, find.byType(WelcomeOfferDialog));
        expect(find.byType(WelcomeOfferDialog), findsOneWidget);
        await vitrineSettle(tester);
        await shot('1-fenetre');
        await tester.tap(find.byKey(const ValueKey('offerLater')));
        await vitrineSettle(tester);
        expect(find.byType(WelcomeOfferDialog), findsNothing);

        // 2. La Boutique, avec le bandeau et son compte à rebours.
        unawaited(showDialog<void>(context: ctx, builder: (_) => const ShopScreen()));
        await tester.pump();
        await _waitFor(tester, find.byKey(const ValueKey('offerBanner')));
        expect(find.byKey(const ValueKey('offerBanner')), findsOneWidget);
        await vitrineSettle(tester);
        await shot('2-boutique');

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
        HttpOverrides.global = previous;
      }
    }
  });
}

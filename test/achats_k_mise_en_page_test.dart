// Constat K (relecture écrans 2.2.0, constats 3, 4 et 14) : à 320 × 640 en
// taille de texte 1,3, rien de l'offre n'est coupé ni ne déborde : titre et
// compte à rebours du bandeau de la Boutique (prix long compris), bandeau
// rouge de la fenêtre sur une ligne, liste des jokers sans « · » en début de ligne.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/continent/ui/welcome_offer_ui.dart';
import 'package:cine_devinette/l10n/app_localizations.dart';
import 'package:cine_devinette/models/shop_item.dart';
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/services/purchase_service.dart';
import 'package:cine_devinette/services/save_service.dart';
import 'package:cine_devinette/services/welcome_offer.dart';
import 'package:cine_devinette/theme/app_theme.dart';

import 'store/vitrine_support.dart';
import 'support/achats_fakes.dart';

FakeStoreService _store(String price) {
  final s = FakeStoreService()..ready(idOf: (i) => i.storeId);
  s.products = {
    ...s.products,
    kWelcomePack.storeId: product(kWelcomePack.storeId, price, 1999),
    'jokers_pack_10': product('jokers_pack_10', price, 900),
  };
  return s;
}

Widget _app({required WelcomeOffer offer, required PurchaseService store, required String lang, required Widget home}) {
  final settings = AppSettings(saveService: SaveService());
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: offer),
      Provider<PurchaseService>.value(value: store),
    ],
    child: MaterialApp(
      locale: Locale(lang),
      theme: withVitrineFallback(buildAppTheme(isLight: false, dyslexicMode: false)),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
      home: home,
    ),
  );
}

/// Tous les textes sous [root] : une seule ligne, rien d'ellipsé ; renvoie le plus petit facteur de réduction
/// d'un FittedBox rencontré.
double _checkNoCut(WidgetTester tester, Finder root, {Set<String> singleLine = const {}}) {
  var minScale = 1.0;
  for (final box in tester.widgetList<FittedBox>(find.descendant(of: root, matching: find.byType(FittedBox)))) {
    expect(box.fit, BoxFit.scaleDown);
  }
  for (final element in find.descendant(of: root, matching: find.byType(RichText)).evaluate()) {
    final p = element.renderObject! as RenderParagraph;
    expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
    if (p.overflow == TextOverflow.ellipsis) {
      fail('texte à ellipse : ${p.text.toPlainText()}');
    }
    if (singleLine.any(p.text.toPlainText().contains)) {
      expect(_lines(p).length, 1, reason: 'sur deux lignes : ${p.text.toPlainText()}');
    }
  }
  for (final fitted in find.descendant(of: root, matching: find.byType(FittedBox)).evaluate()) {
    final ro = fitted.renderObject! as RenderFittedBox;
    final child = ro.child!.size;
    if (child.width > 0 && ro.size.width < child.width) {
      minScale = minScale < ro.size.width / child.width ? minScale : ro.size.width / child.width;
    }
  }
  return minScale;
}


/// Les lignes d'un paragraphe tel qu'il est posé (RenderParagraph n'expose pas computeLineMetrics dans cette version
/// de Flutter) : même texte, même style, même largeur.
List<LineMetrics> _lines(RenderParagraph p) {
  final painter = TextPainter(
    text: p.text,
    textAlign: p.textAlign,
    textDirection: p.textDirection,
    textScaler: p.textScaler,
    maxLines: p.maxLines,
    locale: p.locale,
    strutStyle: p.strutStyle,
    textWidthBasis: p.textWidthBasis,
    textHeightBehavior: p.textHeightBehavior,
  )..layout(maxWidth: p.size.width + 0.5);
  final lines = painter.computeLineMetrics();
  painter.dispose();
  return lines;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadVitrineFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final lang in ['fr', 'en']) {
    for (final price in ['1,99 €', '1 999,00 Ft']) {
      testWidgets('bandeau de la Boutique, 320 dp, texte 1,3, $lang, prix « $price » : rien de coupé', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final offer = WelcomeOffer(enabled: true)
          ..markShown(DateTime.now().subtract(const Duration(hours: 14, minutes: 35)));
        // 320 dp : la boutique est une fenêtre à 40 dp du bord, 20 dp de marge, puis 12 dp dans le bandeau.
        await tester.pumpWidget(_app(
            offer: offer,
            store: _store(price),
            lang: lang,
            home: const Scaffold(body: Center(child: SizedBox(width: 200, child: WelcomeOfferBanner())))));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const ValueKey('offerBanner')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'débordement');
        final scale = _checkNoCut(tester, find.byKey(const ValueKey('offerBanner')));
        // ignore: avoid_print
        print('bandeau $lang $price : réduction minimale ${scale.toStringAsFixed(2)}');
        expect(scale, greaterThan(0.5), reason: 'lisible');
        // Le titre est entier.
        expect(find.byKey(const ValueKey('offerBannerTitle')), findsOneWidget);
        final countdown = tester.widget<Text>(find.byKey(const ValueKey('offerCountdown'))).data!;
        expect(countdown, lang == 'fr' ? contains('encore 33 h 25') : contains('33h 25m left'));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }

    testWidgets('fenêtre, 320 × 640, texte 1,3, $lang : bandeau rouge sur une ligne, pas de « · » en début de ligne',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final offer = WelcomeOffer(enabled: true);
      late BuildContext screen;
      await tester.pumpWidget(_app(
          offer: offer,
          store: _store('1,99 €'),
          lang: lang,
          home: Scaffold(
              body: Builder(builder: (c) {
            screen = c;
            return const SizedBox();
          }))));
      showDialog<void>(context: screen, builder: (_) => const WelcomeOfferDialog());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'débordement');
      final ribbon = find.byKey(const ValueKey('offerRibbon'));
      final p = tester.renderObject<RenderParagraph>(ribbon);
      expect(_lines(p).length, 1, reason: 'une seule ligne');
      final scale = _checkNoCut(tester, find.byType(WelcomeOfferDialog));
      // ignore: avoid_print
      print('fenêtre $lang : réduction minimale ${scale.toStringAsFixed(2)}');
      expect(scale, greaterThan(0.5));
      // Aucun « · » ne commence une ligne : l'espace insécable le retient à la fin de la ligne d'avant.
      for (final element in find.descendant(of: find.byType(WelcomeOfferDialog), matching: find.byType(RichText)).evaluate()) {
        final r = element.renderObject! as RenderParagraph;
        final text = r.text.toPlainText();
        if (!text.contains(' ·')) continue;
        for (final line in _lines(r).skip(1)) {
          final offset = r.getPositionForOffset(Offset(1, line.baseline - line.ascent + 1)).offset;
          expect(text.substring(offset).startsWith('·'), isFalse, reason: 'ligne qui commence par « · » : $text');
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}

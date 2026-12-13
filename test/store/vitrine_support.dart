// Outils communs aux bancs de captures des fiches store (test/store/vitrine_*_test.dart) : formats des stores,
// polices de repli, habillage de l'appli (copie de CineDevinetteApp.builder), contrôles et écriture des PNG.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/continent/ui/common.dart' show regionBackdrop;
import 'package:cine_devinette/services/app_settings.dart';
import 'package:cine_devinette/theme/app_theme.dart';
import 'package:cine_devinette/widgets/blurred_backdrop.dart';
import 'package:cine_devinette/widgets/tablet_scale.dart';

import '../support/app_fonts.dart';

/// Sans CAPTURE, les bancs déroulent leurs écrans (et leurs contrôles) sans rien écrire.
const vitrineCapture = bool.fromEnvironment('CAPTURE');

/// Un format de store : taille en points, densité, marges système (encoche, barre d'accueil).
class StoreDevice {
  final String name;
  final Size points;
  final double dpr;
  final double top, bottom;
  const StoreDevice(this.name, this.points, this.dpr, {required this.top, required this.bottom});
  Size get pixels => points * dpr;
}

const ipad13 = StoreDevice('ipad-13', Size(1024, 1366), 2, top: 24, bottom: 20); // 2048 × 2732
const iphone69 = StoreDevice('iphone-6.9', Size(440, 956), 3, top: 62, bottom: 34); // 1320 × 2868
// Play : 2:1 au plus. 432 × 864 points, la hauteur pour laquelle l'écran de jeu est conçu (860 points, voir
// TabletScale) : 1080 × 2160. En 360 × 720, l'écran d'énigme était coupé.
const playPhone = StoreDevice('play', Size(432, 864), 2.5, top: 24, bottom: 16);

/// Met la vue du test au format [d] (remise à zéro à la fin du test).
void useDevice(WidgetTester tester, StoreDevice d) {
  tester.view.physicalSize = d.pixels;
  tester.view.devicePixelRatio = d.dpr;
  tester.view.padding = FakeViewPadding(top: d.top * d.dpr, bottom: d.bottom * d.dpr);
  tester.view.viewPadding = FakeViewPadding(top: d.top * d.dpr, bottom: d.bottom * d.dpr);
  addTearDown(tester.view.reset);
}

/// Laisse passer du vrai temps (décodage des images, isolats) entre les images.
Future<void> vitrineSettle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _loadFont(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
}

/// Les polices de repli pour les émojis et les symboles (★) : le banc n'a pas les polices du système d'un téléphone.
/// Polices de Windows : le rendu est proche, pas celui d'Apple ni de Google.
const _fallback = ['VitrineEmoji', 'VitrineSymbol'];

/// Polices embarquées du jeu, icônes Material et polices de repli. À appeler dans `setUpAll`.
Future<void> loadVitrineFonts() async {
  await preloadAppFonts();
  final root = Platform.environment['FLUTTER_ROOT'];
  await _loadFont('MaterialIcons', '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  await _loadFont('VitrineEmoji', 'C:/Windows/Fonts/seguiemj.ttf');
  await _loadFont('VitrineSymbol', 'C:/Windows/Fonts/seguisym.ttf');
  // google_fonts donne à chaque style le repli [famille de base] (« LibreFranklin » pour « LibreFranklin_600 »),
  // qui remplace celui du thème. Ces familles de base, jamais chargées par le jeu, servent ici de repli ; une famille
  // n'offre qu'une police par graisse, d'où des copies en mémoire à une autre graisse déclarée (OS/2) :
  // - Libre Franklin : Segoe UI Emoji (couleur, tout sauf ★) en normal et en extra-gras, Segoe UI Symbol (★, émojis
  //   en noir et blanc, tout sauf 🟢) en gras. Relevé du 13/12 (SYMBOLES=true) : ★ y est en demi-gras ou gras, les
  //   icônes des jokers (🟢) en normal, les émojis des boutons en extra-gras ;
  // - Bebas Neue et Lexend : Segoe UI Symbol seul (★ en graisse normale dans les titres).
  final emoji = File('C:/Windows/Fonts/seguiemj.ttf'), symbol = File('C:/Windows/Fonts/seguisym.ttf');
  if (!emoji.existsSync() || !symbol.existsSync()) return;
  final e = emoji.readAsBytesSync(), s = symbol.readAsBytesSync();
  ByteData bd(Uint8List b) => ByteData.sublistView(b);
  await (FontLoader('LibreFranklin')
        ..addFont(Future.value(bd(e)))
        ..addFont(Future.value(bd(_withWeight(s, 700))))
        ..addFont(Future.value(bd(_withWeight(e, 800)))))
      .load();
  for (final family in ['BebasNeue', 'Lexend']) {
    await (FontLoader(family)..addFont(Future.value(bd(s)))).load();
  }
}

/// Copie d'une police TrueType avec une autre graisse déclarée (OS/2.usWeightClass).
Uint8List _withWeight(Uint8List source, int weight) {
  final bytes = Uint8List.fromList(source);
  final data = ByteData.sublistView(bytes);
  for (var i = 0; i < data.getUint16(4); i++) {
    final rec = 12 + 16 * i;
    if (String.fromCharCodes(bytes.sublist(rec, rec + 4)) == 'OS/2') {
      data.setUint16(data.getUint32(rec + 8) + 4, weight);
      return bytes;
    }
  }
  throw StateError('pas de table OS/2');
}

/// Le thème du jeu, avec les polices de repli du banc (sur un téléphone, le système s'en charge).
ThemeData withVitrineFallback(ThemeData t) => t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: _fallback),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: _fallback),
    );

/// L'habillage de CineDevinetteApp.builder (lib/main.dart) à l'identique, dans la frontière de capture [shotKey].
Widget vitrineFrame({required GlobalKey shotKey, required AppSettings settings, required BuildContext context, required Widget child}) =>
    RepaintBoundary(
      key: shotKey,
      child: Container(
        color: AppColors(settings.isLightTheme).bgDeep,
        child: TabletScale(
          scale: tabletScaleFor(MediaQuery.of(context).size),
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(settings.largeText ? 1.3 : 1.0)),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: BackdropScope(image: regionBackdrop(0), child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );

/// Les symboles et émojis à l'écran (caractère, police, graisse, repli). Ponctuation typographique exclue.
Set<String> _symbolsOnScreen(WidgetTester tester) {
  final found = <String>{};
  void visit(InlineSpan span, TextStyle? parent) {
    final style = parent == null ? span.style : parent.merge(span.style);
    if (span is TextSpan) {
      for (final r in (span.text ?? '').runes) {
        if (r < 0x2190 || r == 0x2026 || r == 0x2019 || r == 0x2013 || r == 0x2014 || r == 0xFE0F) continue;
        found.add('${String.fromCharCode(r)} U+${r.toRadixString(16).toUpperCase()} ${style?.fontFamily ?? '?'} '
            '${style?.fontWeight?.value ?? 400} ${style?.fontFamilyFallback ?? const []}');
      }
      for (final c in span.children ?? const <InlineSpan>[]) {
        visit(c, style);
      }
    }
  }

  for (final rp in tester.renderObjectList<RenderParagraph>(find.byType(RichText, skipOffstage: true))) {
    visit(rp.text, null);
  }
  return found;
}

/// Contrôle l'écran puis, avec CAPTURE, l'écrit en PNG dans [out] (chemin sans « .png »). Échoue sur une erreur de
/// rendu, un « Bientôt », un mot de testeur, ou un symbole qu'aucune police du banc ne dessine (case vide à l'image).
Future<void> vitrineShot(WidgetTester tester,
    {required GlobalKey shotKey, required StoreDevice d, required String out, required String label}) async {
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e, onError: (_, __) {});
    }
  });
  await vitrineSettle(tester, frames: 3);
  expect(tester.takeException(), isNull, reason: '$label : erreur de rendu');
  for (final banned in ['Bientôt', 'bientôt', 'Coming soon', 'coming soon', 'TEST', 'testeur']) {
    expect(find.textContaining(banned), findsNothing, reason: '$label : « $banned » à l\'écran');
  }
  for (final s in _symbolsOnScreen(tester)) {
    final parts = s.split(' ');
    final weight = int.parse(parts[3]);
    final missing = switch (s.substring(s.indexOf('['))) {
      '[LibreFranklin]' => weight >= 600 && weight < 800 ? {'U+1F7E2'} : {'U+2605'},
      '[BebasNeue]' || '[Lexend]' => {'U+1F7E2'},
      _ => const <String>{},
    };
    expect(missing.contains(parts[1]), isFalse, reason: '$label : « ${parts[0]} » sans police ($s)');
    // ignore: avoid_print
    if (const bool.fromEnvironment('SYMBOLES')) print('$label : $s');
  }
  if (!vitrineCapture) return;
  await tester.runAsync(() async {
    final ro = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await ro.toImage(pixelRatio: d.dpr);
    expect((image.width, image.height), (d.pixels.width.round(), d.pixels.height.round()));
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    File('$out.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png.buffer.asUint8List());
  });
}

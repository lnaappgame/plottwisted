import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'scifi_background.dart';

/// Fond des pages lancées depuis la carte (Plot Twisted 2 — Continent) : le
/// gros plan d'une région, flouté et assombri (vignette), sous un Scaffold
/// transparent. Même rôle que SciFiScaffold : seule la toile de fond change,
/// la page posée dessus reste identique.
class BlurredBackdropScaffold extends StatelessWidget {
  final ImageProvider image;
  final Widget body;
  const BlurredBackdropScaffold({super.key, required this.image, required this.body});

  @override
  Widget build(BuildContext context) {
    // Thème clair de la v1 : voile clair, pour que le texte foncé reste lisible.
    final light = Theme.of(context).brightness == Brightness.light;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: light ? const Color(0xFFF2EDE1) : const Color(0xFF0C0906)),
        // Le flou déborde de son cadre (environ 3 sigma) : sur iPad, il teintait le bord des bandes sombres de part et
        // d'autre de la colonne de 520 points. Coupé net ici ; rien ne change sur téléphone (le débord y sortait de
        // l'écran).
        ClipRect(
          child: RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7, tileMode: TileMode.clamp),
              child: Image(
                image: image,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.low,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        // Voilé, plus fort sur les bords (vignette), pour que le texte de la
        // page reste aussi lisible que sur le fond uni de la v1.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.2),
              radius: 1.15,
              colors: light
                  ? const [Color(0xC7F2EDE1), Color(0xEBF2EDE1)]
                  : const [Color(0xA60C0906), Color(0xE60C0906)],
              stops: const [0.35, 1.0],
            ),
          ),
        ),
        Scaffold(backgroundColor: Colors.transparent, body: body),
      ],
    );
  }
}

/// Fond donné aux écrans de la v1 posés au-dessus (Défi du jour, Énigme de
/// la semaine, multijoueur, Halloween…) : tout SciFiScaffold en dessous
/// prend ce gros plan flouté au lieu du fond animé de la v1. Posé une fois
/// pour toute l'app (main.dart), et remplacé par lieu (îles de la carte).
class BackdropScope extends InheritedWidget {
  final ImageProvider image;
  const BackdropScope({super.key, required this.image, required super.child});

  static ImageProvider? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BackdropScope>()?.image;

  @override
  bool updateShouldNotify(BackdropScope old) => old.image != image;
}

/// Le fond flouté si [image] est donné, sinon celui du BackdropScope, sinon
/// le fond animé de la v1.
class AdaptiveBackdropScaffold extends StatelessWidget {
  final ImageProvider? image;
  final Color baseColor;
  final Widget body;
  const AdaptiveBackdropScaffold({super.key, required this.image, required this.baseColor, required this.body});

  @override
  Widget build(BuildContext context) {
    final img = image;
    if (img != null) return BlurredBackdropScaffold(image: img, body: body);
    return SciFiScaffold(baseColor: baseColor, body: body);
  }
}

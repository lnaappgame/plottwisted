import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'no_ad_service.dart';

/// Navigateur racine de l'appli : la version web de test montre ses pubs
/// simulées depuis le service de pubs, qui n'a pas de contexte à lui.
final GlobalKey<NavigatorState> kRootNavigatorKey = GlobalKey<NavigatorState>();

/// Pubs de la version web de test (voir kWebTest) : aucune requête AdMob,
/// mais une fenêtre « Publicité (simulée) » de quelques secondes, aux mêmes
/// moments que les vraies pubs. Le testeur ressent ainsi le vrai rythme du jeu
/// (vidéo contre un joker, pub forcée après une zone conquise selon la règle
/// de la carte). Le « Sans pub » est respecté comme dans le vrai jeu.
class SimulatedAdService extends NoAdService {
  SimulatedAdService({super.analytics});

  static const int forcedSeconds = 3;
  static const int rewardedSeconds = 5;

  Future<void> _show({required String title, required String body, required int seconds}) async {
    final context = kRootNavigatorKey.currentContext;
    if (context == null) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SimulatedAd(title: title, body: body, seconds: seconds),
    );
  }

  @override
  Future<void> showForcedAd({String? placement}) async {
    forcedRequested++;
    if (isCurrentlyAdFree) return;
    await _show(
      title: 'Publicité (simulée)',
      body: 'Dans le vrai jeu, une courte pub passerait ici.',
      seconds: forcedSeconds,
    );
  }

  @override
  Future<bool> showRewardedAdForJoker() async {
    rewardedShown++;
    await _show(
      title: 'Vidéo (simulée)',
      body: 'Dans le vrai jeu, une vidéo de quelques secondes te donnerait ce joker.',
      seconds: rewardedSeconds,
    );
    return true;
  }
}

class _SimulatedAd extends StatefulWidget {
  final String title;
  final String body;
  final int seconds;
  const _SimulatedAd({required this.title, required this.body, required this.seconds});

  @override
  State<_SimulatedAd> createState() => _SimulatedAdState();
}

class _SimulatedAdState extends State<_SimulatedAd> {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_left <= 1) {
        t.cancel();
        Navigator.of(context).pop();
        return;
      }
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        key: const ValueKey('simulatedAd'),
        backgroundColor: const Color(0xFF1A1410),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('📺', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 8),
              Text(widget.title, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22)),
              const SizedBox(height: 8),
              Text(widget.body,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 13, color: const Color(0xFFCFC3AE)).copyWith(height: 1.4)),
              const SizedBox(height: 14),
              Text('$_left',
                  key: const ValueKey('simulatedAdCountdown'),
                  style: AppTextStyles.display(size: 28, color: AppColors.goldBright)),
            ],
          ),
        ),
      ),
    );
  }
}

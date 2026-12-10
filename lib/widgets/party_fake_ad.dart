import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Fausse pub en plein écran, pour tester le déroulé sur le web (où AdMob
/// n'existe pas). Le bouton « Fermer » n'apparaît qu'après [closeAfter].
class PartyFakeAd extends StatefulWidget {
  final String title;
  final String body;
  final String closeLabel;
  final Duration closeAfter;
  const PartyFakeAd({
    super.key,
    required this.title,
    required this.body,
    required this.closeLabel,
    this.closeAfter = const Duration(seconds: 3),
  });

  @override
  State<PartyFakeAd> createState() => _PartyFakeAdState();
}

class _PartyFakeAdState extends State<PartyFakeAd> {
  bool _canClose = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.closeAfter, () {
      if (mounted) setState(() => _canClose = true);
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
      canPop: _canClose,
      child: Scaffold(
        key: const ValueKey('partyFakeAd'),
        backgroundColor: const Color(0xFF1B1B2F),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(widget.title,
                    textAlign: TextAlign.center, style: AppTextStyles.display(size: 44, color: AppColors.goldBright)),
                const SizedBox(height: 16),
                Text(widget.body,
                    textAlign: TextAlign.center, style: AppTextStyles.body(size: 16, color: Colors.white70)),
                const SizedBox(height: 32),
                if (_canClose)
                  ElevatedButton(
                    key: const ValueKey('partyFakeAdClose'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(widget.closeLabel, style: AppTextStyles.display(size: 22)),
                  )
                else
                  const SizedBox(height: 48, child: Center(child: CircularProgressIndicator())),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

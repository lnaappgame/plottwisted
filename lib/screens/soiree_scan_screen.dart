import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/app_settings.dart';
import '../soiree/party_room.dart';
import '../theme/app_theme.dart';

/// Scan du QR code d'une soirée, affiché sur le téléphone de l'hôte.
///
/// La caméra n'est demandée qu'ici, quand le joueur a touché « Scanner le
/// QR code » ; s'il refuse, il tape le code à la main. L'écran se ferme sur
/// le premier QR de soirée reconnu et renvoie son code (4 lettres) ; les
/// autres QR codes sont ignorés. Aucune image n'est enregistrée.
class SoireeScanScreen extends StatefulWidget {
  const SoireeScanScreen({super.key});

  /// Ouvre le scan ; renvoie le code du salon, ou null si le joueur revient.
  static Future<String?> open(BuildContext context) =>
      Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const SoireeScanScreen()));

  @override
  State<SoireeScanScreen> createState() => _SoireeScanScreenState();
}

class _SoireeScanScreenState extends State<SoireeScanScreen> {
  final MobileScannerController _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final code = PartyRoomCode.fromScan(barcode.rawValue ?? '');
      if (code != null) {
        _done = true;
        Navigator.of(context).pop(code);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: colors.bgDeep,
        foregroundColor: AppColors.goldBright,
        title: Text(t.partyScanTitle, style: AppTextStyles.display(size: 20)),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  error.errorCode == MobileScannerErrorCode.permissionDenied ? t.partyScanDenied : t.partyScanError,
                  key: const ValueKey('partyScanError'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ),
          ),
          // Cadre de visée.
          IgnorePointer(
            child: Center(
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.goldBright, width: 3),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 32,
            child: Text(
              t.partyScanHint,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: Colors.white)
                  .copyWith(shadows: const [Shadow(blurRadius: 6)]),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/app_settings.dart';
import '../services/game_state.dart';
import '../soiree/party_room.dart';
import '../soiree/party_room_firestore.dart';
import '../soiree/party_room_session.dart';
import '../theme/app_theme.dart';
import '../widgets/scifi_background.dart';
import '../widgets/soiree_widgets.dart';
import 'soiree_room_screen.dart';
import 'soiree_scan_screen.dart';

/// Prénom proposé par défaut : le pseudo du joueur s'il l'a choisi, rien
/// sinon (« Cinéphile » n'est pas un prénom).
String soireeDefaultFirstName(String playerName) {
  final name = playerName.trim();
  if (name == AppSettings.kDefaultPlayerNameFr || name == AppSettings.kDefaultPlayerNameUs) return '';
  return name.length > PartyRoomLimits.maxNameLength ? name.substring(0, PartyRoomLimits.maxNameLength) : name;
}

/// Dernier code saisi : retrouvé si le joueur revient après une coupure.
String _lastCode = '';

/// Rejoindre une soirée : le code de 4 lettres affiché chez l'hôte, et le
/// prénom. L'équipe se choisit ensuite dans le salon.
class SoireeJoinScreen extends StatefulWidget {
  final PartyBackendConnector? connect;

  /// Code déjà connu (lien vers la soirée).
  final String? initialCode;

  /// Scan du QR code : renvoie le code du salon, ou null. La caméra par
  /// défaut (SoireeScanScreen) ; remplaçable dans les tests.
  final Future<String?> Function(BuildContext context)? scan;

  const SoireeJoinScreen({super.key, this.connect, this.initialCode, this.scan});

  @override
  State<SoireeJoinScreen> createState() => _SoireeJoinScreenState();
}

class _SoireeJoinScreenState extends State<SoireeJoinScreen> {
  late final TextEditingController _code =
      TextEditingController(text: PartyRoomCode.normalize(widget.initialCode ?? _lastCode));
  TextEditingController? _name;
  bool _busy = false;
  String? _error;

  /// Comment le code est arrivé, pour `party_join` : 'code' (tapé) ou 'qr'.
  String _via = 'code';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _name ??= TextEditingController(text: soireeDefaultFirstName(context.read<AppSettings>().playerName));
  }

  @override
  void dispose() {
    _code.dispose();
    _name?.dispose();
    super.dispose();
  }

  bool get _ready => PartyRoomCode.isValid(_code.text) && _name!.text.trim().isNotEmpty;

  /// Scanner le QR code affiché chez l'hôte. La caméra n'est demandée qu'à
  /// ce moment-là ; la saisie du code reste possible.
  Future<void> _scan() async {
    if (_busy) return;
    final code = await (widget.scan ?? SoireeScanScreen.open)(context);
    if (code == null || !mounted) return;
    setState(() {
      _code.text = code;
      _via = 'qr';
      _error = null;
    });
    if (_ready) await _join();
  }

  Future<void> _join() async {
    if (!_ready || _busy) return;
    final t = AppLocalizations.of(context);
    final analytics = context.read<GameState>().analytics;
    setState(() {
      _busy = true;
      _error = null;
    });
    final backend = await (widget.connect ?? connectFirestorePartyBackend)();
    if (!mounted) return;
    if (backend == null) {
      setState(() {
        _busy = false;
        _error = t.partyErrorUnavailable;
      });
      return;
    }
    final result = await PartyRoomSession.join(backend: backend, code: _code.text, name: _name!.text);
    if (!mounted) {
      await result.session?.dispose();
      return;
    }
    final session = result.session;
    if (session == null) {
      setState(() {
        _busy = false;
        _error = switch (result.error) {
          PartyJoinError.unavailable => t.partyErrorUnavailable,
          PartyJoinError.notFound => t.partyErrorNotFound,
          PartyJoinError.expired => t.partyErrorExpired,
          PartyJoinError.ended => t.partyErrorEnded,
          _ => t.partyErrorNetwork,
        };
      });
      return;
    }
    _lastCode = session.code;
    if (session.isNewMember) analytics.logPartyJoin(via: _via);
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SoireeRoomScreen(session: session)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);

    Widget section(String label) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(label,
              style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: AppColors.gold)
                  .copyWith(letterSpacing: 1.5)),
        );

    InputDecoration decoration(String hint) => InputDecoration(
          counterText: '',
          isDense: true,
          filled: true,
          fillColor: colors.bgPanel,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        );

    return SciFiScaffold(
      baseColor: colors.bgDeep,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InkWell(
                    key: const ValueKey('partyJoinBack'),
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: colors.bgPanel, borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.arrow_back, color: AppColors.goldBright, size: 18),
                    ),
                  ),
                  Expanded(
                    child: Text(t.partyJoinTitle, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22)),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
              section(t.partyCodeLabel),
              TextField(
                key: const ValueKey('partyJoinCode'),
                controller: _code,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: [_CodeFormatter()],
                onChanged: (_) => setState(() => _via = 'code'),
                style: AppTextStyles.display(size: 44, color: AppColors.goldBright).copyWith(letterSpacing: 14),
                decoration: decoration('• • • •'),
              ),
              const SizedBox(height: 6),
              Text(t.partyJoinCodeHelp,
                  textAlign: TextAlign.center, style: AppTextStyles.body(size: 12, color: colors.muted)),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const ValueKey('partyJoinScan'),
                onPressed: _busy ? null : _scan,
                icon: const Icon(Icons.qr_code_scanner, color: AppColors.goldBright),
                label: Text(t.partyJoinScan, style: AppTextStyles.display(size: 17, color: AppColors.goldBright)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: const BorderSide(color: AppColors.gold, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              section(t.partyYourName),
              TextField(
                key: const ValueKey('partyJoinName'),
                controller: _name,
                maxLength: PartyRoomLimits.maxNameLength,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _join(),
                style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: colors.cream),
                decoration: decoration(t.partyYourNameHint),
              ),
              const SizedBox(height: 22),
              if (_error != null) ...[
                Text(_error!,
                    key: const ValueKey('partyJoinError'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.redBright)),
                const SizedBox(height: 10),
              ],
              PartyButton(
                buttonKey: const ValueKey('partyJoinGo'),
                label: _busy ? t.partyConnecting : t.partyJoinGo,
                onPressed: _ready && !_busy ? _join : null,
              ),
              const SizedBox(height: 8),
              Text(t.partyNoAds, textAlign: TextAlign.center, style: AppTextStyles.body(size: 11, color: colors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Code de salon : majuscules, lettres du code seulement, 4 au plus.
class _CodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = PartyRoomCode.normalize(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/app_settings.dart';
import '../soiree/party_config.dart';
import '../theme/app_theme.dart';
import '../widgets/scifi_background.dart';
import '../widgets/soiree_widgets.dart';
import 'soiree_party_screen.dart';

/// Configuration d'une soirée : Famille ou Amis, joueurs, équipes (2 à 4,
/// noms et couleurs) et maître du jeu.
class SoireeSetupScreen extends StatefulWidget {
  const SoireeSetupScreen({super.key});

  @override
  State<SoireeSetupScreen> createState() => _SoireeSetupScreenState();
}

class _SoireeSetupScreenState extends State<SoireeSetupScreen> {
  PartyMode _mode = PartyMode.family;
  int _players = 4;
  int _teamCount = 2;

  /// Réponse à « un joueur veut-il être MJ ? » (nombre impair seulement).
  bool _dedicatedGm = false;
  List<TextEditingController>? _names;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _names ??= [
      for (final n in AppLocalizations.of(context).partyTeamDefaultNames.split('|')) TextEditingController(text: n),
    ];
  }

  @override
  void dispose() {
    for (final c in _names ?? const <TextEditingController>[]) {
      c.dispose();
    }
    super.dispose();
  }

  GmMode get _gm => PartyConfig.offersDedicatedGm(_players) && _dedicatedGm ? GmMode.dedicated : GmMode.rotating;

  PartyConfig _config(String locale) => PartyConfig(
        mode: _mode,
        players: _players,
        teams: [for (var t = 0; t < _teamCount; t++) PartyTeam(_names![t].text.trim(), t)],
        gm: _gm,
        seed: math.Random().nextInt(1 << 31),
        locale: locale,
      );

  void _start() {
    final config = _config(context.read<AppSettings>().locale);
    if (!config.isValid) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SoireePartyScreen(config: config)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    final config = _config(settings.locale);
    final error = config.error;

    Widget section(String label) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(label, style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: AppColors.gold)
              .copyWith(letterSpacing: 1.5)),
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
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: colors.bgPanel, borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.arrow_back, color: AppColors.goldBright, size: 18),
                    ),
                  ),
                  Expanded(
                    child: Text(t.partyTitle, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22)),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
              const SizedBox(height: 12),
              Text(t.partyIntro,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 13, color: colors.cream).copyWith(height: 1.4)),
              section(t.partyAudience),
              Row(
                children: [
                  for (final m in PartyMode.values) ...[
                    if (m != PartyMode.values.first) const SizedBox(width: 10),
                    Expanded(
                      child: _Choice(
                        key: ValueKey('partyMode:${m.name}'),
                        label: m == PartyMode.family ? t.partyModeFamily : t.partyModeFriends,
                        selected: _mode == m,
                        colors: colors,
                        onTap: () => setState(() => _mode = m),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(_mode == PartyMode.family ? t.partyModeFamilyHelp : t.partyModeFriendsHelp,
                  style: AppTextStyles.body(size: 12, color: colors.muted).copyWith(height: 1.4)),
              section(t.partyPlayers),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RoundIcon(
                    key: const ValueKey('partyPlayersMinus'),
                    icon: Icons.remove,
                    colors: colors,
                    onTap: _players > PartyConfig.minPlayers ? () => setState(() => _players--) : null,
                  ),
                  SizedBox(
                    width: 70,
                    child: Text('$_players',
                        key: const ValueKey('partyPlayersCount'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.display(size: 30)),
                  ),
                  _RoundIcon(
                    key: const ValueKey('partyPlayersPlus'),
                    icon: Icons.add,
                    colors: colors,
                    onTap: _players < PartyConfig.maxPlayers ? () => setState(() => _players++) : null,
                  ),
                ],
              ),
              section(t.partyTeams),
              Row(
                children: [
                  for (var n = PartyConfig.minTeams; n <= PartyConfig.maxTeams; n++) ...[
                    if (n != PartyConfig.minTeams) const SizedBox(width: 10),
                    Expanded(
                      child: _Choice(
                        key: ValueKey('partyTeams:$n'),
                        label: '$n',
                        selected: _teamCount == n,
                        colors: colors,
                        onTap: () => setState(() => _teamCount = n),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < _teamCount; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(color: kPartyTeamColors[i], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _names![i],
                          maxLength: 18,
                          onChanged: (_) => setState(() {}),
                          style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: colors.cream),
                          decoration: InputDecoration(
                            counterText: '',
                            isDense: true,
                            filled: true,
                            fillColor: colors.bgPanel,
                            hintText: t.partyTeamNameHint,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              section(t.partyGm),
              if (PartyConfig.offersDedicatedGm(_players)) ...[
                Text(t.partyGmOddQuestion,
                    style: AppTextStyles.body(size: 12, color: colors.cream).copyWith(height: 1.4)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _Choice(
                        key: const ValueKey('partyGm:dedicated'),
                        label: t.partyGmDedicated,
                        selected: _dedicatedGm,
                        colors: colors,
                        onTap: () => setState(() => _dedicatedGm = true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Choice(
                        key: const ValueKey('partyGm:rotating'),
                        label: t.partyGmRotating,
                        selected: !_dedicatedGm,
                        colors: colors,
                        onTap: () => setState(() => _dedicatedGm = false),
                      ),
                    ),
                  ],
                ),
              ] else
                Text(t.partyGmRotatingHelp,
                    style: AppTextStyles.body(size: 12, color: colors.muted).copyWith(height: 1.4)),
              const SizedBox(height: 22),
              if (error != null) ...[
                Text(
                  switch (error) {
                    PartyConfigError.emptyTeamName => t.partyErrorTeamName,
                    _ => t.partyErrorPlayers(PartyConfig.minPlayersFor(_teamCount, _gm)),
                  },
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.redBright),
                ),
                const SizedBox(height: 10),
              ],
              PartyButton(
                buttonKey: const ValueKey('partyStart'),
                label: t.partyStart,
                onPressed: error == null ? _start : null,
              ),
              const SizedBox(height: 8),
              Text(t.partyNoAds,
                  textAlign: TextAlign.center, style: AppTextStyles.body(size: 11, color: colors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final AppColors colors;
  final VoidCallback onTap;
  const _Choice({super.key, required this.label, required this.selected, required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.crimson : colors.bgPanel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.3)),
        ),
        child: Text(label,
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
                size: 13, weight: FontWeight.w800, color: selected ? Colors.white : AppColors.goldBright)),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final AppColors colors;
  final VoidCallback? onTap;
  const _RoundIcon({super.key, required this.icon, required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: colors.bgPanel,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.gold.withValues(alpha: onTap == null ? 0.15 : 0.6)),
        ),
        child: Icon(icon, color: onTap == null ? colors.muted : AppColors.goldBright),
      ),
    );
  }
}

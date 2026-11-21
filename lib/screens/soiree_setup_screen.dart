import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/soirees_data.dart';
import '../l10n/app_localizations.dart';
import '../services/app_settings.dart';
import '../soiree/party_config.dart';
import '../soiree/party_content.dart';
import '../soiree/party_room.dart';
import '../soiree/party_room_firestore.dart';
import '../soiree/party_room_session.dart';
import '../theme/app_theme.dart';
import '../widgets/scifi_background.dart';
import '../widgets/soiree_widgets.dart';
import 'soiree_join_screen.dart';
import 'soiree_party_screen.dart';
import 'soiree_room_screen.dart';

/// Configuration d'une soirée : chacun son téléphone (salon en ligne) ou un
/// seul téléphone, Famille ou Amis, équipes (2 à 4, noms et couleurs), et,
/// sur un seul téléphone, joueurs et maître du jeu.
class SoireeSetupScreen extends StatefulWidget {
  /// Connexion au salon en ligne ; Firestore par défaut.
  final PartyBackendConnector? connect;

  /// Date locale du jour (tests) ; l'horloge du téléphone par défaut. Sert au
  /// verrouillage de la soirée de Noël jusqu'au 18 décembre.
  final DateTime Function()? now;

  const SoireeSetupScreen({super.key, this.connect, this.now});

  @override
  State<SoireeSetupScreen> createState() => _SoireeSetupScreenState();
}

class _SoireeSetupScreenState extends State<SoireeSetupScreen> {
  /// Chacun son téléphone (décision de Damien) ; un seul téléphone en
  /// secours.
  PartyLink _link = PartyLink.connected;
  PartyMode _mode = PartyMode.family;

  /// Soirée choisie (contenu) : tous les téléphones du salon jouent la même.
  SoireeContent _content = kSoirees.first;
  int _players = 4;
  int _teamCount = 2;

  /// Réponse à « un joueur veut-il être MJ ? » (nombre impair seulement).
  bool _dedicatedGm = false;
  List<TextEditingController>? _names;
  TextEditingController? _hostName;

  /// Création du salon en cours, et son erreur éventuelle.
  bool _busy = false;
  String? _connectError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _names ??= [
      for (final n in AppLocalizations.of(context).partyTeamDefaultNames.split('|')) TextEditingController(text: n),
    ];
    if (_hostName == null) {
      final player = context.read<AppSettings>().playerName;
      _hostName = TextEditingController(text: soireeDefaultFirstName(player));
    }
  }

  @override
  void dispose() {
    for (final c in _names ?? const <TextEditingController>[]) {
      c.dispose();
    }
    _hostName?.dispose();
    super.dispose();
  }

  bool get _connected => _link == PartyLink.connected;

  bool _unlocked(SoireeContent s) => isSoireeUnlocked(s, now: widget.now?.call());

  List<PartyTeam> get _teams => [for (var t = 0; t < _teamCount; t++) PartyTeam(_names![t].text.trim(), t)];

  Future<void> _create() async {
    final t = AppLocalizations.of(context);
    final locale = context.read<AppSettings>().locale;
    final name = _hostName!.text.trim();
    if (name.isEmpty || _teams.any((team) => team.name.isEmpty) || !_unlocked(_content)) return;
    setState(() {
      _busy = true;
      _connectError = null;
    });
    final backend = await (widget.connect ?? connectFirestorePartyBackend)();
    if (!mounted) return;
    if (backend == null) {
      setState(() {
        _busy = false;
        _connectError = t.partyErrorUnavailable;
      });
      return;
    }
    try {
      final session = await PartyRoomSession.create(
        backend: backend,
        hostName: name,
        mode: _mode,
        teams: _teams,
        locale: locale,
        content: _content.id,
      );
      if (!mounted) {
        await session.dispose();
        return;
      }
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SoireeRoomScreen(session: session)));
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _connectError = t.partyErrorNetwork;
        });
      }
    }
  }

  void _openJoin() => Navigator.of(context)
      .pushReplacement(MaterialPageRoute(builder: (_) => SoireeJoinScreen(connect: widget.connect)));

  GmMode get _gm => PartyConfig.offersDedicatedGm(_players, teamCount: _teamCount) && _dedicatedGm ? GmMode.dedicated : GmMode.rotating;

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
    if (!config.isValid || !_unlocked(_content)) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SoireePartyScreen(config: config, content: _content)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final t = AppLocalizations.of(context);
    final config = _config(settings.locale);
    final error = config.error;
    // Mode connecté : les joueurs et le MJ se décident dans le salon ; il
    // faut un prénom et des noms d'équipe.
    final String? connectedError = _hostName!.text.trim().isEmpty
        ? t.partyErrorName
        : _teams.any((team) => team.name.isEmpty)
            ? t.partyErrorTeamName
            : null;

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
              const SizedBox(height: 6),
              Text(t.partyRulesJudging,
                  key: const ValueKey('partyRulesJudging'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 12, color: colors.muted).copyWith(height: 1.4)),
              const SizedBox(height: 12),
              OutlinedButton(
                key: const ValueKey('partyJoinOpen'),
                onPressed: _busy ? null : _openJoin,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: const BorderSide(color: AppColors.gold, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(t.partyJoinOpen,
                    textAlign: TextAlign.center, style: AppTextStyles.display(size: 18, color: AppColors.goldBright)),
              ),
              section(t.partyHowToPlay),
              Row(
                children: [
                  for (final l in [PartyLink.connected, PartyLink.single]) ...[
                    if (l == PartyLink.single) const SizedBox(width: 10),
                    Expanded(
                      child: _Choice(
                        key: ValueKey('partyLink:${l.name}'),
                        label: l == PartyLink.connected ? t.partyLinkConnected : t.partyLinkSingle,
                        selected: _link == l,
                        colors: colors,
                        onTap: () => setState(() => _link = l),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(_connected ? t.partyLinkConnectedHelp : t.partyLinkSingleHelp,
                  style: AppTextStyles.body(size: 12, color: colors.muted).copyWith(height: 1.4)),
              if (_connected) ...[
                section(t.partyYourName),
                TextField(
                  key: const ValueKey('partyHostName'),
                  controller: _hostName,
                  maxLength: PartyRoomLimits.maxNameLength,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: colors.cream),
                  decoration: InputDecoration(
                    counterText: '',
                    isDense: true,
                    filled: true,
                    fillColor: colors.bgPanel,
                    hintText: t.partyYourNameHint,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
              ],
              section(t.partySoireeSection),
              for (final s in kSoirees) ...[
                _SoireeCard(
                  key: ValueKey('partyContent:${s.id}'),
                  soiree: s,
                  locale: settings.locale,
                  selected: _content.id == s.id,
                  lockedLabel: _unlocked(s) ? null : t.partySoireeLocked(s.unlockLabelFor(settings.locale)),
                  colors: colors,
                  onTap: () => setState(() => _content = s),
                ),
                const SizedBox(height: 8),
              ],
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
              if (!_connected) ...[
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
              ],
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
              if (_connected)
                Text(t.partyConnectedRolesHelp,
                    style: AppTextStyles.body(size: 12, color: colors.muted).copyWith(height: 1.4))
              else if (PartyConfig.offersDedicatedGm(_players, teamCount: _teamCount)) ...[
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
              if (_connected) ...[
                if ((_connectError ?? connectedError) case final message?) ...[
                  Text(
                    message,
                    key: const ValueKey('partySetupError'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.redBright),
                  ),
                  const SizedBox(height: 10),
                ],
                PartyButton(
                  buttonKey: const ValueKey('partyCreate'),
                  label: _busy ? t.partyConnecting : t.partyCreate,
                  onPressed: connectedError == null && !_busy ? _create : null,
                ),
              ] else ...[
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
              ],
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

/// Une soirée au choix : son nom, une phrase, et « Disponible le 18
/// décembre » tant qu'elle est verrouillée (elle reste visible, sans
/// pouvoir être choisie).
class _SoireeCard extends StatelessWidget {
  final SoireeContent soiree;
  final String locale;
  final bool selected;
  final String? lockedLabel;
  final AppColors colors;
  final VoidCallback onTap;
  const _SoireeCard({
    super.key,
    required this.soiree,
    required this.locale,
    required this.selected,
    required this.lockedLabel,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final locked = lockedLabel != null;
    return Opacity(
      opacity: locked ? 0.6 : 1,
      child: InkWell(
        onTap: locked ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected && !locked ? AppColors.crimson : colors.bgPanel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected && !locked ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              if (locked) const Padding(
                padding: EdgeInsets.only(right: 10),
                child: Icon(Icons.lock_outline, size: 18, color: AppColors.goldBright),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(soiree.titleFor(locale),
                        style: AppTextStyles.body(
                            size: 14,
                            weight: FontWeight.w800,
                            color: selected && !locked ? Colors.white : AppColors.goldBright)),
                    Text(lockedLabel ?? soiree.blurbFor(locale),
                        key: locked ? ValueKey('partyContentLocked:${soiree.id}') : null,
                        style: AppTextStyles.body(size: 12, color: selected && !locked ? Colors.white70 : colors.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

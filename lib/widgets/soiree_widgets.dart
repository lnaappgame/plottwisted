import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../soiree/party_config.dart';
import '../soiree/party_content.dart';
import '../theme/app_theme.dart';
import 'soiree_anim.dart';

/// Couleurs des équipes du mode Soirée : rouge, bleu, vert, jaune.
const List<Color> kPartyTeamColors = [
  Color(0xFFB3202E),
  Color(0xFF2F6DA3),
  Color(0xFF3F8A4F),
  Color(0xFFD9A520),
];

Color partyTeamColor(PartyTeam team) => kPartyTeamColors[team.color % kPartyTeamColors.length];

/// Texte lisible sur la couleur de l'équipe (foncé sur le jaune).
Color partyTeamInk(PartyTeam team) => team.color % kPartyTeamColors.length == 3 ? const Color(0xFF161210) : Colors.white;

/// Bandeau des scores : une pastille par équipe.
class PartyScoreStrip extends StatelessWidget {
  final List<PartyTeam> teams;
  final List<int> scores;

  /// Équipe mise en avant (celle qui joue), ou null.
  final int? highlight;
  const PartyScoreStrip({super.key, required this.teams, required this.scores, this.highlight});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var t = 0; t < teams.length; t++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: partyTeamColor(teams[t]).withValues(alpha: highlight == t ? 1 : 0.75),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: highlight == t ? AppColors.goldBright : Colors.transparent, width: 2),
            ),
            child: PartyPulse(
              value: scores[t],
              child: Text(
                '${teams[t].name} · ${scores[t]}',
                style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: partyTeamInk(teams[t])),
              ),
            ),
          ),
      ],
    );
  }
}

/// Le téléphone posé entre les équipes : un buzzer par moitié d'écran pour
/// 2 équipes, un par coin pour 3 ou 4. Les buzzers du haut sont retournés,
/// pour l'équipe assise en face. Le contenu de la question est au milieu.
class PartyBuzzerFrame extends StatelessWidget {
  final List<PartyTeam> teams;
  final bool Function(int team) canBuzz;

  /// Équipes bloquées (mauvaise réponse sur cette question).
  final Set<int> locked;

  /// Équipe en train de répondre.
  final int? answering;
  final void Function(int team) onBuzz;
  final String buzzLabel;
  final Widget child;
  final bool vibrate;

  const PartyBuzzerFrame({
    super.key,
    required this.teams,
    required this.canBuzz,
    required this.locked,
    required this.answering,
    required this.onBuzz,
    required this.buzzLabel,
    required this.child,
    this.vibrate = true,
  });

  @override
  Widget build(BuildContext context) {
    final n = teams.length;
    final top = n == 2 ? [0] : [0, 1];
    final bottom = n == 2 ? [1] : [for (var t = 2; t < n; t++) t];
    Widget row(List<int> ids, {required bool flipped}) => SizedBox(
          height: 92,
          child: Row(
            children: [
              for (final t in ids)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: RotatedBox(quarterTurns: flipped ? 2 : 0, child: _buzzer(t)),
                  ),
                ),
            ],
          ),
        );
    return Column(
      children: [
        row(top, flipped: true),
        Expanded(child: child),
        row(bottom, flipped: false),
      ],
    );
  }

  Widget _buzzer(int t) {
    final team = teams[t];
    final enabled = canBuzz(t);
    final isLocked = locked.contains(t);
    final isAnswering = answering == t;
    final color = partyTeamColor(team);
    final ink = partyTeamInk(team);
    // Listener plutôt qu'un bouton : le buzz part dès que le doigt touche
    // l'écran, sans attendre qu'il se relève, et deux équipes peuvent
    // appuyer en même temps (le premier arrivé l'emporte).
    return Listener(
      key: ValueKey('partyBuzzer$t'),
      onPointerDown: enabled
          ? (_) {
              if (vibrate) HapticFeedback.heavyImpact();
              onBuzz(t);
            }
          : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled || isAnswering ? 1 : 0.35,
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: isAnswering ? AppColors.goldBright : Colors.black26, width: isAnswering ? 4 : 2),
            boxShadow: [
              if (enabled) BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 12, spreadRadius: 1),
            ],
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(isLocked ? '✗' : buzzLabel, style: AppTextStyles.display(size: 26, color: ink)),
                Text(team.name, maxLines: 1, style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Une réponse cachée, visible seulement tant qu'on garde le doigt appuyé
/// (pour le MJ ou le lecteur, sur un téléphone que tout le monde voit).
class HoldToReveal extends StatefulWidget {
  final String hint;
  final Widget revealed;
  final AppColors colors;
  const HoldToReveal({super.key, required this.hint, required this.revealed, required this.colors});

  @override
  State<HoldToReveal> createState() => _HoldToRevealState();
}

class _HoldToRevealState extends State<HoldToReveal> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) => setState(() => _shown = true),
      onLongPressEnd: (_) => setState(() => _shown = false),
      onLongPressCancel: () => setState(() => _shown = false),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: widget.colors.bgPanel2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
        ),
        child: _shown
            ? widget.revealed
            : Text(widget.hint,
                textAlign: TextAlign.center, style: AppTextStyles.body(size: 13, color: widget.colors.muted)),
      ),
    );
  }
}

/// Le pitch avec ses [shown] premiers mots ; les noms de personnages en
/// couleur (avec leur symbole en mode daltonien).
class PartyPitchText extends StatelessWidget {
  final PitchQuestion question;
  final int shown;
  final AppColors colors;
  final bool colorblind;
  final double size;

  const PartyPitchText({
    super.key,
    required this.question,
    required this.shown,
    required this.colors,
    required this.colorblind,
    this.size = 26,
  });

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    for (var i = 0; i < shown && i < question.tokens.length; i++) {
      final token = question.tokens[i];
      if (i > 0) spans.add(const TextSpan(text: ' '));
      if (token.isName) {
        final c = token.color!;
        spans.add(TextSpan(text: token.prefix));
        spans.add(TextSpan(
          text: colorblind ? '${token.text} ${AppColors.symbolForNameColor(c)}' : token.text,
          style: TextStyle(color: colors.forNameColor(c), fontWeight: FontWeight.w800),
        ));
        spans.add(TextSpan(text: token.suffix));
      } else {
        spans.add(TextSpan(text: token.display));
      }
    }
    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      style: AppTextStyles.body(size: size, weight: FontWeight.w600, color: colors.cream).copyWith(height: 1.4),
    );
  }
}

/// Gros bouton plein du mode Soirée.
class PartyButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color? textColor;
  final Key? buttonKey;
  const PartyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.crimson,
    this.textColor,
    this.buttonKey,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        key: buttonKey,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: onPressed,
        child: Text(label,
            textAlign: TextAlign.center, style: AppTextStyles.display(size: 24, color: textColor ?? Colors.white)),
      ),
    );
  }
}

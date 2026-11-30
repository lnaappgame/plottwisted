import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../logic/red_name_bonus.dart';
import 'common.dart';

/// Carte du bonus « nom rouge », montrée entre la bonne réponse et la
/// révélation (qui, elle, dévoile le film d'origine du nom rouge).
class RedNameBonusCard extends StatefulWidget {
  final RedNameBonus bonus;
  final void Function(bool won) onAnswered;
  final VoidCallback onDone;
  const RedNameBonusCard({super.key, required this.bonus, required this.onAnswered, required this.onDone});

  @override
  State<RedNameBonusCard> createState() => _RedNameBonusCardState();
}

class _RedNameBonusCardState extends State<RedNameBonusCard> {
  int? _picked;

  void _pick(int i) {
    if (_picked != null) return;
    setState(() => _picked = i);
    widget.onAnswered(i == widget.bonus.answerIndex);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bonus;
    final picked = _picked;
    final won = picked != null && picked == b.answerIndex;
    return Container(
      key: const ValueKey('redNameBonus'),
      color: Colors.black.withValues(alpha: 0.9),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A1A1F), Color(0xFF1A1410)]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.redBright.withValues(alpha: 0.8), width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr(context, '🎀 QUESTION BONUS', '🎀 BONUS QUESTION'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: AppColors.redBright)
                        .copyWith(letterSpacing: 1.5)),
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(
                    style: AppTextStyles.body(size: 15.5, color: const Color(0xFFECE3D2)).copyWith(height: 1.45),
                    children: [
                      TextSpan(text: tr(context, 'Sauras-tu deviner de quel film vient le nom rouge ',
                          'Can you guess which movie the red name ')),
                      TextSpan(
                          text: '« ${b.decoyName} »',
                          style: const TextStyle(color: AppColors.redBright, fontWeight: FontWeight.w800)),
                      TextSpan(text: tr(context, ' ? Un seul essai !', ' comes from? Only one try!')),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < b.choices.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _ChoiceButton(
                      key: ValueKey('bonusChoice:$i'),
                      // Tout en capitales : la casse des titres de la base
                      // (souvent en capitales) ne doit pas trahir la réponse.
                      label: b.choices[i].toUpperCase(),
                      state: picked == null
                          ? _ChoiceState.idle
                          : i == b.answerIndex
                              ? _ChoiceState.right
                              : i == picked
                                  ? _ChoiceState.wrong
                                  : _ChoiceState.dim,
                      onTap: () => _pick(i),
                    ),
                  ),
                if (picked != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    won
                        ? tr(context, 'Bien vu ! Ruban bonus gagné 🎀', 'Well spotted! Bonus ribbon earned 🎀')
                        : tr(context, 'Raté : c\'était « ${b.answer} ».', 'Missed: it was “${b.answer}”.'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.display(size: 19, color: won ? AppColors.goldBright : const Color(0xFFCFC3AE)),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    key: const ValueKey('bonusContinue'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.crimson,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: widget.onDone,
                    child: Text(tr(context, 'VOIR LA RÉVÉLATION', 'SEE THE REVEAL'),
                        style: AppTextStyles.display(size: 16, color: const Color(0xFFECE3D2))),
                  ),
                ] else
                  TextButton(
                    onPressed: widget.onDone,
                    child: Text(tr(context, 'Passer le bonus', 'Skip the bonus'),
                        style: AppTextStyles.body(size: 12.5, color: const Color(0xFF9C8D78))),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ChoiceState { idle, right, wrong, dim }

class _ChoiceButton extends StatelessWidget {
  final String label;
  final _ChoiceState state;
  final VoidCallback onTap;
  const _ChoiceButton({super.key, required this.label, required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (state) {
      _ChoiceState.idle => (const Color(0x22FFFFFF), AppColors.gold, const Color(0xFFECE3D2)),
      _ChoiceState.right => (const Color(0xFF3E6B3E), AppColors.greenBright, Colors.white),
      _ChoiceState.wrong => (const Color(0xFF7A1F2B), AppColors.redBright, Colors.white),
      _ChoiceState.dim => (const Color(0x11FFFFFF), const Color(0x44C9A24B), const Color(0x99ECE3D2)),
    };
    return InkWell(
      onTap: state == _ChoiceState.idle ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border),
        ),
        child: Text(label,
            textAlign: TextAlign.center, style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: fg)),
      ),
    );
  }
}

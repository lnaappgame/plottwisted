import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../soiree/party_config.dart';
import '../theme/app_theme.dart';
import 'soiree_widgets.dart';

// Animations simples du mode Soirée, sans paquet : toutes finies (jamais de
// boucle infinie, pour que les tests et la batterie restent tranquilles).

/// Entrée d'une carte : elle apparaît en glissant un peu depuis le bas.
class PartyEntry extends StatelessWidget {
  final Widget child;
  final Duration delay;
  const PartyEntry({super.key, required this.child, this.delay = Duration.zero});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380) + delay,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        // Le délai est un simple allongement : l'élan démarre plus tard.
        final total = 380 + delay.inMilliseconds;
        final p = ((t * total - delay.inMilliseconds) / 380).clamp(0.0, 1.0);
        return Opacity(opacity: p, child: Transform.translate(offset: Offset(0, 18 * (1 - p)), child: child));
      },
      child: child,
    );
  }
}

/// Fait « pulser » son contenu (petit zoom) à chaque changement de [value].
class PartyPulse extends StatefulWidget {
  final Object? value;
  final Widget child;
  const PartyPulse({super.key, required this.value, required this.child});

  @override
  State<PartyPulse> createState() => _PartyPulseState();
}

class _PartyPulseState extends State<PartyPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void didUpdateWidget(PartyPulse old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Transform.scale(scale: 1 + 0.35 * math.sin(math.pi * _c.value), child: child),
    );
  }
}

/// Petits confettis qui tombent pendant ~3 s (positions tirées d'une graine).
class PartyConfetti extends StatelessWidget {
  final int seed;
  final int count;
  const PartyConfetti({super.key, this.seed = 1, this.count = 36});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 3200),
        builder: (context, t, _) => CustomPaint(painter: _ConfettiPainter(t, seed, count), size: Size.infinite),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final int seed;
  final int count;
  _ConfettiPainter(this.t, this.seed, this.count);

  static const _colors = [Color(0xFFD9A520), Color(0xFFB3202E), Color(0xFF2F6DA3), Color(0xFF3F8A4F), Colors.white];

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    for (var i = 0; i < count; i++) {
      final x = rng.nextDouble() * size.width;
      final speed = 0.6 + rng.nextDouble() * 0.6;
      final phase = rng.nextDouble() * 0.4;
      final progress = ((t - phase * 0.3) * speed).clamp(0.0, 1.0);
      final y = -20 + progress * (size.height + 40);
      final sway = math.sin(progress * 10 + i) * 14;
      final paint = Paint()..color = _colors[i % _colors.length].withValues(alpha: (1 - progress * 0.5));
      canvas.save();
      canvas.translate(x + sway, y);
      canvas.rotate(progress * 8 + i);
      canvas.drawRect(const Rect.fromLTWH(-4, -2, 8, 4), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Récapitulatif des scores en grand, animé : les compteurs montent, le
/// classement se réordonne, des confettis pour l'équipe en tête. Si
/// [onAdjust] est fourni (le MJ), chaque équipe a des boutons −1 / +1.
class PartyRecap extends StatelessWidget {
  final List<PartyTeam> teams;
  final List<int> before;
  final List<int> after;
  final void Function(int team, int delta)? onAdjust;
  final AppColors colors;

  const PartyRecap({
    super.key,
    required this.teams,
    required this.before,
    required this.after,
    required this.colors,
    this.onAdjust,
  });

  static List<int> _ranks(List<int> scores) {
    final order = [for (var i = 0; i < scores.length; i++) i]
      ..sort((a, b) => scores[a] != scores[b] ? scores[b] - scores[a] : a - b);
    return [for (var i = 0; i < scores.length; i++) order.indexOf(i)];
  }

  @override
  Widget build(BuildContext context) {
    const rowH = 76.0;
    final oldRank = _ranks(before);
    final newRank = _ranks(after);
    final leaderScore = after.isEmpty ? 0 : after.reduce(math.max);
    return SizedBox(
      key: const ValueKey('partyRecap'),
      height: rowH * teams.length,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1800),
        curve: Curves.easeInOutCubic,
        builder: (context, t, _) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (leaderScore > 0 && t > 0.9) const Positioned.fill(child: PartyConfetti()),
              for (var i = 0; i < teams.length; i++)
                Positioned(
                  left: 0,
                  right: 0,
                  top: (oldRank[i] + (newRank[i] - oldRank[i]) * t) * rowH,
                  height: rowH - 8,
                  child: _row(i, (before[i] + (after[i] - before[i]) * t).round(), t),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(int i, int shown, double t) {
    final team = teams[i];
    final ink = partyTeamInk(team);
    final leading = t > 0.9 && after[i] == after.reduce(math.max) && after[i] > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: partyTeamColor(team),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: leading ? AppColors.goldBright : Colors.transparent, width: 3),
      ),
      child: Row(
        children: [
          if (onAdjust != null)
            _adjustButton(i, -1, ink),
          Expanded(
            child: Text(team.name,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.display(size: 24, color: ink)),
          ),
          if (after[i] != before[i])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(after[i] > before[i] ? '+${after[i] - before[i]}' : '${after[i] - before[i]}',
                  style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: ink.withValues(alpha: 0.85))),
            ),
          Text('$shown', key: ValueKey('partyRecapScore$i'), style: AppTextStyles.display(size: 38, color: ink)),
          if (onAdjust != null) _adjustButton(i, 1, ink),
        ],
      ),
    );
  }

  Widget _adjustButton(int team, int delta, Color ink) => IconButton(
        key: ValueKey('partyRecapAdjust$team${delta > 0 ? 'Plus' : 'Minus'}'),
        visualDensity: VisualDensity.compact,
        onPressed: () => onAdjust!(team, delta),
        icon: Icon(delta > 0 ? Icons.add_circle : Icons.remove_circle, color: ink, size: 30),
      );
}

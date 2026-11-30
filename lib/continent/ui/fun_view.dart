import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/app_settings.dart';
import '../../services/sound_service.dart';
import '../../services/streak_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/blurred_backdrop.dart';
import '../data/continent_data.dart';
import '../data/fun_quiz.dart';
import '../logic/continent_rules.dart';
import '../logic/map_progress.dart';
import 'common.dart';
import 'qcm_widgets.dart';

/// Nombre d'essais d'une question fun : comme un Storyboard, une mauvaise
/// réponse coûte un essai, la deuxième fait rater la question.
const int kFunAttempts = 2;

/// Titre et symbole de chaque genre de mini-zone fun.
({String icon, String fr, String en}) funKindLabel(String? kind) => switch (kind) {
      'betisier' => (icon: '🎬', fr: 'Bêtisier', en: 'Blooper Reel'),
      'anecdotes' => (icon: '💡', fr: 'Anecdotes', en: 'Behind the Scenes'),
      _ => (icon: '🌍', fr: 'Titres absurdes', en: 'Absurd Titles'),
    };

/// Une question d'une mini-zone fun (Projet 1B) : la question, 4 réponses à
/// toucher (ordre mélangé mais stable), 2 essais, puis la révélation : la
/// bonne réponse et sa petite anecdote. Bonne réponse au 1er ou au 2e toucher
/// = 1 ★ ; deux erreurs = ratée, et la case montrera une autre question à la
/// prochaine visite. Pas de joker : c'est une pause légère.
class FunRiddleView extends StatelessWidget {
  final FunZoneRiddle riddle;
  final FunQuestion question;
  final String? kind;
  final int count;
  final String zoneName;
  final ImageProvider? background;
  final bool alreadyFound;
  final PictoQcmState initialState;
  final void Function(PictoQcmState state)? onStateChanged;
  final void Function(int status, int attempts) onResult;
  final String Function() nextLabel;
  final VoidCallback onNext;
  final VoidCallback onBack;

  const FunRiddleView({
    super.key,
    required this.riddle,
    required this.question,
    required this.kind,
    required this.count,
    required this.zoneName,
    required this.onResult,
    required this.nextLabel,
    required this.onNext,
    required this.onBack,
    this.background,
    this.alreadyFound = false,
    this.initialState = PictoQcmState.empty,
    this.onStateChanged,
  });

  @override
  Widget build(BuildContext context) => _FunRiddleBody(view: this);
}

enum _Outcome { playing, won, lost, reread }

class _FunRiddleBody extends StatefulWidget {
  final FunRiddleView view;
  const _FunRiddleBody({required this.view});

  @override
  State<_FunRiddleBody> createState() => _FunRiddleBodyState();
}

class _FunRiddleBodyState extends State<_FunRiddleBody> {
  FunRiddleView get w => widget.view;
  late _Outcome _outcome = w.alreadyFound ? _Outcome.reread : _Outcome.playing;
  late PictoQcmState _qcm = w.alreadyFound ? PictoQcmState.empty : w.initialState;
  String? _feedback;

  int get _left => kFunAttempts - _qcm.hit.length;

  void _tap(int slot, int answer) {
    if (_outcome != _Outcome.playing || _qcm.hit.contains(slot)) return;
    final settings = context.read<AppSettings>();
    final sound = context.read<SoundService>();
    if (settings.vibrationsOn) HapticFeedback.lightImpact();
    if (slot == answer) {
      if (settings.sfxOn) sound.playCorrect();
      context.read<StreakState>().recordAction();
      setState(() {
        _outcome = _Outcome.won;
        _feedback = null;
      });
      w.onResult(RiddleStatus.found, _qcm.hit.length + 1);
      return;
    }
    if (settings.sfxOn) sound.playWrong();
    final next = _qcm.copyWith(hit: [..._qcm.hit, slot]);
    if (next.hit.length >= kFunAttempts) {
      setState(() {
        _qcm = next;
        _outcome = _Outcome.lost;
        _feedback = null;
      });
      w.onResult(RiddleStatus.failed, kFunAttempts);
      return;
    }
    setState(() {
      _qcm = next;
      _feedback = tr(context, 'Raté ! Plus qu\'un essai.', 'Wrong! One try left.');
    });
    w.onStateChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final loc = isEn(context) ? 'en' : 'fr';
    final qcm = w.question.qcmFor(loc);
    final label = funKindLabel(w.kind);
    final body = SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                InkWell(
                  key: const ValueKey('funBack'),
                  onTap: w.onBack,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: const Color(0xFF1A1410), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.arrow_back, color: AppColors.goldBright, size: 18),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${label.icon} ${(loc == 'en' ? label.en : label.fr).toUpperCase()} · '
                          '${w.riddle.index + 1}/${w.count}',
                          style: AppTextStyles.display(size: 20)),
                      Text(w.zoneName, style: AppTextStyles.body(size: 11.5, color: const Color(0xFFCFC3AE))),
                    ],
                  ),
                ),
                QcmAttemptDots(left: _outcome == _Outcome.playing ? _left : 0, total: kFunAttempts),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 24),
              children: [
                Container(
                  key: const ValueKey('funQuestion'),
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                  decoration: BoxDecoration(
                    color: const Color(0xE6120D09),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
                  ),
                  child: Text(w.question.questionFor(loc),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(size: 17, weight: FontWeight.w700, color: const Color(0xFFECE3D2))
                          .copyWith(height: 1.35)),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < qcm.choices.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: QcmChoiceTile(
                      key: ValueKey('funChoice:$i'),
                      label: qcm.choices[i],
                      wrongTag: tr(context, 'FAUX !', 'WRONG!'),
                      state: _qcm.hit.contains(i)
                          ? QcmTileState.trap
                          : _outcome == _Outcome.playing
                              ? QcmTileState.idle
                              : i == qcm.answer
                                  ? QcmTileState.right
                                  : QcmTileState.dim,
                      onTap: _outcome == _Outcome.playing ? () => _tap(i, qcm.answer) : null,
                    ),
                  ),
                if (_feedback != null && _outcome == _Outcome.playing)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_feedback!,
                        key: const ValueKey('funFeedback'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body(size: 13.5, weight: FontWeight.w800, color: AppColors.redBright)),
                  ),
                if (_outcome != _Outcome.playing) ...[
                  const SizedBox(height: 12),
                  _reveal(context, loc, qcm.choices[qcm.answer]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (w.background != null) return BlurredBackdropScaffold(image: w.background!, body: body);
    return Scaffold(backgroundColor: const Color(0xFF0C0906), body: body);
  }

  Widget _reveal(BuildContext context, String loc, String right) {
    final (headline, color) = switch (_outcome) {
      _Outcome.won when _qcm.hit.isEmpty => (tr(context, 'Bien vu ! +1 ★', 'Spot on! +1 ★'), AppColors.goldBright),
      _Outcome.won => (tr(context, 'Rattrapé ! +1 ★', 'Nice recovery! +1 ★'), AppColors.goldBright),
      _Outcome.reread => (tr(context, 'Déjà trouvée ★', 'Already found ★'), AppColors.goldBright),
      _ => (tr(context, 'Raté… la bonne réponse :', 'Missed… the right answer:'), const Color(0xFFCFC3AE)),
    };
    final story = w.question.revealFor(loc);
    return Container(
      key: const ValueKey('funReveal'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF241C16), Color(0xFF1A1410)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(headline, textAlign: TextAlign.center, style: AppTextStyles.display(size: 22, color: color)),
          const SizedBox(height: 4),
          Text(right,
              textAlign: TextAlign.center, style: AppTextStyles.display(size: 24, color: AppColors.goldBright)),
          if (_outcome == _Outcome.lost)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  tr(context, 'Pas d\'étoile cette fois : une autre question t\'attendra ici.',
                      'No star this time: another question will be waiting here.'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 12, color: const Color(0xFFCFC3AE))),
            ),
          if (story.isNotEmpty) ...[
            const SizedBox(height: 10),
            QcmInfoBox(icon: '💡', text: '${tr(context, 'Le saviez-vous ?', 'Did you know?')} $story'),
          ],
          const SizedBox(height: 14),
          ElevatedButton(
            key: const ValueKey('funNext'),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.crimson, padding: const EdgeInsets.symmetric(vertical: 13)),
            onPressed: w.onNext,
            child: Text(w.nextLabel(), style: AppTextStyles.display(size: 16, color: const Color(0xFFECE3D2))),
          ),
        ],
      ),
    );
  }
}

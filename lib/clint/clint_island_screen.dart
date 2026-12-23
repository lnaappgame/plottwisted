import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../continent/ui/common.dart' show tr, isEn;
import '../continent/ui/qcm_widgets.dart';
import '../models/puzzle.dart' show colorFromString;
import '../services/app_settings.dart';
import '../services/game_state.dart';
import '../theme/app_theme.dart';
import 'clint_data.dart';
import 'clint_progress.dart';

/// Nombre d'essais par question de l'île : 2, sans joker, sans pub, sans gain.
const int kClintAttempts = 2;

const _bg = Color(0xFF0C0906);
const _cream = Color(0xFFECE3D2);
const _gold = Color(0xFFC9A227);

enum _Phase { hommage, quiz, end }

/// Île Clint Eastwood (2.2.0) : un hommage, puis 40 questions en QCM. Aucun
/// joker, aucune pub, aucune boutique, aucun gain : seulement les questions.
class ClintIslandScreen extends StatefulWidget {
  /// Données et progression injectables (tests) ; sinon lues dans l'asset et
  /// dans SharedPreferences.
  final ClintIsland? island;
  final ClintProgress? progress;
  const ClintIslandScreen({super.key, this.island, this.progress});

  @override
  State<ClintIslandScreen> createState() => _ClintIslandScreenState();
}

class _ClintIslandScreenState extends State<ClintIslandScreen> {
  ClintIsland? _island;
  ClintProgress? _progress;
  _Phase _phase = _Phase.hommage;
  bool _loadFailed = false;

  // Question en cours
  final Set<int> _wrong = {};
  bool _revealed = false;
  ClintResult? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final island = widget.island ?? await ClintIsland.load();
      final progress = widget.progress ?? ClintProgress.shared;
      progress.bindOrder([for (final q in island.questions) q.id]);
      if (widget.progress == null) await progress.ensureLoaded();
      if (!mounted) return;
      setState(() {
        _island = island;
        _progress = progress;
        _phase = progress.finished ? _Phase.end : _Phase.hommage;
      });
    } catch (e) {
      debugPrint('Île Clint : $e');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  String get _locale => isEn(context) ? 'en' : 'fr';

  void _logFinish() {
    try {
      context.read<GameState>().analytics.logClintIsland(step: 'finish', score: _progress!.score);
    } catch (_) {
      // Sans GameState (tests) ou sans mesure : rien.
    }
  }

  /// Index de la question affichée. Il est fixé à l'ouverture ([_start]) et au passage à la suivante ([_next]),
  /// jamais pendant la révélation : `record()` avance déjà `progress.current` à la question d'après.
  int _index = 0;

  void _start() => setState(() {
        _wrong.clear();
        _revealed = false;
        _result = null;
        _index = _progress!.current;
        _phase = _progress!.finished ? _Phase.end : _Phase.quiz;
      });

  void _answer(ClintQuestion q, int index) {
    final good = q.choicesFor(_locale).answer;
    if (index == good) {
      final r = _wrong.isEmpty ? ClintResult.first : ClintResult.second;
      _finishQuestion(q, r);
    } else {
      _wrong.add(index);
      if (_wrong.length >= kClintAttempts) {
        _finishQuestion(q, ClintResult.missed);
      } else {
        setState(() {});
      }
    }
  }

  void _finishQuestion(ClintQuestion q, ClintResult r) {
    final wasFinished = _progress!.finished;
    setState(() {
      _revealed = true;
      _result = r;
    });
    _progress!.record(q.id, r);
    // Fin du parcours dès la réponse à la dernière question (pas seulement au toucher de « Terminer »).
    if (!wasFinished && _progress!.finished) _logFinish();
  }

  void _next() {
    setState(() {
      _wrong.clear();
      _revealed = false;
      _result = null;
      _index = _progress!.current;
      if (_progress!.finished) {
        _phase = _Phase.end;
      }
    });
  }

  Future<void> _restart() async {
    // « Recommencer » efface le score : on demande d'abord.
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _bg,
        title: Text(tr(c, 'Recommencer l\'hommage ?', 'Start the tribute over?'),
            style: AppTextStyles.body(size: 17, weight: FontWeight.w700, color: _gold)),
        content: Text(
            tr(c, 'Ton score de ${_progress!.score}/${_progress!.total} sera effacé.',
                'Your score of ${_progress!.score}/${_progress!.total} will be erased.'),
            style: AppTextStyles.body(color: _cream)),
        actions: [
          TextButton(
            key: const ValueKey('clint-restart-cancel'),
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(tr(c, 'Annuler', 'Cancel'), style: AppTextStyles.body(color: _cream)),
          ),
          TextButton(
            key: const ValueKey('clint-restart-confirm'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(tr(c, 'Recommencer', 'Start over'),
                style: AppTextStyles.body(weight: FontWeight.w700, color: _gold)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _progress!.reset();
    if (!mounted) return;
    setState(() {
      _wrong.clear();
      _revealed = false;
      _result = null;
      _phase = _Phase.hommage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final island = _island, progress = _progress;
    final Widget body;
    if (_loadFailed) {
      body = Center(
          child: Text(tr(context, 'Impossible de charger l\'hommage.', 'Could not load the tribute.'),
              style: AppTextStyles.body(color: _cream)));
    } else if (island == null || progress == null) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else {
      body = switch (_phase) {
        _Phase.hommage => _TributeView(island: island, progress: progress, onStart: _start, onRestart: _restart,
            onBackToEnd: progress.finished ? () => setState(() => _phase = _Phase.end) : null),
        _Phase.quiz => _QuizView(
            key: ValueKey('q:$_index'),
            island: island,
            progress: progress,
            index: _index.clamp(0, island.questions.length - 1),
            wrong: _wrong,
            revealed: _revealed,
            result: _result,
            onAnswer: _answer,
            onNext: _next,
          ),
        _Phase.end => _EndView(
            progress: progress,
            onReview: () => setState(() => _phase = _Phase.hommage),
          ),
      };
    }
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _gold,
        elevation: 0,
        title: Text(tr(context, 'Hommage à Clint Eastwood', 'Clint Eastwood Tribute'),
            style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: _gold)),
      ),
      body: SafeArea(child: body),
    );
  }
}

// ─────────────────────────── Hommage ───────────────────────────

class _TributeView extends StatelessWidget {
  final ClintIsland island;
  final ClintProgress progress;
  final VoidCallback onStart;
  final VoidCallback onRestart;
  final VoidCallback? onBackToEnd;
  const _TributeView(
      {required this.island, required this.progress, required this.onStart, required this.onRestart, this.onBackToEnd});

  @override
  Widget build(BuildContext context) {
    final loc = isEn(context) ? 'en' : 'fr';
    final t = island.tribute;
    final total = island.questions.length;
    final String label;
    if (progress.finished) {
      label = tr(context, 'Recommencer', 'Start over');
    } else if (progress.started) {
      label = tr(context, 'Reprendre (${progress.answered}/$total)', 'Resume (${progress.answered}/$total)');
    } else {
      label = tr(context, 'Commencer', 'Start');
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('★', style: AppTextStyles.display(size: 34, color: _gold).copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(t.titleFor(loc),
                  key: const ValueKey('clint-title'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.display(size: 28, color: AppColors.goldBright)),
              const SizedBox(height: 16),
              Text(t.textFor(loc),
                  key: const ValueKey('clint-tribute-text'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 15, color: _cream).copyWith(height: 1.5)),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('clint-start'),
                  style: FilledButton.styleFrom(
                      backgroundColor: _gold, foregroundColor: _bg, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: progress.finished ? onRestart : onStart,
                  child: Text(label, style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: _bg)),
                ),
              ),
              if (onBackToEnd != null)
                TextButton(
                  key: const ValueKey('clint-back-to-end'),
                  onPressed: onBackToEnd,
                  child: Text(tr(context, 'Retour au score', 'Back to the score'),
                      style: AppTextStyles.body(color: AppColors.goldBright)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── Questions ───────────────────────────

class _QuizView extends StatelessWidget {
  final ClintIsland island;
  final ClintProgress progress;
  final int index;
  final Set<int> wrong;
  final bool revealed;
  final ClintResult? result;
  final void Function(ClintQuestion q, int index) onAnswer;
  final VoidCallback onNext;
  const _QuizView({
    super.key,
    required this.island,
    required this.progress,
    required this.index,
    required this.wrong,
    required this.revealed,
    required this.result,
    required this.onAnswer,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final loc = isEn(context) ? 'en' : 'fr';
    final q = island.questions[index];
    final total = island.questions.length;
    final c = q.choicesFor(loc);
    final last = progress.finished;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Row(
          children: [
            Text(tr(context, 'Question ${index + 1}/$total', 'Question ${index + 1}/$total'),
                key: const ValueKey('clint-counter'),
                style: AppTextStyles.body(size: 14, weight: FontWeight.w800, color: AppColors.goldBright)),
            const Spacer(),
            QcmAttemptDots(left: revealed ? 0 : kClintAttempts - wrong.length, total: kClintAttempts),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: (index + (revealed ? 1 : 0)) / total, minHeight: 4, color: _gold, backgroundColor: const Color(0x33FFFFFF)),
        ),
        const SizedBox(height: 16),
        Text(q.questionFor(loc),
            key: const ValueKey('clint-question'),
            style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: _cream).copyWith(height: 1.35)),
        const SizedBox(height: 12),
        _Body(q: q, locale: loc),
        const SizedBox(height: 16),
        for (var i = 0; i < c.choices.length; i++) ...[
          QcmChoiceTile(
            key: ValueKey('clint-choice-$i'),
            label: c.choices[i],
            wrongTag: tr(context, 'FAUX !', 'WRONG!'),
            state: _stateOf(i, c.answer),
            onTap: revealed ? null : () => onAnswer(q, i),
          ),
          const SizedBox(height: 8),
        ],
        if (!revealed && wrong.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(tr(context, 'Encore un essai', 'One more try'),
                key: const ValueKey('clint-retry'),
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: const Color(0xFFFFB4A8))),
          ),
        if (revealed) ...[
          const SizedBox(height: 4),
          Text(
              result == ClintResult.missed
                  ? tr(context, 'La bonne réponse : ${c.choices[c.answer]}', 'The right answer: ${c.choices[c.answer]}')
                  : tr(context, 'Bonne réponse !', 'Right answer!'),
              key: const ValueKey('clint-verdict'),
              style: AppTextStyles.body(
                  size: 15,
                  weight: FontWeight.w800,
                  color: result == ClintResult.missed ? const Color(0xFFFFB4A8) : AppColors.greenBright)),
          const SizedBox(height: 8),
          Container(
            key: const ValueKey('clint-reveal'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _gold.withValues(alpha: 0.3)),
            ),
            child: Text(q.explanationFor(loc),
                style: AppTextStyles.body(size: 13.5, color: _cream).copyWith(height: 1.45)),
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: const ValueKey('clint-next'),
            style: FilledButton.styleFrom(
                backgroundColor: _gold, foregroundColor: _bg, padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: onNext,
            child: Text(last ? tr(context, 'Terminer', 'Finish') : tr(context, 'Suivante', 'Next'),
                style: AppTextStyles.body(size: 16, weight: FontWeight.w800, color: _bg)),
          ),
        ],
      ],
    );
  }

  QcmTileState _stateOf(int i, int answer) {
    if (revealed) {
      if (i == answer) return QcmTileState.right;
      return wrong.contains(i) ? QcmTileState.trap : QcmTileState.dim;
    }
    return wrong.contains(i) ? QcmTileState.dim : QcmTileState.idle;
  }
}

/// Le corps de la question, selon son style.
class _Body extends StatelessWidget {
  final ClintQuestion q;
  final String locale;
  const _Body({required this.q, required this.locale});

  @override
  Widget build(BuildContext context) {
    switch (q.style) {
      case ClintStyle.enigme:
        return _PitchCard(q: q, locale: locale);
      case ClintStyle.storyboard:
        return _StoryboardImage(q: q);
      case ClintStyle.cv:
        return _CvCard(lines: q.linesFor(locale));
      case ClintStyle.annonce:
        return _AdCard(head: q.headFor(locale), text: q.adFor(locale));
      case ClintStyle.casting:
        return _CastingCard(names: q.namesFor(locale));
      case ClintStyle.chiffres:
        return _NumbersCard(numbers: q.numbersFor(locale));
    }
  }
}

BoxDecoration _panel() => BoxDecoration(
      color: const Color(0xFF1A1410),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _gold.withValues(alpha: 0.35)),
    );

/// Énigme : le pitch, avec les noms des personnages en gras et en couleur.
class _PitchCard extends StatelessWidget {
  final ClintQuestion q;
  final String locale;
  const _PitchCard({required this.q, required this.locale});

  @override
  Widget build(BuildContext context) {
    var colorblind = false;
    try {
      colorblind = context.read<AppSettings>().colorblindMode; // mode daltonien des réglages
    } catch (_) {
      // Sans AppSettings (tests) : palette normale.
    }
    final colors = AppColors(false, colorblind: colorblind);
    final base = AppTextStyles.body(size: 15, color: _cream).copyWith(height: 1.5);
    final pitch = q.pitchFor(locale);
    final spans = <InlineSpan>[];
    final re = RegExp(r'\{p([12])\}');
    var last = 0;
    for (final m in re.allMatches(pitch)) {
      if (m.start > last) spans.add(TextSpan(text: pitch.substring(last, m.start)));
      final n = m.group(1) == '1' ? q.p1 : q.p2;
      spans.add(TextSpan(
        text: n.nameFor(locale),
        style: base.copyWith(fontWeight: FontWeight.w800, color: colors.forNameColor(colorFromString(n.color))),
      ));
      last = m.end;
    }
    if (last < pitch.length) spans.add(TextSpan(text: pitch.substring(last)));
    return Container(
      key: const ValueKey('clint-pitch'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _panel(),
      child: Text.rich(TextSpan(style: base, children: spans)),
    );
  }
}

/// Storyboard : l'image (zoomable au toucher) ; cadre neutre tant qu'elle manque.
class _StoryboardImage extends StatelessWidget {
  final ClintQuestion q;
  const _StoryboardImage({required this.q});

  Widget _placeholder(BuildContext context) => Container(
        key: const ValueKey('clint-image-missing'),
        height: 220,
        alignment: Alignment.center,
        decoration: _panel(),
        child: Text(tr(context, 'Image à venir', 'Image coming soon'),
            style: AppTextStyles.body(size: 14, weight: FontWeight.w600, color: const Color(0xFF9C8D78))),
      );

  @override
  Widget build(BuildContext context) {
    Widget image() => Image.asset(q.imageAsset, fit: BoxFit.contain, errorBuilder: (c, e, s) => _placeholder(c));
    return GestureDetector(
      key: const ValueKey('clint-storyboard'),
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(8),
          child: InteractiveViewer(minScale: 1, maxScale: 4, child: image()),
        ),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: image()),
    );
  }
}

/// CV : une feuille avec des puces.
class _CvCard extends StatelessWidget {
  final List<String> lines;
  const _CvCard({required this.lines});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('clint-cv'),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFFF3ECDD), borderRadius: BorderRadius.circular(6), border: Border.all(color: _gold)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(context, 'CURRICULUM VITAE', 'CURRICULUM VITAE'),
                style: AppTextStyles.body(size: 12, weight: FontWeight.w800, color: const Color(0xFF7A6D5C))
                    .copyWith(letterSpacing: 2)),
            const Divider(color: Color(0xFFB9A98C)),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: const Color(0xFF2B2118))),
                    Expanded(
                        child: Text(l,
                            style: AppTextStyles.body(size: 14.5, weight: FontWeight.w600, color: const Color(0xFF2B2118))
                                .copyWith(height: 1.35))),
                  ],
                ),
              ),
          ],
        ),
      );
}

/// Petite annonce de journal.
class _AdCard extends StatelessWidget {
  final String head, text;
  const _AdCard({required this.head, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('clint-annonce'),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFFE9DFC6),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFF2B2118), width: 2)),
        child: Column(
          children: [
            Text(head.toUpperCase(),
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 14, weight: FontWeight.w800, color: const Color(0xFF2B2118))
                    .copyWith(letterSpacing: 1.5)),
            const Divider(color: Color(0xFF2B2118), thickness: 1.5),
            Text(text,
                style: AppTextStyles.body(size: 14.5, weight: FontWeight.w600, color: const Color(0xFF2B2118))
                    .copyWith(height: 1.45)),
          ],
        ),
      );
}

/// Casting : les noms façon affiche de cinéma.
class _CastingCard extends StatelessWidget {
  final List<String> names;
  const _CastingCard({required this.names});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('clint-casting'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF241C16), Color(0xFF0C0906)]),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _gold.withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            Text(tr(context, 'AVEC', 'STARRING'),
                style: AppTextStyles.body(size: 11, weight: FontWeight.w700, color: const Color(0xFF9C8D78))
                    .copyWith(letterSpacing: 3)),
            const SizedBox(height: 8),
            for (var i = 0; i < names.length; i++) ...[
              if (i > 0)
                Text('★',
                    style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: _gold)),
              Text(names[i].toUpperCase(),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.display(size: 20, color: AppColors.goldBright).copyWith(letterSpacing: 1.5)),
            ],
          ],
        ),
      );
}

/// Chiffres : de grands nombres avec leur légende.
class _NumbersCard extends StatelessWidget {
  final List<(String, String)> numbers;
  const _NumbersCard({required this.numbers});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('clint-chiffres'),
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: _panel(),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (n, label) in numbers)
              Container(
                width: 140,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                decoration: BoxDecoration(
                    color: const Color(0xFF241C16), borderRadius: BorderRadius.circular(10)),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(n, style: AppTextStyles.display(size: 30, color: AppColors.goldBright)),
                    ),
                    const SizedBox(height: 2),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body(size: 12.5, color: _cream).copyWith(height: 1.25)),
                  ],
                ),
              ),
          ],
        ),
      );
}

// ─────────────────────────── Fin ───────────────────────────

class _EndView extends StatelessWidget {
  final ClintProgress progress;
  final VoidCallback onReview;
  const _EndView({required this.progress, required this.onReview});

  @override
  Widget build(BuildContext context) {
    final total = progress.total;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('★', style: AppTextStyles.display(size: 34, color: _gold).copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(tr(context, 'Score : ${progress.score}/$total', 'Score: ${progress.score}/$total'),
                  key: const ValueKey('clint-score'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.display(size: 30, color: AppColors.goldBright)),
              const SizedBox(height: 14),
              Text(
                  tr(context, 'Merci d\'avoir pris ce temps pour Clint Eastwood.',
                      'Thank you for taking this time for Clint Eastwood.'),
                  key: const ValueKey('clint-end-message'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 15, color: _cream).copyWith(height: 1.5)),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const ValueKey('clint-review'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.goldBright,
                      side: const BorderSide(color: _gold),
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: onReview,
                  child: Text(tr(context, 'Revoir l\'hommage', 'See the tribute again'),
                      style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: AppColors.goldBright)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('clint-back-map'),
                  style: FilledButton.styleFrom(
                      backgroundColor: _gold, foregroundColor: _bg, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(tr(context, 'Retour à la carte', 'Back to the map'),
                      style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: _bg)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

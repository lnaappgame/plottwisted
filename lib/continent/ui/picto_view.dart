import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/joker.dart';
import '../../services/app_settings.dart';
import '../../services/game_state.dart';
import '../../services/sound_service.dart';
import '../../services/streak_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/blurred_backdrop.dart';
import '../../widgets/joker_style.dart';
import '../data/continent_data.dart';
import '../data/pictos.dart';
import '../logic/continent_rules.dart';
import '../logic/map_progress.dart';
import '../naming.dart';
import 'common.dart';

/// Nombre d'essais d'un Storyboard : un piège touché coûte un essai, le
/// deuxième fait rater le Storyboard (pas d'étoile, à retenter plus tard).
const int kPictoAttempts = 2;

/// Storyboard en QCM : l'image (zoomable), puis 4 réponses à toucher — le
/// bon titre et 3 pièges (titre français, ou américain si l'appli est en
/// anglais), dans un ordre mélangé mais stable.
///
/// Règle (alignée sur les énigmes écrites, où une erreur ne retire jamais
/// l'étoile) :
/// - bonne réponse au 1er ou au 2e toucher : trouvée, 1 ★ (les essais sont
///   notés, comme dans les énigmes écrites) ;
/// - piège touché : barré en rouge, « Piège ! », un essai en moins ; au
///   2e piège, le Storyboard est raté (pas d'étoile, à retenter) ;
/// - joker 🎬 Indice : la description des cases ;
/// - joker ✂️ Retirer 2 pièges (stock « Éliminer ») : retire des pièges
///   pour qu'il ne reste que 2 réponses (2 pièges avant toute erreur, 1
///   après), une fois par Storyboard.
/// Pièges touchés, joker et indice sont gardés (MapProgress) tant que le
/// Storyboard n'est pas fini : ressortir ne les efface pas.
class PictoRiddleView extends StatefulWidget {
  final PictoZoneRiddle riddle;
  final int count; // énigmes dans la zone
  final String zoneName;
  final ImageProvider? background;
  final bool alreadyFound;

  /// Storyboard commencé (pièges touchés, joker, indice), à reprendre.
  final PictoQcmState initialState;

  /// Appelé à chaque changement tant que le Storyboard n'est pas fini.
  final void Function(PictoQcmState state)? onStateChanged;

  /// Résultat (RiddleStatus.found / failed) et nombre d'essais utilisés.
  final void Function(int status, int attempts) onResult;
  final String Function() nextLabel;
  final VoidCallback onNext;
  final VoidCallback onBack;

  const PictoRiddleView({
    super.key,
    required this.riddle,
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
  State<PictoRiddleView> createState() => _PictoRiddleViewState();
}

enum _Outcome { playing, won, lost, reread }

class _PictoRiddleViewState extends State<PictoRiddleView> {
  late _Outcome _outcome = widget.alreadyFound ? _Outcome.reread : _Outcome.playing;
  late PictoQcmState _qcm = widget.alreadyFound ? PictoQcmState.empty : widget.initialState;
  String? _feedback;
  bool _busy = false;

  PictoRiddle get _picto => widget.riddle.picto;
  int get _left => kPictoAttempts - _qcm.hit.length;

  /// Pièges encore en jeu (ni touchés ni retirés).
  List<int> _trapsInPlay(int choices, int answer) => [
        for (var i = 0; i < choices; i++)
          if (i != answer && !_qcm.hit.contains(i) && !_qcm.cut.contains(i)) i
      ];

  void _update(PictoQcmState next) {
    setState(() => _qcm = next);
    widget.onStateChanged?.call(next);
  }

  void _tap(int slot, int answer) {
    if (_outcome != _Outcome.playing || _busy) return;
    if (_qcm.hit.contains(slot) || _qcm.cut.contains(slot)) return;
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
      widget.onResult(RiddleStatus.found, _qcm.hit.length + 1);
      return;
    }
    if (settings.sfxOn) sound.playWrong();
    final next = _qcm.copyWith(hit: [..._qcm.hit, slot]);
    if (next.hit.length >= kPictoAttempts) {
      setState(() {
        _qcm = next;
        _outcome = _Outcome.lost;
        _feedback = null;
      });
      widget.onResult(RiddleStatus.failed, kPictoAttempts);
      return;
    }
    final left = kPictoAttempts - next.hit.length;
    _feedback = left == 1
        ? tr(context, 'Piège ! Plus qu\'un essai.', 'Trap! One try left.')
        : tr(context, 'Piège ! Encore $left essais.', 'Trap! $left tries left.');
    _update(next);
  }

  /// Une pub récompensée donne le joker quand il n'y en a plus (dans la
  /// version interne, la pub est accordée tout de suite).
  Future<bool> _ensureJoker(JokerKind kind) async {
    final game = context.read<GameState>();
    if (game.countOf(kind) > 0) return true;
    final earned = await game.adService.showRewardedAdForJoker();
    if (!mounted) return false;
    if (!earned) {
      showMapToast(context, AppLocalizations.of(context).commonAdUnavailable, '');
      return false;
    }
    game.grantJokers(hint: kind == JokerKind.hint ? 1 : 0, eliminate: kind == JokerKind.eliminate ? 1 : 0);
    return true;
  }

  Future<void> _useHint() async {
    if (_outcome != _Outcome.playing || _qcm.hint || _busy) return;
    _busy = true;
    try {
      if (!await _ensureJoker(JokerKind.hint) || !mounted) return;
      context.read<GameState>().grantJokers(hint: -1);
      _update(_qcm.copyWith(hint: true));
    } finally {
      _busy = false;
    }
  }

  Future<void> _useCut(int choices, int answer) async {
    if (_outcome != _Outcome.playing || _qcm.cut.isNotEmpty || _busy) return;
    final inPlay = _trapsInPlay(choices, answer);
    if (inPlay.length < 2) return;
    _busy = true;
    try {
      if (!await _ensureJoker(JokerKind.eliminate) || !mounted) return;
      context.read<GameState>().grantJokers(eliminate: -1);
      // Il ne reste que 2 réponses : la bonne et un piège tiré au hasard
      // (toujours le même pour ce Storyboard).
      inPlay.shuffle(Random(stableSeed('cut:${_picto.film}')));
      _update(_qcm.copyWith(cut: inPlay.sublist(0, inPlay.length - 1)));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final en = isEn(context);
    final qcm = _picto.qcmFor(en ? 'en' : 'fr');
    // Image carrée assez petite pour que la question, l'image et les 4 réponses tiennent au-dessus des jokers
    // (OnePlus 9 : ≈ 316 dp sur 360), jamais moins de 220 dp ; un toucher l'agrandit.
    final mq = MediaQuery.of(context);
    final maxSide = mq.size.width - 16;
    final wanted = max(220.0, mq.size.height - mq.padding.vertical - 470);
    final imageSide = min(maxSide, wanted);
    final body = SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                InkWell(
                  key: const ValueKey('pictoBack'),
                  onTap: widget.onBack,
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
                      Text('${kStoryboardName.toUpperCase()} · ${widget.riddle.index + 1}/${widget.count}',
                          style: AppTextStyles.display(size: 20)),
                      Text(widget.zoneName, style: AppTextStyles.body(size: 11.5, color: const Color(0xFFCFC3AE))),
                    ],
                  ),
                ),
                _AttemptDots(left: _outcome == _Outcome.playing ? _left : 0),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 20),
              children: [
                Text(tr(context, 'Quel film racontent ces images ?', 'Which movie do these pictures tell?'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: const Color(0xFFECE3D2))),
                const SizedBox(height: 8),
                // Un toucher l'ouvre en plein écran.
                Center(
                    child: SizedBox(
                        width: imageSide,
                        child: GestureDetector(
                          key: const ValueKey('pictoImage'),
                          onTap: () => _openFullScreen(context, _picto.assetPath),
                          child: Hero(
                            tag: 'picto:${_picto.film}',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                decoration:
                                    BoxDecoration(border: Border.all(color: AppColors.gold.withValues(alpha: 0.6))),
                                child: Image.asset(_picto.assetPath,
                                    width: double.infinity, fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium),
                              ),
                            ),
                          ),
                        ))),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(tr(context, 'Touche l\'image pour l\'agrandir', 'Tap the picture to enlarge it'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(size: 10.5, color: const Color(0xFF9C8D78))),
                ),
                if (_qcm.hint && _outcome == _Outcome.playing) ...[
                  const SizedBox(height: 8),
                  _InfoBox(icon: '🎬', text: _picto.texteFor(en ? 'en' : 'fr')),
                ],
                const SizedBox(height: 10),
                ..._choices(qcm.choices, qcm.answer),
                if (_feedback != null && _outcome == _Outcome.playing)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_feedback!,
                        key: const ValueKey('pictoFeedback'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body(size: 13.5, weight: FontWeight.w800, color: AppColors.redBright)),
                  ),
                if (_outcome != _Outcome.playing) ...[
                  const SizedBox(height: 10),
                  _reveal(context, en),
                ],
              ],
            ),
          ),
          // Jokers fixés en bas, hors de la liste : toujours visibles et entiers, sans faire défiler (v0.7).
          if (_outcome == _Outcome.playing)
            Container(
              key: const ValueKey('pictoJokerBar'),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: const BoxDecoration(
                color: Color(0xE60C0906),
                border: Border(top: BorderSide(color: Color(0x55C9A24B))),
              ),
              child: _jokers(context, qcm.choices.length, qcm.answer),
            ),
        ],
      ),
    );
    if (widget.background != null) return BlurredBackdropScaffold(image: widget.background!, body: body);
    return Scaffold(backgroundColor: const Color(0xFF0C0906), body: body);
  }

  List<Widget> _choices(List<String> choices, int answer) {
    final playing = _outcome == _Outcome.playing;
    return [
      for (var i = 0; i < choices.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: _ChoiceTile(
            key: ValueKey('pictoChoice:$i'),
            // Tout en capitales : la casse des titres (souvent en capitales
            // dans pictos.json) ne doit pas trahir la bonne réponse.
            label: choices[i].toUpperCase(),
            state: _qcm.hit.contains(i)
                ? _TileState.trap
                : _qcm.cut.contains(i)
                    ? _TileState.cut
                    : playing
                        ? _TileState.idle
                        : i == answer
                            ? _TileState.right
                            : _TileState.dim,
            onTap: playing ? () => _tap(i, answer) : null,
          ),
        ),
    ];
  }

  Widget _jokers(BuildContext context, int choices, int answer) {
    final game = context.watch<GameState>();
    final t = AppLocalizations.of(context);
    const colors = AppColors(false);
    final inPlay = _trapsInPlay(choices, answer).length;
    final cutLabel = inPlay - 1 >= 2
        ? tr(context, 'Retirer 2 pièges', 'Remove 2 traps')
        : tr(context, 'Retirer 1 piège', 'Remove 1 trap');
    Widget jokerButton(JokerKind kind, String label, {required bool used, required VoidCallback onTap}) {
      final n = game.countOf(kind);
      final color = jokerColor(kind, colors);
      return Expanded(
        child: OutlinedButton(
          key: ValueKey('pictoJoker:${kind.name}'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            side: BorderSide(color: used ? const Color(0x44C9A24B) : color),
          ),
          onPressed: used ? null : onTap,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('${kind.icon} $label ${n > 0 ? '($n)' : '📺'}',
                style: AppTextStyles.body(
                    size: 12.5, weight: FontWeight.w700, color: used ? const Color(0x66ECE3D2) : color)),
          ),
        ),
      );
    }

    return Row(children: [
      jokerButton(JokerKind.hint, t.jokerHint, used: _qcm.hint, onTap: _useHint),
      const SizedBox(width: 10),
      jokerButton(JokerKind.eliminate, cutLabel,
          used: _qcm.cut.isNotEmpty || inPlay < 2, onTap: () => _useCut(choices, answer)),
    ]);
  }

  Widget _reveal(BuildContext context, bool en) {
    final picto = _picto;
    final (headline, color) = switch (_outcome) {
      _Outcome.won when _qcm.hit.isEmpty => (
          tr(context, 'Du premier coup ! +1 ★', 'First try! +1 ★'),
          AppColors.goldBright
        ),
      _Outcome.won => (tr(context, 'Bien rattrapé ! +1 ★', 'Nice recovery! +1 ★'), AppColors.goldBright),
      _Outcome.reread => (tr(context, 'Déjà trouvée ★', 'Already found ★'), AppColors.goldBright),
      _ => (tr(context, 'Raté… c\'était :', 'Missed… it was:'), const Color(0xFFCFC3AE)),
    };
    final title = picto.titleFor(en ? 'en' : 'fr');
    final other = en ? picto.titre : picto.titreUs;
    return Container(
      key: const ValueKey('pictoReveal'),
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
          Text(title, textAlign: TextAlign.center, style: AppTextStyles.display(size: 28, color: AppColors.goldBright)),
          if (other.isNotEmpty && other.toLowerCase() != title.toLowerCase())
            Text(other,
                textAlign: TextAlign.center, style: AppTextStyles.body(size: 12, color: const Color(0xFF9C8D78))),
          if (_outcome == _Outcome.lost)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  tr(context, 'Pas d\'étoile cette fois : tu pourras le retenter depuis la carte.',
                      'No star this time: you can try it again from the map.'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 12, color: const Color(0xFFCFC3AE))),
            ),
          const SizedBox(height: 10),
          _InfoBox(icon: '🎞️', text: picto.texteFor(en ? 'en' : 'fr')),
          const SizedBox(height: 14),
          ElevatedButton(
            key: const ValueKey('pictoNext'),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.crimson, padding: const EdgeInsets.symmetric(vertical: 13)),
            onPressed: widget.onNext,
            child: Text(widget.nextLabel(), style: AppTextStyles.display(size: 16, color: const Color(0xFFECE3D2))),
          ),
        ],
      ),
    );
  }
}

enum _TileState { idle, trap, cut, right, dim }

/// Une réponse du QCM.
class _ChoiceTile extends StatelessWidget {
  final String label;
  final _TileState state;
  final VoidCallback? onTap;
  const _ChoiceTile({super.key, required this.label, required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (state) {
      _TileState.idle => (const Color(0xE6120D09), AppColors.gold, const Color(0xFFECE3D2)),
      _TileState.trap => (const Color(0xFF5A1620), AppColors.redBright, const Color(0xCCFFFFFF)),
      _TileState.cut => (const Color(0x66120D09), const Color(0x33C9A24B), const Color(0x55ECE3D2)),
      _TileState.right => (const Color(0xFF3E6B3E), AppColors.greenBright, Colors.white),
      _TileState.dim => (const Color(0x99120D09), const Color(0x44C9A24B), const Color(0x99ECE3D2)),
    };
    final struck = state == _TileState.trap || state == _TileState.cut;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: state == _TileState.idle ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: state == _TileState.right ? 2 : 1),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 58,
                child: state == _TileState.cut
                    ? const Text('✂️', style: TextStyle(fontSize: 13, color: Color(0x88FFFFFF)))
                    : null,
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: fg).copyWith(
                    decoration: struck ? TextDecoration.lineThrough : null,
                    decorationColor: state == _TileState.trap ? Colors.white : fg,
                    decorationThickness: 2,
                  ),
                ),
              ),
              SizedBox(
                width: 58,
                child: switch (state) {
                  _TileState.trap => Container(
                      key: const ValueKey('pictoTrapTag'),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.redBright, borderRadius: BorderRadius.circular(6)),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(tr(context, 'PIÈGE !', 'TRAP!'),
                            style: AppTextStyles.body(size: 10.5, weight: FontWeight.w900, color: Colors.white)),
                      ),
                    ),
                  _TileState.right => const Align(
                      alignment: Alignment.centerRight, child: Icon(Icons.check_circle, color: Colors.white, size: 20)),
                  _ => null,
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttemptDots extends StatelessWidget {
  final int left;
  const _AttemptDots({required this.left});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var k = 0; k < kPictoAttempts; k++)
          Container(
            width: 11,
            height: 11,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: k < left ? AppColors.goldBright : const Color(0x33FFFFFF),
            ),
          ),
      ],
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String icon;
  final String text;
  const _InfoBox({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
      ),
      child: Text('$icon  $text',
          style: AppTextStyles.body(size: 13, color: const Color(0xFFECE3D2)).copyWith(height: 1.45)),
    );
  }
}

/// Image d'une énigme en pictos en plein écran : pincer pour zoomer, un
/// toucher pour fermer.
void _openFullScreen(BuildContext context, String asset) {
  Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, _, __) => _PictoFullScreen(asset: asset),
    transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
  ));
}

class _PictoFullScreen extends StatelessWidget {
  final String asset;
  const _PictoFullScreen({required this.asset});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('pictoFullScreen'),
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      // Material : styles de texte normaux (sinon soulignés en jaune).
      child: Material(
        color: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Center(
                    child: Hero(
                      tag: 'picto:${asset.split('/').last.split('.').first}',
                      child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 14,
                child: IgnorePointer(
                  child: Text(
                    tr(context, 'Pince pour zoomer · touche pour fermer', 'Pinch to zoom · tap to close'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 12, color: const Color(0xFFCFC3AE)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

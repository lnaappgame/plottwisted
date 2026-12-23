import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_localizations.dart';
import '../models/puzzle.dart';
import '../screens/single_riddle.dart';
import '../services/app_settings.dart';
import '../services/game_state.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';

class ResultOverlay extends StatelessWidget {
  final VoidCallback onNext;

  /// Libellé du bouton principal (mode énigme seule du Continent : « ÉNIGME
  /// SUIVANTE » ou « RETOUR À LA CARTE ») ; par défaut « FILM SUIVANT ».
  final String? nextLabel;

  /// Étoile et avancée de la zone, en tête (énigme écrite de la carte tout
  /// juste trouvée) ; null partout ailleurs.
  final ZoneGain? gain;
  const ResultOverlay({super.key, required this.onNext, this.nextLabel, this.gain});

  Widget _gainBlock(ZoneGain g, AppColors colors, bool en) {
    return Container(
      key: const ValueKey('zoneGain'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.gold.withOpacity(0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold.withOpacity(0.35)),
      ),
      child: Column(
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: '★ ', style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: AppColors.goldBright)),
              TextSpan(text: g.headline()),
            ]),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: colors.cream),
          ),
          const SizedBox(height: 6),
          Row(
            key: const ValueKey('zoneGainStars'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < g.total; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text('★',
                      style: AppTextStyles.body(
                          size: 20,
                          weight: FontWeight.w700,
                          color: i < g.found ? AppColors.goldBright : colors.muted.withOpacity(0.45))),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(g.progressLine(en),
              key: const ValueKey('zoneGainLine'),
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                  size: 13,
                  weight: g.conquered ? FontWeight.w700 : FontWeight.w400,
                  color: g.conquered ? AppColors.goldBright : colors.muted)),
        ],
      ),
    );
  }

  List<InlineSpan> _personRevealSpans(BuildContext context, NameColor initial, PersonRef person, AppColors colors, bool colorblindMode, String locale) {
    String parenText;
    String? filmNote;
    switch (initial) {
      case NameColor.blue:
        parenText = person.actorFor(locale); filmNote = null;
        break;
      case NameColor.red:
        parenText = person.decoyFor(locale);
        filmNote = person.decoyFilmFor(locale).isNotEmpty ? person.decoyFilmFor(locale) : null;
        break;
      case NameColor.orange:
        parenText = person.sameRoleActorFor(locale);
        filmNote = person.sameRoleFilmFor(locale).isNotEmpty ? person.sameRoleFilmFor(locale) : null;
        break;
      case NameColor.violet:
        parenText = person.violetFor(locale); filmNote = null;
        break;
      case NameColor.green:
        parenText = person.actorFor(locale); filmNote = null;
        break;
    }
    final parenColor = colors.forNameColor(initial == NameColor.green ? NameColor.blue : initial);
    final realName = TextSpan(
        text: person.realFor(locale), style: TextStyle(color: colors.forNameColor(NameColor.green), fontWeight: FontWeight.w700));
    // Donnée absente (ex. acteur non renseigné) : le vrai nom seul, sans « () ».
    if (parenText.trim().isEmpty) return [realName];
    if (colorblindMode) {
      parenText = '${AppColors.symbolForNameColor(initial == NameColor.green ? NameColor.blue : initial)} $parenText';
    }
    return [
      realName,
      const TextSpan(text: ' ('),
      TextSpan(text: parenText, style: TextStyle(color: parenColor, fontStyle: FontStyle.italic)),
      if (filmNote != null)
        TextSpan(text: AppLocalizations.of(context).resultInFilm(filmNote), style: TextStyle(color: parenColor, fontStyle: FontStyle.italic)),
      const TextSpan(text: ')'),
    ];
  }

  /// Reconstitue le pitch complet avec {p1}/{p2} remplacés par le vrai nom
  /// suivi du nom "de l'énigme" entre parenthèses, puis l'indice ajouté à
  /// la fin — comme sur l'écran de révélation du prototype HTML.
  List<InlineSpan> _correctedPitchSpans(BuildContext context, Puzzle puzzle, AppColors colors, bool colorblindMode, String locale) {
    final spans = <InlineSpan>[];
    var remaining = puzzle.pitchTemplateFor(locale);
    final tokens = [
      ('{p1}', puzzle.p1, puzzle.p1InitialColor),
      if (puzzle.hasP2) ('{p2}', puzzle.p2, puzzle.p2InitialColor),
    ];

    while (remaining.isNotEmpty) {
      int? nextIdx;
      String? matchToken;
      PersonRef? matchPerson;
      NameColor? matchColor;
      for (final t in tokens) {
        final idx = remaining.indexOf(t.$1);
        if (idx != -1 && (nextIdx == null || idx < nextIdx)) {
          nextIdx = idx; matchToken = t.$1; matchPerson = t.$2; matchColor = t.$3;
        }
      }
      if (nextIdx == null) { spans.add(TextSpan(text: remaining)); break; }
      if (nextIdx > 0) spans.add(TextSpan(text: remaining.substring(0, nextIdx)));
      spans.addAll(_personRevealSpans(context, matchColor!, matchPerson!, colors, colorblindMode, locale));
      remaining = remaining.substring(nextIdx + matchToken!.length);
    }

    final hint = puzzle.extraHintFor(locale);
    if (hint.isNotEmpty) {
      spans.add(TextSpan(text: ' $hint'));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GameState>();
    final settings = context.watch<AppSettings>();
    final colors = AppColors(settings.isLightTheme, colorblind: settings.colorblindMode);
    final puzzle = game.currentPuzzle;
    final t = AppLocalizations.of(context);

    return Container(
      color: Colors.black.withOpacity(0.92),
      alignment: Alignment.center,
      padding: EdgeInsets.all(gain != null ? 10 : 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          padding: gain != null ? const EdgeInsets.fromLTRB(20, 14, 20, 14) : const EdgeInsets.fromLTRB(22, 28, 22, 22),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [colors.bgPanel2, colors.bgPanel]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gold.withOpacity(0.35)),
          ),
          // Le contenu défile si l'écran est petit (360 × 640 avec l'avancée de
          // la zone) ; le bouton principal reste épinglé en bas, toujours
          // visible et touchable. Sur grand écran, rien ne change.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (gain != null) _gainBlock(gain!, colors, game.locale == 'en'),
              Text(puzzle.titleFor(game.locale), textAlign: TextAlign.center, style: AppTextStyles.display(size: 28)),
              if (puzzle.extraAnswerFor(game.locale).isNotEmpty)
                Text('+ ${puzzle.extraAnswerFor(game.locale)}',
                    textAlign: TextAlign.center, style: AppTextStyles.display(size: 20, color: AppColors.goldBright)),
              Text(puzzle.year, style: AppTextStyles.body(size: 12, color: colors.muted)),
              SizedBox(height: gain != null ? 8 : 14),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(gain != null ? 10 : 14),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.25), borderRadius: BorderRadius.circular(10)),
                child: RichText(
                  textAlign: TextAlign.left,
                  text: TextSpan(
                    style: AppTextStyles.body(size: 14, color: colors.cream).copyWith(height: 1.6),
                    children: _correctedPitchSpans(context, puzzle, colors, settings.colorblindMode, game.locale),
                  ),
                ),
              ),
              if (puzzle.revealNoteFor(game.locale).isNotEmpty) ...[
                SizedBox(height: gain != null ? 6 : 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.gold.withOpacity(0.2)),
                  ),
                  child: Text(
                    puzzle.revealNoteFor(game.locale),
                    textAlign: TextAlign.left,
                    style: AppTextStyles.body(size: 12.5, color: colors.muted).copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
              ],
              SizedBox(height: gain != null ? 8 : 14),
              if (puzzle.linkUrlFor(game.locale).isNotEmpty)
                TextButton.icon(
                  onPressed: () => launchUrl(Uri.parse(puzzle.linkUrlFor(game.locale)), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new, size: 14, color: AppColors.gold),
                  label: Text(t.resultSeeFilmSheet, style: AppTextStyles.body(size: 12, color: AppColors.gold)),
                ),
              // Résultat sans spoiler (monde, niveau, temps) : pas pour le tutoriel.
              if (!game.inTutorial) ...[
                SizedBox(
                  width: double.infinity,
                  child: Builder(
                    builder: (buttonContext) => OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.gold),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => ShareService.share(
                        buttonContext,
                        t.shareLevelText(
                            game.worldIndex,
                            game.currentLevelNumber,
                            ShareService.attemptGrid(game.attemptRows),
                            ShareService.resultDetails(
                                ShareService.formatDuration(game.lastSolveDuration.inSeconds), game.jokersUsed,
                                skipped: game.solvedWithSkip,
                                noJoker: t.shareNoJoker,
                                skippedLabel: t.shareSkipped),
                            ShareService.link(ShareService.sourceLevel)),
                      ),
                      icon: const Icon(Icons.share, size: 16, color: AppColors.gold),
                      label: Text(t.shareButton,
                          style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
                    ),
                  ),
                ),
                SizedBox(height: gain != null ? 6 : 10),
              ],
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.crimson,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onNext,
                  child: Text(nextLabel ?? t.resultNextFilm, style: AppTextStyles.display(size: 16, color: colors.cream)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../theme/app_theme.dart';
import 'common.dart';

/// Version web de test (kWebTest, Projet 1B) : un mot d'accueil, l'avis du
/// testeur et l'essai de la carte d'un ancien joueur.
///
/// L'avis n'est stocké nulle part chez nous : le bouton « Envoyer à Damien »
/// ouvre le partage du téléphone (WhatsApp, SMS…) avec les réponses en texte,
/// et le testeur l'envoie lui-même. Sans partage possible (ordinateur), le
/// texte est copié pour être collé dans un message.
Future<void> showWebTestPanel(BuildContext context, {required Future<void> Function() onDemo}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: const Color(0xFF241C16),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18), side: BorderSide(color: AppColors.gold.withValues(alpha: 0.6))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('VERSION DE TEST', textAlign: TextAlign.center, style: AppTextStyles.display(size: 24)),
            const SizedBox(height: 8),
            Text(
              'Merci de tester la nouvelle version de Plot Twist(ed) ! Joue autant que tu veux, '
              'puis dis-nous ce que tu en penses : ton avis décide de la suite.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body(size: 13.5, color: const Color(0xFFECE3D2)).copyWith(height: 1.4),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              key: const ValueKey('webTestFeedback'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.crimson, padding: const EdgeInsets.symmetric(vertical: 13)),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _showFeedback(context);
              },
              child: Text('📝 DONNER MON AVIS', style: AppTextStyles.display(size: 16, color: const Color(0xFFECE3D2))),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              key: const ValueKey('webTestDemo'),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: dialogContext,
                  builder: (c) => AlertDialog(
                    backgroundColor: const Color(0xFF241C16),
                    title: Text('Carte d\'un ancien joueur', style: AppTextStyles.display(size: 20)),
                    content: Text(
                      'Ta partie de test repart de celle d\'un joueur qui avait trouvé 122 énigmes dans l\'ancienne '
                      'version : tu verras comment sa progression est reprise sur la carte. Ta carte actuelle est '
                      'remplacée.',
                      style: AppTextStyles.body(size: 13.5, color: const Color(0xFFECE3D2)).copyWith(height: 1.4),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.of(c).pop(false),
                          child: Text('Annuler', style: AppTextStyles.body(size: 14, color: const Color(0xFFCFC3AE)))),
                      TextButton(
                          key: const ValueKey('webTestDemoConfirm'),
                          onPressed: () => Navigator.of(c).pop(true),
                          child: Text('Essayer',
                              style: AppTextStyles.body(size: 14, weight: FontWeight.w800, color: AppColors.goldBright))),
                    ],
                  ),
                );
                if (ok != true || !dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                await onDemo();
              },
              child: Text('⭐ Voir la carte d\'un ancien joueur',
                  style: AppTextStyles.body(size: 13.5, weight: FontWeight.w700, color: AppColors.gold)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text('Fermer', style: AppTextStyles.body(size: 13, color: AppColors.gold)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Les questions de l'avis (choix par défaut, ajustables par Damien).
const List<({String question, List<String> choices})> kWebTestQuestions = [
  (question: 'La carte te donne-t-elle envie de jouer plus longtemps ?', choices: ['Oui', 'Un peu', 'Non']),
  (
    question: 'Les mini-zones « Titres absurdes » :',
    choices: ['J\'adore', 'Sympa', 'Bof', 'Pas trouvées']
  ),
  (
    question: 'Par rapport à l\'ancienne version, tu préfères :',
    choices: ['La nouvelle', 'L\'ancienne', 'Je ne sais pas']
  ),
];

/// Le texte de l'avis, tel qu'il part dans le message.
String webTestFeedbackText({required List<String?> answers, required String comment, required String name}) {
  final b = StringBuffer('Plot Twist(ed), version de test : mon avis');
  if (name.trim().isNotEmpty) b.write(' (${name.trim()})');
  b.writeln();
  for (var i = 0; i < kWebTestQuestions.length; i++) {
    b.writeln('${i + 1}. ${kWebTestQuestions[i].question} ${answers[i] ?? '—'}');
  }
  if (comment.trim().isNotEmpty) b.writeln('${kWebTestQuestions.length + 1}. Un mot : ${comment.trim()}');
  return b.toString().trim();
}

void _showFeedback(BuildContext context) {
  showDialog<void>(context: context, builder: (_) => const _FeedbackDialog());
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog();

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final List<String?> _answers = List.filled(kWebTestQuestions.length, null);
  final _comment = TextEditingController();
  final _name = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Partage du téléphone (WhatsApp, SMS…) ; à défaut, copie du texte ; à
  /// défaut encore (navigateur qui refuse les deux), le texte affiché pour
  /// une copie à la main. Jamais d'envoi vers un serveur.
  Future<void> _send() async {
    final text = webTestFeedbackText(answers: _answers, comment: _comment.text, name: _name.text);
    var shared = false;
    try {
      final r = await SharePlus.instance.share(ShareParams(text: text));
      shared = r.status != ShareResultStatus.unavailable;
    } catch (_) {
      shared = false;
    }
    var copied = false;
    if (!shared) {
      try {
        await Clipboard.setData(ClipboardData(text: text));
        copied = true;
      } catch (_) {
        copied = false;
      }
    }
    if (!mounted) return;
    final nav = Navigator.of(context);
    final outer = nav.context;
    nav.pop();
    if (shared || copied) {
      showMapToast(
          outer,
          'Merci !',
          shared
              ? 'Ton avis est prêt à partir : envoie-le à Damien.'
              : 'Ton avis est copié : colle-le dans un message à Damien.');
      return;
    }
    await showDialog<void>(
      context: outer,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF241C16),
        title: Text('Ton avis', style: AppTextStyles.display(size: 20)),
        content: SingleChildScrollView(
          child: SelectableText(
            'Copie ce texte et envoie-le à Damien :\n\n$text',
            style: AppTextStyles.body(size: 13.5, color: const Color(0xFFECE3D2)).copyWith(height: 1.4),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: Text('Fermer', style: AppTextStyles.body(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cream = AppTextStyles.body(size: 13.5, color: const Color(0xFFECE3D2));
    InputDecoration deco(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: AppTextStyles.body(size: 13, color: const Color(0x99CFC3AE)),
          isDense: true,
          filled: true,
          fillColor: const Color(0x33000000),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        );
    return Dialog(
      key: const ValueKey('webTestFeedbackDialog'),
      backgroundColor: const Color(0xFF241C16),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18), side: BorderSide(color: AppColors.gold.withValues(alpha: 0.6))),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('TON AVIS', textAlign: TextAlign.center, style: AppTextStyles.display(size: 24)),
            const SizedBox(height: 12),
            for (var i = 0; i < kWebTestQuestions.length; i++) ...[
              Text('${i + 1}. ${kWebTestQuestions[i].question}',
                  style: cream.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in kWebTestQuestions[i].choices)
                    ChoiceChip(
                      key: ValueKey('webTestQ$i:$c'),
                      label: Text(c),
                      selected: _answers[i] == c,
                      onSelected: (_) => setState(() => _answers[i] = c),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Text('${kWebTestQuestions.length + 1}. Un mot, une idée, un bug ?',
                style: cream.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(controller: _comment, maxLines: 3, style: cream, decoration: deco('Facultatif')),
            const SizedBox(height: 10),
            TextField(controller: _name, style: cream, decoration: deco('Ton prénom (facultatif)')),
            const SizedBox(height: 14),
            ElevatedButton(
              key: const ValueKey('webTestSend'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.crimson, padding: const EdgeInsets.symmetric(vertical: 13)),
              onPressed: _send,
              child: Text('ENVOYER À DAMIEN', style: AppTextStyles.display(size: 16, color: const Color(0xFFECE3D2))),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Plus tard', style: AppTextStyles.body(size: 13, color: AppColors.gold)),
            ),
          ],
        ),
      ),
    );
  }
}

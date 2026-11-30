import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show AssetBundle;

import 'pictos.dart' show stableSeed;

/// Une question d'une mini-zone fun (Projet 1B) : une question, 4 réponses
/// dont une seule juste, et une petite révélation (l'anecdote).
///
/// Format des fichiers `assets/fun/*.json` : celui des commandes passées à
/// Cowork (notes/refonte-pt2/COWORK-1B-COMMANDES.md). La bonne réponse y est
/// à la place `bonne` (en pratique la première) ; le jeu mélange l'ordre à
/// l'affichage, de façon stable, et à la même place en français et en anglais.
class FunQuestion {
  final String id;

  /// Genre de quiz : « absurde » (titres dans les mauvaises langues),
  /// « betisier », « anecdotes ».
  final String kind;
  final Set<String> langs;
  final String question, questionEn;
  final List<String> choices, choicesEn;
  final int answer;
  final String reveal, revealEn;
  final bool family;

  const FunQuestion({
    required this.id,
    required this.kind,
    required this.langs,
    required this.question,
    required this.questionEn,
    required this.choices,
    required this.choicesEn,
    required this.answer,
    required this.reveal,
    required this.revealEn,
    required this.family,
  });

  /// La question existe dans cette langue (texte, 4 réponses et révélation).
  bool hasLang(String locale) => locale == 'en'
      ? langs.contains('en') && questionEn.isNotEmpty && choicesEn.length == 4
      : langs.contains('fr') && question.isNotEmpty && choices.length == 4;

  String questionFor(String locale) => locale == 'en' && hasLang('en') ? questionEn : question;
  String revealFor(String locale) => locale == 'en' && hasLang('en') ? revealEn : reveal;

  /// Les 4 réponses dans l'ordre affiché, et la place de la bonne.
  ({List<String> choices, int answer}) qcmFor(String locale) {
    final items = locale == 'en' && hasLang('en') ? choicesEn : choices;
    final order = List<int>.generate(items.length, (i) => i)..shuffle(Random(stableSeed('fun:$id')));
    return (choices: [for (final i in order) items[i]], answer: order.indexOf(answer));
  }

  static List<String> _strings(Object? v) => [for (final e in (v as List?) ?? const []) '$e'];

  factory FunQuestion.fromJson(Map<String, dynamic> j, {required String kind}) => FunQuestion(
        id: j['id'] as String,
        kind: kind,
        langs: _strings(j['langues']).toSet(),
        question: j['question'] as String? ?? '',
        questionEn: j['questionEn'] as String? ?? '',
        choices: _strings(j['choix']),
        choicesEn: _strings(j['choixEn']),
        answer: (j['bonne'] as num?)?.toInt() ?? 0,
        reveal: j['revelation'] as String? ?? '',
        revealEn: j['revelationEn'] as String? ?? '',
        family: j['famille'] == true,
      );
}

/// Toutes les questions des mini-zones fun, par genre, dans l'ordre des
/// fichiers listés par `assets/fun/index.json`.
class FunQuiz {
  static const indexPath = 'assets/fun/index.json';
  final Map<String, List<FunQuestion>> byKind;
  const FunQuiz(this.byKind);

  static const empty = FunQuiz({});

  List<FunQuestion> of(String kind) => byKind[kind] ?? const [];

  /// Lit des fichiers de questions (contenu JSON). Une question mal formée
  /// (pas 4 réponses, bonne réponse hors des 4) ou déjà vue est ignorée.
  static FunQuiz parse(Iterable<String> files) {
    final out = <String, List<FunQuestion>>{};
    final seen = <String>{};
    for (final raw in files) {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final kind = j['type'] as String? ?? '';
      for (final q in (j['questions'] as List? ?? const [])) {
        final f = FunQuestion.fromJson((q as Map).cast<String, dynamic>(), kind: kind);
        if (f.choices.length != 4 || f.answer < 0 || f.answer > 3 || !seen.add(f.id)) continue;
        out.putIfAbsent(kind, () => []).add(f);
      }
    }
    return FunQuiz(out);
  }

  static Future<FunQuiz> load(AssetBundle bundle) async {
    final index = jsonDecode(await bundle.loadString(indexPath, cache: false)) as Map<String, dynamic>;
    final files = [
      for (final f in (index['fichiers'] as List? ?? const [])) await bundle.loadString('assets/fun/$f', cache: false)
    ];
    return parse(files);
  }
}

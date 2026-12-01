import 'fraction.dart';
import 'rng.dart';

/// How a number answer must be written to count as right.
enum NumberForm {
  /// Any equal value (6/8 is accepted for 3/4).
  any,

  /// Equal value in lowest terms; mixed or improper both fine.
  simplest,

  /// Equal value written as a mixed number (or a whole number).
  mixed,

  /// Equal value written as an improper fraction a/b (or a whole number).
  improper,
}

enum AnswerType { number, choice }

/// One button in a multiple-choice question. [key] is unique in the question.
class Choice {
  const Choice({required this.key, required this.label, this.error});

  final String key;

  /// Prompt markup shown on the button.
  final String label;

  /// Error kind this choice stands for (null for the right choice).
  final String? error;
}

/// A wrong number answer that a known mistake produces.
class ErrorAnswer {
  const ErrorAnswer(this.kind, this.value, {this.label});

  final String kind;
  final Fraction value;

  /// How the wrong answer looks on an MCQ button (defaults to [value]).
  final String? label;
}

class Question {
  Question({
    required this.templateId,
    required this.skillId,
    required this.level,
    required this.prompt,
    required this.type,
    required this.explanation,
    required this.expectedMs,
    this.answer,
    this.form = NumberForm.any,
    this.answerKey,
    this.choices = const [],
    this.errors = const [],
  }) : assert(type == AnswerType.number ? answer != null : answerKey != null);

  final String templateId;
  final String skillId;
  final int level;

  /// Prompt markup (see `fractionMarkup`).
  final String prompt;
  final AnswerType type;

  /// The right value, for number questions.
  final Fraction? answer;
  final NumberForm form;

  /// The right choice key, for choice questions and number questions shown
  /// as multiple choice.
  final String? answerKey;

  /// Non-empty when the question is shown as multiple choice.
  final List<Choice> choices;

  /// Known mistakes for number questions (used to tag typed answers).
  final List<ErrorAnswer> errors;

  /// Short worked answer, shown after answering (markup).
  final String explanation;

  /// Time a fluent student needs, for the speed rules.
  final int expectedMs;

  bool get isMcq => choices.isNotEmpty;

  /// The right answer as the student sees it.
  String get answerLabel {
    if (isMcq) return choices.firstWhere((c) => c.key == answerKey).label;
    return answer!.markup(mixed: form == NumberForm.mixed);
  }
}

/// Builds a number question; with [mcq] it also builds 4 choices from the
/// known mistakes (plus near misses when there are fewer than 3 mistakes).
Question numberQuestion({
  required String templateId,
  required String skillId,
  required int level,
  required String prompt,
  required Fraction answer,
  required List<ErrorAnswer> errors,
  required String explanation,
  required int expectedMs,
  required bool mcq,
  required Rng rng,
  NumberForm form = NumberForm.simplest,
}) {
  final mixed = form == NumberForm.mixed;
  String label(Fraction f) => f.markup(mixed: mixed);
  final cleanErrors = <ErrorAnswer>[];
  for (final e in errors) {
    // A mistake that lands on the right value only matters when it is shown
    // differently (e.g. an unsimplified 6/8 for 3/4).
    if (e.value == answer && e.label == null) continue;
    cleanErrors.add(e);
  }
  if (!mcq) {
    return Question(
      templateId: templateId,
      skillId: skillId,
      level: level,
      prompt: prompt,
      type: AnswerType.number,
      answer: answer,
      form: form,
      errors: cleanErrors,
      explanation: explanation,
      expectedMs: expectedMs,
    );
  }
  final correctLabel = label(answer);
  final choices = <Choice>[Choice(key: correctLabel, label: correctLabel)];
  final used = {correctLabel};
  for (final e in cleanErrors) {
    if (choices.length == 4) break;
    final l = e.label ?? label(e.value);
    if (used.add(l)) choices.add(Choice(key: l, label: l, error: e.kind));
  }
  // Near misses so every MCQ has 4 buttons.
  final nudges = <Fraction>[
    answer + Fraction.one,
    answer - Fraction.one,
    answer + Fraction(2),
    answer * Fraction(2),
    answer - Fraction(2),
    answer + Fraction(1, answer.den == 1 ? 2 : answer.den),
    -answer,
    answer + Fraction(10),
  ];
  for (final f in nudges) {
    if (choices.length == 4) break;
    final l = label(f);
    if (used.add(l)) choices.add(Choice(key: l, label: l, error: 'other'));
  }
  rng.shuffle(choices);
  return Question(
    templateId: templateId,
    skillId: skillId,
    level: level,
    prompt: prompt,
    type: AnswerType.number,
    answer: answer,
    form: form,
    answerKey: correctLabel,
    choices: choices,
    errors: cleanErrors,
    explanation: explanation,
    expectedMs: expectedMs,
  );
}

/// Builds a choice question. [choices] are shuffled unless [shuffle] is
/// false (e.g. the fixed `<`, `=`, `>` row).
Question choiceQuestion({
  required String templateId,
  required String skillId,
  required int level,
  required String prompt,
  required String answerKey,
  required List<Choice> choices,
  required String explanation,
  required int expectedMs,
  required Rng rng,
  bool shuffle = true,
}) {
  assert(choices.any((c) => c.key == answerKey));
  final list = [...choices];
  if (shuffle) rng.shuffle(list);
  return Question(
    templateId: templateId,
    skillId: skillId,
    level: level,
    prompt: prompt,
    type: AnswerType.choice,
    answerKey: answerKey,
    choices: list,
    explanation: explanation,
    expectedMs: expectedMs,
  );
}

/// The fixed `<`, `=`, `>` buttons. [errorFor] gives the mistake behind each
/// wrong sign, if one is known.
List<Choice> signChoices(String answer, Map<String, String> errorFor) => [
      for (final s in const ['<', '=', '>'])
        Choice(key: s, label: s, error: s == answer ? null : (errorFor[s] ?? 'other')),
    ];

/// Sign for a compareTo result: -1 -> '<', 0 -> '=', 1 -> '>'.
String signFromCompare(int c) => c < 0 ? '<' : (c > 0 ? '>' : '=');

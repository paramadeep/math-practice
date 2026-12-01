import 'fraction.dart';
import 'question.dart';

/// A number as the student typed it, before any simplifying.
class TypedNumber {
  const TypedNumber({
    required this.value,
    required this.isMixed,
    required this.isFraction,
    required this.isReduced,
  });

  final Fraction value;

  /// Written like "2 1/3".
  final bool isMixed;

  /// Written with a fraction bar (mixed or a/b).
  final bool isFraction;

  /// The fraction part has no common factor and is not over 1 ("4/1").
  final bool isReduced;
}

final _int = RegExp(r'^-?\d+$');
final _frac = RegExp(r'^(-?)(\d+)/(\d+)$');
final _mixed = RegExp(r'^(-?)(\d+) (\d+)/(\d+)$');

/// Reads "12", "-3", "3/4", "-3/4", "2 1/3", "-2 1/3". Returns null when the
/// text is not a number in one of those shapes (the UI then asks again and
/// nothing is recorded).
TypedNumber? parseTyped(String input) {
  var s = input.replaceAll(minus, '-').replaceAll('–', '-').trim();
  s = s.replaceAll(RegExp(r'\s*/\s*'), '/').replaceAll(RegExp(r'\s+'), ' ');
  if (s.isEmpty || s.length > 24) return null;
  if (_int.hasMatch(s)) {
    final v = int.tryParse(s);
    if (v == null) return null;
    return TypedNumber(value: Fraction(v), isMixed: false, isFraction: false, isReduced: true);
  }
  final f = _frac.firstMatch(s);
  if (f != null) {
    final n = int.parse(f.group(2)!), d = int.parse(f.group(3)!);
    if (d == 0) return null;
    final sign = f.group(1) == '-' ? -1 : 1;
    return TypedNumber(
      value: Fraction(sign * n, d),
      isMixed: false,
      isFraction: true,
      isReduced: d != 1 && gcd(n, d) == 1,
    );
  }
  final m = _mixed.firstMatch(s);
  if (m != null) {
    final w = int.parse(m.group(2)!), n = int.parse(m.group(3)!), d = int.parse(m.group(4)!);
    // "2 5/3" or "0 1/2" are not mixed numbers.
    if (d == 0 || n == 0 || n >= d || w == 0) return null;
    final sign = m.group(1) == '-' ? -1 : 1;
    return TypedNumber(
      value: Fraction(sign * (w * d + n), d),
      isMixed: true,
      isFraction: true,
      isReduced: gcd(n, d) == 1,
    );
  }
  return null;
}

class CheckResult {
  const CheckResult({required this.correct, this.error, this.note});

  final bool correct;

  /// Mistake kind for a wrong answer, when we can tell ("other" otherwise).
  final String? error;

  /// Extra feedback, e.g. "Right value; write it in simplest form."
  final String? note;
}

/// Checks a multiple-choice pick.
CheckResult checkChoice(Question q, String key) {
  if (key == q.answerKey) return const CheckResult(correct: true);
  final picked = q.choices.where((c) => c.key == key);
  return CheckResult(correct: false, error: picked.isEmpty ? 'other' : (picked.first.error ?? 'other'));
}

/// Checks a typed number against [q] (a number question).
CheckResult checkTyped(Question q, TypedNumber t) {
  final answer = q.answer!;
  if (t.value != answer) {
    for (final e in q.errors) {
      if (e.value == t.value && e.value != answer) return CheckResult(correct: false, error: e.kind);
    }
    return const CheckResult(correct: false, error: 'other');
  }
  switch (q.form) {
    case NumberForm.any:
      return const CheckResult(correct: true);
    case NumberForm.simplest:
      if (answer.isInteger && t.isFraction) {
        return const CheckResult(correct: false, error: 'unsimplified', note: 'Right value. It is a whole number, so write it without a fraction.');
      }
      if (t.isFraction && !t.isReduced) {
        return const CheckResult(correct: false, error: 'unsimplified', note: 'Right value, but not in simplest form.');
      }
      return const CheckResult(correct: true);
    case NumberForm.mixed:
      if (answer.isInteger) {
        return t.isFraction
            ? const CheckResult(correct: false, error: 'unsimplified', note: 'Right value. It is a whole number.')
            : const CheckResult(correct: true);
      }
      if (!t.isMixed) {
        return const CheckResult(correct: false, error: 'not-mixed', note: 'Right value, but the question asks for a mixed fraction.');
      }
      if (!t.isReduced) {
        return const CheckResult(correct: false, error: 'unsimplified', note: 'Right value, but not in simplest form.');
      }
      return const CheckResult(correct: true);
    case NumberForm.improper:
      if (answer.isInteger) return const CheckResult(correct: true);
      if (t.isMixed) {
        return const CheckResult(correct: false, error: 'not-improper', note: 'Right value, but the question asks for an improper fraction.');
      }
      if (!t.isReduced) {
        return const CheckResult(correct: false, error: 'unsimplified', note: 'Right value, but not in simplest form.');
      }
      return const CheckResult(correct: true);
  }
}

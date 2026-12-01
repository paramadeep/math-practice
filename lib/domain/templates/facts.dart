import '../fraction.dart';
import '../question.dart';
import '../rng.dart';
import 'template.dart';

/// Number facts: the fluency layer (the "game"). Two levels only:
/// L1 easy facts, L2 harder facts. Answers must be fast to count at L1.
abstract class _Fact extends Template {
  const _Fact();

  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 2;

  static int expected(int level) => level == 1 ? 3000 : 6000;

  Question make(Rng rng, int level, String skillId, bool mcq, String prompt, int answer, List<ErrorAnswer> errors, String explanation) =>
      numberQuestion(
        templateId: id,
        skillId: skillId,
        level: level,
        prompt: prompt,
        answer: Fraction(answer),
        errors: errors,
        explanation: explanation,
        expectedMs: expected(level),
        mcq: mcq,
        rng: rng,
        form: NumberForm.any,
      );
}

class AddFacts extends _Fact {
  const AddFacts();
  @override
  String get id => 'facts.add';
  @override
  String get title => 'Addition facts';
  @override
  Map<int, String> get levelMeaning => const {1: 'Add two single digits', 2: 'Add a single digit to a two-digit number, with carrying'};

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    int a, b;
    if (level <= 1) {
      a = rng.range(1, 9);
      b = rng.range(1, 9);
    } else {
      b = rng.range(3, 9);
      a = rng.range(1, 8) * 10 + rng.range(10 - b, 9);
    }
    final ans = a + b;
    return make(rng, level, skillId, mcq, '$a + $b = ?', ans, [
      ErrorAnswer('off-by-one', Fraction(ans + 1)),
      ErrorAnswer('off-by-one', Fraction(ans - 1)),
      if (level >= 2) ErrorAnswer('no-carry', Fraction(ans - 10)),
      ErrorAnswer('wrong-operation', Fraction((a - b).abs())),
    ], '$a + $b = $ans');
  }
}

class SubFacts extends _Fact {
  const SubFacts();
  @override
  String get id => 'facts.sub';
  @override
  String get title => 'Subtraction facts';
  @override
  Map<int, String> get levelMeaning => const {1: 'Take a single digit from a number up to 18', 2: 'Take a single digit from a two-digit number, with borrowing'};

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    int a, b;
    if (level <= 1) {
      final x = rng.range(1, 9);
      b = rng.range(1, 9);
      a = x + b;
    } else {
      b = rng.range(3, 9);
      a = rng.range(2, 9) * 10 + rng.range(0, b - 1);
    }
    final ans = a - b;
    final ones = a % 10;
    return make(rng, level, skillId, mcq, '$a $minus $b = ?', ans, [
      if (level >= 2) ErrorAnswer('smaller-from-larger', Fraction(a - ones + (b - ones))),
      ErrorAnswer('off-by-one', Fraction(ans + 1)),
      ErrorAnswer('off-by-one', Fraction(ans - 1)),
      ErrorAnswer('wrong-operation', Fraction(a + b)),
    ], '$a $minus $b = $ans');
  }
}

class MulFacts extends _Fact {
  const MulFacts();
  @override
  String get id => 'facts.mul';
  @override
  String get title => 'Times tables';
  @override
  Map<int, String> get levelMeaning => const {1: 'Tables 2, 3, 4, 5 and 10', 2: 'Tables 6 to 9, 11 and 12'};

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final a = rng.pick(level <= 1 ? const [2, 3, 4, 5, 10] : const [6, 7, 8, 9, 11, 12]);
    final b = rng.range(level <= 1 ? 1 : 2, level <= 1 ? 10 : 12);
    final swap = rng.nextBool();
    final x = swap ? b : a, y = swap ? a : b;
    final ans = a * b;
    return make(rng, level, skillId, mcq, '$x × $y = ?', ans, [
      ErrorAnswer('neighbour-fact', Fraction(a * (b + 1))),
      ErrorAnswer('neighbour-fact', Fraction(a * (b - 1))),
      ErrorAnswer('wrong-operation', Fraction(a + b)),
    ], '$x × $y = $ans');
  }
}

class DivFacts extends _Fact {
  const DivFacts();
  @override
  String get id => 'facts.div';
  @override
  String get title => 'Division facts';
  @override
  Map<int, String> get levelMeaning => const {1: 'Divide using tables 2, 3, 4, 5 and 10', 2: 'Divide using tables 6 to 9, 11 and 12'};

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final d = rng.pick(level <= 1 ? const [2, 3, 4, 5, 10] : const [6, 7, 8, 9, 11, 12]);
    final q = rng.range(level <= 1 ? 1 : 2, level <= 1 ? 10 : 12);
    final n = d * q;
    return make(rng, level, skillId, mcq, '$n ÷ $d = ?', q, [
      ErrorAnswer('neighbour-fact', Fraction(q + 1)),
      ErrorAnswer('neighbour-fact', Fraction(q - 1)),
      ErrorAnswer('wrong-operation', Fraction(n - d)),
    ], '$n ÷ $d = $q, because $d × $q = $n');
  }
}

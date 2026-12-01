import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/answer_check.dart';
import 'package:mathme/domain/fraction.dart';
import 'package:mathme/domain/question.dart';

Question q(Fraction answer, NumberForm form, [List<ErrorAnswer> errors = const []]) => Question(
      templateId: 't',
      skillId: 's',
      level: 2,
      prompt: 'p',
      type: AnswerType.number,
      answer: answer,
      form: form,
      errors: errors,
      explanation: '',
      expectedMs: 1000,
    );

void main() {
  test('parses integers, fractions and mixed numbers', () {
    expect(parseTyped('12')!.value, Fraction(12));
    expect(parseTyped('−3')!.value, Fraction(-3));
    expect(parseTyped(' 3 / 4 ')!.value, Fraction(3, 4));
    expect(parseTyped('2 1/3')!.value, Fraction(7, 3));
    expect(parseTyped('-2 1/3')!.value, Fraction(-7, 3));
    expect(parseTyped('2 5/3'), isNull);
    expect(parseTyped('3/0'), isNull);
    expect(parseTyped('abc'), isNull);
  });

  test('simplest form: 6/8 is the right value but not accepted', () {
    final question = q(Fraction(3, 4), NumberForm.simplest);
    expect(checkTyped(question, parseTyped('3/4')!).correct, isTrue);
    final r = checkTyped(question, parseTyped('6/8')!);
    expect(r.correct, isFalse);
    expect(r.error, 'unsimplified');
  });

  test('simplest form accepts mixed or improper', () {
    final question = q(Fraction(7, 3), NumberForm.simplest);
    expect(checkTyped(question, parseTyped('7/3')!).correct, isTrue);
    expect(checkTyped(question, parseTyped('2 1/3')!).correct, isTrue);
  });

  test('whole-number answers typed as fractions are not simplest', () {
    final question = q(Fraction(2), NumberForm.simplest);
    expect(checkTyped(question, parseTyped('2')!).correct, isTrue);
    expect(checkTyped(question, parseTyped('4/2')!).correct, isFalse);
  });

  test('mixed and improper forms', () {
    final mixed = q(Fraction(47, 9), NumberForm.mixed);
    expect(checkTyped(mixed, parseTyped('5 2/9')!).correct, isTrue);
    expect(checkTyped(mixed, parseTyped('47/9')!).error, 'not-mixed');
    final improper = q(Fraction(85, 7), NumberForm.improper);
    expect(checkTyped(improper, parseTyped('85/7')!).correct, isTrue);
    expect(checkTyped(improper, parseTyped('12 1/7')!).error, 'not-improper');
  });

  test('a typed wrong answer is tagged with its mistake', () {
    final question = q(Fraction(5, 6), NumberForm.simplest, [ErrorAnswer('add-across', Fraction(2, 5))]);
    expect(checkTyped(question, parseTyped('2/5')!).error, 'add-across');
    expect(checkTyped(question, parseTyped('1/7')!).error, 'other');
  });
}

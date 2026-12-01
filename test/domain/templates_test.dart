import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/answer_check.dart';
import 'package:mathme/domain/fraction.dart';
import 'package:mathme/domain/question.dart';
import 'package:mathme/domain/rng.dart';
import 'package:mathme/domain/templates/registry.dart';

final _markup = RegExp(r'\{(-?)(?:(\d+) )?([\d?]+)/(\d+)\}');

/// What a student would type for the right answer in the asked form.
String typedFor(Question q) {
  final a = q.answer!;
  if (a.isInteger) return '${a.num}';
  if (q.form == NumberForm.mixed) {
    final sign = a.isNegative ? '-' : '';
    final n = a.num.abs();
    return '$sign${n ~/ a.den} ${n % a.den}/${a.den}';
  }
  return '${a.num}/${a.den}';
}

/// Evaluates a one-line prompt like "{3/4} + {1/6} = ?" or "−4 + 18 ÷ (−3)".
/// Returns null when the prompt is not a plain expression.
Fraction? evalPrompt(String prompt) {
  if (prompt.contains('\n') || !prompt.trim().endsWith('= ?')) return null;
  final src = prompt.trim().substring(0, prompt.trim().length - 3);
  final tokens = <Object>[];
  var i = 0;
  while (i < src.length) {
    final ch = src[i];
    if (ch == ' ') {
      i++;
    } else if (ch == '{') {
      final end = src.indexOf('}', i);
      final m = _markup.firstMatch(src.substring(i, end + 1))!;
      final whole = int.parse(m.group(2) ?? '0');
      final f = Fraction(whole * int.parse(m.group(4)!) + int.parse(m.group(3)!), int.parse(m.group(4)!));
      tokens.add(m.group(1) == '-' ? -f : f);
      i = end + 1;
    } else if (RegExp(r'\d').hasMatch(ch)) {
      var j = i;
      bool digitAt(int k) => k < src.length && RegExp(r'\d').hasMatch(src[k]);
      while (digitAt(j) || (j < src.length && src[j] == ',' && digitAt(j + 1))) {
        j++;
      }
      tokens.add(Fraction(int.parse(src.substring(i, j).replaceAll(',', ''))));
      i = j;
    } else {
      tokens.add(ch == '-' ? minus : ch);
      i++;
    }
  }
  var pos = 0;
  late Fraction Function() expr;
  Fraction factor() {
    final t = tokens[pos++];
    if (t is Fraction) return t;
    if (t == minus) return -factor();
    if (t == '(' || t == '[') {
      final v = expr();
      pos++; // closing bracket
      return v;
    }
    if (t == '|') {
      final v = expr();
      pos++;
      return v.abs;
    }
    throw StateError('unexpected $t in "$prompt"');
  }

  Fraction term() {
    var v = factor();
    while (pos < tokens.length && (tokens[pos] == '×' || tokens[pos] == '÷')) {
      final op = tokens[pos++];
      final r = factor();
      v = op == '×' ? v * r : v / r;
    }
    return v;
  }

  expr = () {
    var v = term();
    while (pos < tokens.length && (tokens[pos] == '+' || tokens[pos] == minus)) {
      final op = tokens[pos++];
      final r = term();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  };
  final v = expr();
  if (pos != tokens.length) throw StateError('leftover tokens in "$prompt"');
  return v;
}

void main() {
  for (final t in allTemplates) {
    group(t.id, () {
      for (var level = t.minLevel; level <= t.maxLevel; level++) {
        test('level $level: valid questions', () {
          final prompts = <String>{};
          for (var seed = 0; seed < 300; seed++) {
            for (final mcq in [false, true]) {
              final q = t.generate(Rng.fromString('${t.id}:$level:$seed'), level, skillId: 'test.skill', mcq: mcq);
              final where = '${t.id} L$level seed $seed mcq $mcq: ${q.prompt}';
              prompts.add('${q.prompt}|${(q.choices.map((c) => c.key).toList()..sort()).join(',')}');
              expect(q.templateId, t.id);
              expect(q.level, level);
              expect(q.prompt.trim(), isNotEmpty, reason: where);
              expect(q.explanation.trim(), isNotEmpty, reason: where);
              expect(q.expectedMs, greaterThan(0));
              expect('{'.allMatches(q.prompt).length, '}'.allMatches(q.prompt).length, reason: where);
              if (q.isMcq) {
                final keys = q.choices.map((c) => c.key).toList();
                expect(keys.toSet().length, keys.length, reason: 'duplicate choices: $where $keys');
                expect(keys, contains(q.answerKey), reason: where);
                expect(q.choices.length, inInclusiveRange(2, 4), reason: where);
                expect(q.choices.where((c) => c.error == null).map((c) => c.key), [q.answerKey], reason: where);
              }
              if (q.type == AnswerType.number) {
                expect(q.answer, isNotNull);
                // The right answer, typed in the asked form, is accepted.
                final typed = parseTyped(typedFor(q));
                expect(typed, isNotNull, reason: '${typedFor(q)} $where');
                expect(checkTyped(q, typed!).correct, isTrue, reason: 'typed ${typedFor(q)} rejected: $where');
                // No modelled mistake gives the right value as a different label only by accident.
                for (final e in q.errors) {
                  if (e.label == null) expect(e.value, isNot(q.answer), reason: '${e.kind} equals answer: $where');
                }
                if (q.isMcq) expect(q.answerKey, q.answer!.markup(mixed: q.form == NumberForm.mixed), reason: where);
                // When the prompt is a plain expression, it must evaluate to the answer.
                final v = evalPrompt(q.prompt);
                if (v != null) expect(v, q.answer, reason: 'prompt evaluates to $v: $where');
              }
            }
          }
          expect(prompts.length, greaterThanOrEqualTo(8), reason: '${t.id} L$level makes too few different questions');
        });
      }
    });
  }

  test('the expression checker itself works', () {
    expect(evalPrompt('{3/4} + {1/6} = ?'), Fraction(11, 12));
    expect(evalPrompt('−4 + 18 ÷ (−3) = ?'), Fraction(-10));
    expect(evalPrompt('30 − [12 − (3 + 4)] = ?'), Fraction(25));
    expect(evalPrompt('|−12| + |5| = ?'), Fraction(17));
    expect(evalPrompt('{2 1/3} × 3 = ?'), Fraction(7));
    expect(evalPrompt('4,768 + 2,457 = ?'), Fraction(7225));
    expect(evalPrompt('1,23,456 − 3,456 = ?'), Fraction(120000));
  });
}

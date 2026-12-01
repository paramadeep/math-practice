import '../fraction.dart';
import '../question.dart';
import '../rng.dart';
import 'template.dart';

// Fractions: Samacheer Kalvi Grade 6 Term III, Chapter 1 (sections 1.1-1.7).
// Levels: L1 recall / one step, L2 the procedure, L3 harder cases and
// recognising the right answer, L4 word problems.

const _box = '□';

/// A numerator in 1..d-1 that shares no factor with d.
int _coprimeNum(Rng rng, int d) {
  while (true) {
    final n = rng.range(1, d - 1);
    if (gcd(n, d) == 1) return n;
  }
}

/// Proper fraction in lowest terms with denominator in minDen..maxDen.
Fraction _proper(Rng rng, int minDen, int maxDen) {
  final d = rng.range(minDen, maxDen);
  return Fraction(_coprimeNum(rng, d), d);
}

/// A mixed number w n/d with the fraction part in lowest terms.
Fraction _mixedNum(Rng rng, int minW, int maxW, int minDen, int maxDen) {
  final w = rng.range(minW, maxW);
  final d = rng.range(minDen, maxDen);
  return Fraction.mixed(w, _coprimeNum(rng, d), d);
}

String _m(Fraction f) => f.markup(mixed: true);
String _i(Fraction f) => f.markup();

/// Two denominators for a level: L1 equal, L2 one a multiple of the other,
/// L3+ neither divides the other (LCM needed).
(int, int) _denominators(Rng rng, int level) {
  if (level <= 1) {
    final b = rng.range(3, 12);
    return (b, b);
  }
  if (level == 2) {
    final b = rng.range(2, 6);
    final d = b * rng.range(2, 4);
    return rng.nextBool() ? (b, d) : (d, b);
  }
  while (true) {
    final b = rng.range(2, 12), d = rng.range(2, 12);
    if (b == d || b % d == 0 || d % b == 0 || lcm(b, d) > 60) continue;
    return (b, d);
  }
}

class EquivalentFractions extends Template {
  const EquivalentFractions();
  @override
  String get id => 'frac.equivalent';
  @override
  String get title => 'Equivalent fractions and simplest form';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Find the missing number in two equal fractions',
        2: 'Write a fraction in simplest form',
        3: 'Pick the fraction that is equal to a given one',
        4: 'Word problem: write the fraction in simplest form',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    switch (level) {
      case 1:
        final b = rng.range(2, 6), a = _coprimeNum(rng, b), k = rng.range(2, 4), c = b * k;
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: '{$a/$b} = {?/$c}\nWhat number goes in place of ?',
          answer: Fraction(a * k),
          form: NumberForm.any,
          errors: [
            ErrorAnswer('added-not-multiplied', Fraction(a + c - b)),
            ErrorAnswer('scaled-one-part', Fraction(a)),
          ],
          explanation: 'Multiply top and bottom by $k: {$a/$b} = {${a * k}/$c}',
        );
      case 2:
        final b = rng.range(3, 12), a = _coprimeNum(rng, b);
        var k = rng.range(2, 6);
        while (b * k > 72) {
          k--;
        }
        final n = a * k, d = b * k;
        final p = k % 2 == 0 && k > 2 ? 2 : (k % 3 == 0 && k > 3 ? 3 : 0);
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: 'Write {$n/$d} in simplest form.',
          answer: Fraction(a, b),
          errors: [
            if (p > 0) ErrorAnswer('partly-simplified', Fraction(a, b), label: fractionMarkup(n ~/ p, d ~/ p)),
            ErrorAnswer('flipped', Fraction(b, a)),
            ErrorAnswer('scaled-one-part', Fraction(a, d)),
            ErrorAnswer('unsimplified', Fraction(a, b), label: fractionMarkup(n, d)),
          ],
          explanation: 'The HCF of $n and $d is $k. Divide both by $k: {$n/$d} = {$a/$b}',
        );
      case 3:
        final b = rng.range(3, 9), a = _coprimeNum(rng, b);
        final k = rng.range(2, 5), j = rng.range(1, 4);
        var k2 = rng.range(2, 5);
        if (k2 == k) k2 = k == 5 ? 2 : k + 1;
        final right = fractionMarkup(a * k, b * k);
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
          prompt: 'Which fraction is equal to {$a/$b}?',
          answerKey: right,
          choices: [
            Choice(key: right, label: right),
            Choice(key: fractionMarkup(a + j, b + j), label: fractionMarkup(a + j, b + j), error: 'added-same'),
            Choice(key: fractionMarkup(a * k2, b), label: fractionMarkup(a * k2, b), error: 'scaled-one-part'),
            Choice(key: fractionMarkup(b * k, a * k), label: fractionMarkup(b * k, a * k), error: 'flipped'),
          ],
          explanation: 'Multiply top and bottom by $k: {$a/$b} = $right',
        );
      default:
        final ctx = rng.nextInt(3);
        final dens = switch (ctx) {
          0 => const [6, 8, 10, 12],
          1 => const [20, 24, 30, 36, 40, 48, 60],
          _ => const [24, 30, 32, 36, 40, 45, 48],
        };
        final d = rng.pick(dens);
        int n;
        do {
          n = rng.range(1, d - 1);
        } while (gcd(n, d) == 1);
        final prompt = switch (ctx) {
          0 => 'A pizza is cut into $d equal slices. Ravi ate $n slices. What fraction of the pizza did he eat? Write it in simplest form.',
          1 => 'A story book has $d pages. Meena has read $n pages. What fraction of the book has she read? Write it in simplest form.',
          _ => 'There are $d students in a class. $n of them like kabaddi. What fraction of the class likes kabaddi? Write it in simplest form.',
        };
        final ans = Fraction(n, d);
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: prompt,
          answer: ans,
          errors: [
            ErrorAnswer('unsimplified', ans, label: fractionMarkup(n, d)),
            ErrorAnswer('flipped', Fraction(d, n)),
            ErrorAnswer('remaining', Fraction(d - n, d)),
          ],
          explanation: '$n out of $d is {$n/$d}. The HCF is ${gcd(n, d)}, so {$n/$d} = ${_i(ans)}',
        );
    }
  }
}

class CompareFractions extends Template {
  const CompareFractions();
  @override
  String get id => 'frac.compare';
  @override
  String get title => 'Compare fractions';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Compare fractions with the same top or the same bottom',
        2: 'Compare when one denominator is a multiple of the other',
        3: 'Compare any two fractions (use the LCM)',
        4: 'Word problem: pick the biggest share',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    if (level >= 4) return _biggestShare(rng, level, skillId, ms);
    int a, b, c, d;
    if (level <= 1) {
      if (rng.nextBool()) {
        b = d = rng.range(3, 12);
        a = rng.range(1, b - 1);
        do {
          c = rng.range(1, b - 1);
        } while (c == a);
      } else {
        a = c = rng.range(1, 5);
        b = rng.range(a + 1, 12);
        do {
          d = rng.range(a + 1, 12);
        } while (d == b);
      }
    } else if (level == 2) {
      final (x, y) = _denominators(rng, 2);
      b = x;
      d = y;
      a = _coprimeNum(rng, b);
      if (rng.chance(0.15)) {
        // Equal case.
        c = d > b ? a * (d ~/ b) : 0;
        if (c == 0) {
          // Make the first fraction the scaled one.
          c = _coprimeNum(rng, d);
          a = c * (b ~/ d);
        }
      } else {
        do {
          c = rng.range(1, d - 1);
        } while (Fraction(a, b) == Fraction(c, d));
      }
    } else {
      if (rng.chance(0.15)) {
        final q = rng.range(2, 4), p = _coprimeNum(rng, q);
        final swap = rng.nextBool();
        a = p * (swap ? 3 : 2);
        b = q * (swap ? 3 : 2);
        c = p * (swap ? 2 : 3);
        d = q * (swap ? 2 : 3);
      } else {
        final (x, y) = _denominators(rng, 3);
        b = x;
        d = y;
        a = rng.range(1, b - 1);
        do {
          c = rng.range(1, d - 1);
        } while (Fraction(a, b) == Fraction(c, d));
      }
    }
    final x = Fraction(a, b), y = Fraction(c, d);
    final answer = signFromCompare(x.compareTo(y));
    final errorFor = <String, String>{};
    void blame(String sign, String kind) {
      if (sign != answer) errorFor.putIfAbsent(sign, () => kind);
    }

    blame(signFromCompare(b.compareTo(d)), 'compared-denominators');
    blame(signFromCompare(a.compareTo(c)), 'compared-numerators');
    blame(signFromCompare(y.compareTo(x)), 'reversed');
    final l = lcm(b, d);
    final why = b == d
        ? 'Same denominator, so compare the numerators: $a and $c.'
        : (a == c
            ? 'Same numerator: the bigger denominator gives smaller pieces.'
            : 'Make the denominators equal ($l): {$a/$b} = {${a * (l ~/ b)}/$l} and {$c/$d} = {${c * (l ~/ d)}/$l}.');
    return choiceQuestion(
      templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
      prompt: 'Which sign goes in the box?\n{$a/$b}  $_box  {$c/$d}',
      answerKey: answer,
      choices: signChoices(answer, errorFor),
      shuffle: false,
      explanation: '$why So {$a/$b} $answer {$c/$d}.',
    );
  }

  Question _biggestShare(Rng rng, int level, String skillId, int ms) {
    const dens = [2, 3, 4, 5, 6, 8, 10, 12];
    while (true) {
      final fs = <(int, int)>[];
      final seen = <Fraction>{};
      final usedDen = <int>{};
      while (fs.length < 4) {
        final d = rng.pick(dens);
        if (!usedDen.add(d)) continue;
        final n = _coprimeNum(rng, d);
        if (!seen.add(Fraction(n, d))) continue;
        fs.add((n, d));
      }
      final values = [for (final f in fs) Fraction(f.$1, f.$2)];
      final maxV = values.reduce((p, q) => p > q ? p : q);
      if (values.where((v) => v == maxV).length != 1) continue;
      final iMax = values.indexOf(maxV);
      var iDen = 0, iNum = 0;
      for (var i = 1; i < 4; i++) {
        if (fs[i].$2 > fs[iDen].$2) iDen = i;
        if (fs[i].$1 > fs[iNum].$1) iNum = i;
      }
      if (iDen == iMax || iNum == iMax) continue;
      String label((int, int) f) => '{${f.$1}/${f.$2}} of ₹120';
      final choices = <Choice>[];
      for (var i = 0; i < 4; i++) {
        choices.add(Choice(
          key: label(fs[i]),
          label: label(fs[i]),
          error: i == iMax ? null : (i == iDen ? 'compared-denominators' : (i == iNum ? 'compared-numerators' : 'other')),
        ));
      }
      final amounts = [for (final f in fs) '{${f.$1}/${f.$2}} of ₹120 = ₹${120 * f.$1 ~/ f.$2}'].join(', ');
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
        prompt: 'Pugazh can choose his pocket money. Which choice gives him the most money?',
        answerKey: label(fs[iMax]),
        choices: choices,
        explanation: '$amounts. The biggest fraction gives the most money.',
      );
    }
  }
}

class AddSubFractions extends Template {
  const AddSubFractions();
  @override
  String get id => 'frac.add-sub';
  @override
  String get title => 'Add and subtract fractions';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Add or subtract fractions with the same denominator',
        2: 'One denominator is a multiple of the other',
        3: 'Unlike denominators (use the LCM), answer in simplest form',
        4: 'Word problems',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    var (b, d) = _denominators(rng, level >= 4 ? 3 : level);
    var a = _coprimeNum(rng, b), c = _coprimeNum(rng, d);
    if (b == d) {
      a = rng.range(1, b - 1);
      do {
        c = rng.range(1, b - 1);
      } while (c == a);
    }
    final add = rng.nextBool();
    var x = Fraction(a, b), y = Fraction(c, d);
    if (!add && x < y) {
      (a, b, c, d) = (c, d, a, b);
      final t = x;
      x = y;
      y = t;
    }
    if (!add && x == y) return generate(rng, level, skillId: skillId, mcq: mcq);
    final answer = add ? x + y : x - y;
    final op = add ? '+' : minus;
    final l = lcm(b, d);
    final a2 = a * (l ~/ b), c2 = c * (l ~/ d);
    final raw = add ? a2 + c2 : a2 - c2;
    final errors = <ErrorAnswer>[
      if (add) ErrorAnswer('add-across', Fraction(a + c, b + d)),
      if (!add && b != d && a - c > 0) ErrorAnswer('add-across', Fraction(a - c, (b - d).abs())),
      if (b != d && (add ? a + c : a - c) > 0) ErrorAnswer('forgot-to-scale', Fraction(add ? a + c : a - c, l)),
      if (gcd(raw, l) != 1) ErrorAnswer('unsimplified', answer, label: fractionMarkup(raw, l)),
      if (add || x - y != y - x) ErrorAnswer('wrong-operation', add ? x - y : x + y),
    ];
    String prompt;
    if (level >= 4) {
      final xs = _i(x), ys = _i(y);
      prompt = add
          ? rng.pick([
              'Gowri bought $xs kg of brinjal and $ys kg of onions. What is the total weight? Write it in simplest form.',
              'Arun walked $xs km in the morning and $ys km in the evening. How far did he walk in all? Write it in simplest form.',
            ])
          : rng.pick([
              'A jug had $xs litre of milk. $ys litre was used for tea. How much milk is left? Write it in simplest form.',
              'A ribbon is $xs m long. Kala cuts off $ys m. How long is the rest? Write it in simplest form.',
            ]);
    } else {
      prompt = '{$a/$b} $op {$c/$d} = ?';
    }
    final steps = b == d
        ? '{$a/$b} $op {$c/$d} = {$raw/$l}'
        : 'LCM of $b and $d is $l. {$a/$b} = {$a2/$l}, {$c/$d} = {$c2/$l}. {$a2/$l} $op {$c2/$l} = {$raw/$l}';
    final simplified = gcd(raw, l) == 1 ? '' : ' = ${_i(answer)}';
    final mixedNote = answer.isImproperNonInteger ? ' = ${_m(answer)}' : '';
    return numberQuestion(
      templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
      prompt: prompt,
      answer: answer,
      errors: errors,
      explanation: '$steps$simplified$mixedNote',
    );
  }
}

class ImproperMixed extends Template {
  const ImproperMixed();
  @override
  String get id => 'frac.improper-mixed';
  @override
  String get title => 'Improper and mixed fractions';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Convert small improper and mixed fractions',
        2: 'Convert with bigger numbers',
        3: 'Pick the mixed (or improper) fraction that is equal',
        4: 'Word problem: write the answer as a mixed fraction',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    final small = level <= 1;
    final dMax = small ? 5 : 12, wMax = small ? 3 : 12;
    if (level == 3) return _pickEqual(rng, level, skillId, ms);
    if (level >= 4) {
      final d = rng.pick(const [4, 6, 8]);
      int n;
      do {
        n = rng.range(d + 1, 4 * d - 1);
      } while (n % d == 0);
      final ans = Fraction(n, d);
      final q = n ~/ d, r = n % d;
      return numberQuestion(
        templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
        prompt: rng.pick([
          'A pizza is cut into $d equal slices. A family ate $n slices. How many pizzas did they eat? Write it as a mixed fraction.',
          'Each chapati is cut into $d equal pieces. The children ate $n pieces. How many chapatis is that? Write it as a mixed fraction.',
        ]),
        answer: ans,
        form: NumberForm.mixed,
        errors: [
          ErrorAnswer('whole-off', Fraction.mixed(q + 1, r, d)),
          if (r < q && q > 1) ErrorAnswer('swapped-whole', Fraction.mixed(d, r, q)),
          ErrorAnswer('flipped', Fraction(d, n)),
        ],
        explanation: '$n ÷ $d = $q remainder $r, so {$n/$d} = ${mixedMarkup(q, r, d)}${gcd(r, d) == 1 ? '' : ' = ${_m(ans)}'}',
      );
    }
    final d = rng.range(2, dMax), r = _coprimeNum(rng, d), q = rng.range(small ? 1 : 2, wMax);
    final n = q * d + r;
    if (rng.nextBool()) {
      // Improper -> mixed.
      return numberQuestion(
        templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
        prompt: 'Write {$n/$d} as a mixed fraction.',
        answer: Fraction(n, d),
        form: NumberForm.mixed,
        errors: [
          ErrorAnswer('whole-off', Fraction.mixed(q + 1, r, d)),
          if (q > 1) ErrorAnswer('whole-off', Fraction.mixed(q - 1, r, d)),
          if (r < q && q > 1) ErrorAnswer('swapped-whole', Fraction.mixed(d, r, q)),
        ],
        explanation: '$n ÷ $d = $q remainder $r, so {$n/$d} = ${mixedMarkup(q, r, d)}',
      );
    }
    // Mixed -> improper.
    return numberQuestion(
      templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
      prompt: 'Write ${mixedMarkup(q, r, d)} as an improper fraction.',
      answer: Fraction(n, d),
      form: NumberForm.improper,
      errors: [
        ErrorAnswer('added-whole', Fraction(q + r, d)),
        ErrorAnswer('whole-off', Fraction((q + 1) * d + r, d)),
        ErrorAnswer('other', Fraction(q * r + d, d)),
      ],
      explanation: '$q × $d + $r = $n, so ${mixedMarkup(q, r, d)} = {$n/$d}',
    );
  }

  Question _pickEqual(Rng rng, int level, String skillId, int ms) {
    while (true) {
      final d = rng.range(3, 9), r = _coprimeNum(rng, d), q = rng.range(2, 6);
      final n = q * d + r;
      final value = Fraction(n, d);
      if (rng.nextBool()) {
        final right = mixedMarkup(q, r, d);
        final options = <Choice>[Choice(key: right, label: right)];
        void add(String kind, int w, int num, int den) {
          if (num <= 0 || den <= 1 || num >= den || w <= 0) return;
          final f = Fraction.mixed(w, num, den);
          final l = mixedMarkup(w, num, den);
          if (f == value || options.any((c) => c.key == l)) return;
          options.add(Choice(key: l, label: l, error: kind));
        }

        add('swapped-whole', d, r, q);
        add('whole-off', q + 1, r, d);
        add('whole-off', q - 1, r, d);
        add('other', r, q, d);
        add('other', q, r, d + 1);
        if (options.length < 4) continue;
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
          prompt: 'Which mixed fraction is equal to {$n/$d}?',
          answerKey: right,
          choices: options.take(4).toList(),
          explanation: '$n ÷ $d = $q remainder $r, so {$n/$d} = $right',
        );
      }
      final right = fractionMarkup(n, d);
      final options = <Choice>[Choice(key: right, label: right)];
      void add(String kind, int num) {
        final l = fractionMarkup(num, d);
        if (num <= 0 || Fraction(num, d) == value || options.any((c) => c.key == l)) return;
        options.add(Choice(key: l, label: l, error: kind));
      }

      add('added-whole', q + r);
      add('other', q * r + d);
      add('whole-off', (q + 1) * d + r);
      add('whole-off', (q - 1) * d + r);
      if (options.length < 4) continue;
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
        prompt: 'Which improper fraction is equal to ${mixedMarkup(q, r, d)}?',
        answerKey: right,
        choices: options.take(4).toList(),
        explanation: '$q × $d + $r = $n, so ${mixedMarkup(q, r, d)} = $right',
      );
    }
  }
}

class AddSubMixed extends Template {
  const AddSubMixed();
  @override
  String get id => 'frac.add-sub-mixed';
  @override
  String get title => 'Add and subtract mixed fractions';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Same denominators, no carrying or borrowing',
        2: 'Related denominators, no carrying or borrowing',
        3: 'Carrying or borrowing across the whole number',
        4: 'Word problems',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    final add = rng.nextBool();
    while (true) {
      final (b, d) = _denominators(rng, level >= 4 ? 3 : level);
      final w1 = rng.range(2, 6), w2 = rng.range(1, w1 - 1);
      final p = b == d ? Fraction(rng.range(1, b - 1), b) : Fraction(_coprimeNum(rng, b), b);
      final s = b == d ? Fraction(rng.range(1, d - 1), d) : Fraction(_coprimeNum(rng, d), d);
      if (p.den != b || s.den != d) continue; // keep the parts in lowest terms as written
      final regroup = add ? p + s >= Fraction.one : p < s;
      final wantRegroup = level >= 3;
      if (level <= 2 && regroup) continue;
      if (level == 3 && !regroup) continue;
      if (!add && p == s) continue;
      if (wantRegroup && level >= 4 && !regroup && rng.nextBool()) continue;
      final x = Fraction(w1) + p, y = Fraction(w2) + s;
      final answer = add ? x + y : x - y;
      final op = add ? '+' : minus;
      final xs = mixedMarkup(w1, p.num, b), ys = mixedMarkup(w2, s.num, d);
      final errors = <ErrorAnswer>[
        if (!add && p < s) ErrorAnswer('no-borrow', Fraction(w1 - w2) + (s - p)),
        if (add) ErrorAnswer('add-across', Fraction(w1 + w2) + Fraction(p.num + s.num, b + d)),
        if (add && regroup) ErrorAnswer('whole-off', answer - Fraction.one),
        ErrorAnswer('wrong-operation', add ? x - y : x + y),
      ];
      final prompt = level >= 4
          ? (add
              ? rng.pick([
                  'Gowri bought $xs kg of tomatoes and $ys kg of onions. What is the total weight?',
                  'Sankari bought $xs m of cloth for a skirt and $ys m for a blouse. How much cloth did she buy?',
                ])
              : rng.pick([
                  'An oil tin had $xs litres of oil. $ys litres were used. How much oil is left?',
                  'Home is $xs km away. Kumar has walked $ys km. How far does he still have to walk?',
                ]))
          : '$xs $op $ys = ?';
      return numberQuestion(
        templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
        prompt: prompt,
        answer: answer,
        errors: errors,
        explanation: 'As improper fractions: ${_i(x)} $op ${_i(y)} = ${_i(answer)}${answer.isImproperNonInteger ? ' = ${_m(answer)}' : ''}',
      );
    }
  }
}

class MultiplyFractions extends Template {
  const MultiplyFractions();
  @override
  String get id => 'frac.multiply';
  @override
  String get title => 'Multiply fractions';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'A whole number times a fraction',
        2: 'A fraction times a fraction, answer in simplest form',
        3: 'Mixed fractions times mixed fractions',
        4: 'Word problems',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    switch (level) {
      case 1:
        final n = rng.range(2, 9);
        final f = _proper(rng, 2, 9);
        final first = rng.nextBool();
        final ans = Fraction(n) * f;
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: first ? '$n × ${_i(f)} = ?' : '${_i(f)} × $n = ?',
          answer: ans,
          errors: [
            ErrorAnswer('scaled-one-part', f, label: fractionMarkup(n * f.num, n * f.den)),
            ErrorAnswer('wrong-operation', Fraction(n) + f),
            ErrorAnswer('scaled-one-part', Fraction(f.num, n * f.den)),
          ],
          explanation: '$n × ${_i(f)} = {${n * f.num}/${f.den}}${ans.den == f.den ? '' : ' = ${_i(ans)}'}${ans.isImproperNonInteger ? ' = ${_m(ans)}' : ''}',
        );
      case 2:
        final x = _proper(rng, 2, 10), y = _proper(rng, 2, 10);
        final ans = x * y;
        final rawN = x.num * y.num, rawD = x.den * y.den;
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: '${_i(x)} × ${_i(y)} = ?',
          answer: ans,
          errors: [
            ErrorAnswer('cross-multiplied', Fraction(x.num * y.den, x.den * y.num)),
            ErrorAnswer('wrong-operation', x + y),
            if (gcd(rawN, rawD) != 1) ErrorAnswer('unsimplified', ans, label: fractionMarkup(rawN, rawD)),
          ],
          explanation: 'Top × top and bottom × bottom: {$rawN/$rawD}${gcd(rawN, rawD) == 1 ? '' : ' = ${_i(ans)}'}',
        );
      default:
        final x = _mixedNum(rng, 1, level >= 4 ? 6 : 4, 2, 6);
        final cloth = level >= 4 && rng.nextBool();
        // Cloth price is a multiple of 60, so the cost is whole rupees.
        final y = cloth ? Fraction(60 * rng.range(1, 4)) : _mixedNum(rng, 1, 4, 2, 6);
        final answer = x * y;
        final partsSeparately = Fraction(x.whole * y.whole) + (x - Fraction(x.whole)) * (y - Fraction(y.whole));
        final prompt = level >= 4
            ? (cloth
                ? 'One metre of cloth costs ₹${y.num}. What is the cost of ${_m(x)} m? (Answer in ₹)'
                : rng.pick([
                    'Nilavan walks ${_m(x)} km in an hour. How far does he walk in ${_m(y)} hours?',
                    'Mangai bought ${_m(x)} kg of apples. Kalai bought ${_m(y)} times as much. How many kg did Kalai buy?',
                  ]))
            : '${_m(x)} × ${_m(y)} = ?';
        final yy = y;
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: prompt,
          answer: answer,
          errors: [
            if (!cloth) ErrorAnswer('parts-separately', partsSeparately),
            ErrorAnswer('cross-multiplied', Fraction(x.num * yy.den, x.den * yy.num)),
            ErrorAnswer('wrong-operation', x + yy),
          ],
          explanation: 'As improper fractions: ${_i(x)} × ${_i(yy)} = ${_i(answer)}${answer.isImproperNonInteger ? ' = ${_m(answer)}' : ''}',
        );
    }
  }
}

class DivideFractions extends Template {
  const DivideFractions();
  @override
  String get id => 'frac.divide';
  @override
  String get title => 'Divide fractions';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Find the reciprocal',
        2: 'Divide a fraction by a whole number, or a whole number by a fraction',
        3: 'Divide fractions and mixed fractions',
        4: 'Word problems: how many pieces?',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    switch (level) {
      case 1:
        Fraction f;
        if (rng.chance(0.25)) {
          f = Fraction(rng.range(2, 12));
        } else {
          int a, b;
          do {
            a = rng.range(1, 12);
            b = rng.range(2, 12);
          } while (gcd(a, b) != 1 || a == b);
          f = Fraction(a, b);
        }
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: 'What is the reciprocal of ${_i(f)}?',
          answer: f.reciprocal,
          errors: [
            ErrorAnswer('not-reciprocal', f),
            ErrorAnswer('not-reciprocal', -f),
          ],
          explanation: 'Swap top and bottom: the reciprocal of ${_i(f)} is ${_i(f.reciprocal)}, because ${_i(f)} × ${_i(f.reciprocal)} = 1',
        );
      case 2:
        final f = _proper(rng, 2, 9), n = rng.range(2, 9);
        final wholeFirst = rng.nextBool();
        final ans = wholeFirst ? Fraction(n) / f : f / Fraction(n);
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: wholeFirst ? '$n ÷ ${_i(f)} = ?' : '${_i(f)} ÷ $n = ?',
          answer: ans,
          errors: [
            ErrorAnswer('no-flip', Fraction(n) * f),
            ErrorAnswer('flipped-wrong-one', wholeFirst ? f / Fraction(n) : Fraction(n) / f),
          ],
          explanation: wholeFirst
              ? '$n ÷ ${_i(f)} = $n × ${_i(f.reciprocal)} = ${_i(ans)}'
              : '${_i(f)} ÷ $n = ${_i(f)} × {1/$n} = ${_i(ans)}',
        );
      case 3:
        final x = rng.nextBool() ? _mixedNum(rng, 1, 5, 2, 6) : _proper(rng, 2, 9);
        final y = rng.nextBool() ? _mixedNum(rng, 1, 3, 2, 6) : _proper(rng, 2, 9);
        final ans = x / y;
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: '${_m(x)} ÷ ${_m(y)} = ?',
          answer: ans,
          errors: [
            ErrorAnswer('no-flip', x * y),
            ErrorAnswer('flipped-wrong-one', y / x),
          ],
          explanation: '${_i(x)} ÷ ${_i(y)} = ${_i(x)} × ${_i(y.reciprocal)} = ${_i(ans)}${ans.isImproperNonInteger ? ' = ${_m(ans)}' : ''}',
        );
      default:
        final piece = rng.nextBool() ? _mixedNum(rng, 1, 3, 2, 4) : Fraction(1, rng.pick(const [2, 3, 4]));
        final k = rng.range(3, 9);
        final total = piece * Fraction(k);
        final ts = _m(total), ps = _m(piece);
        return numberQuestion(
          templateId: id, skillId: skillId, level: level, mcq: mcq, rng: rng, expectedMs: ms,
          prompt: rng.pick([
            'Ravi has a curtain $ts m long. He cuts it into pieces $ps m long. How many pieces does he get?',
            '$ts kg of rice is packed into bags of $ps kg each. How many bags are filled?',
            'A staircase is $ts m long. Each step is $ps m. How many steps are there?',
          ]),
          answer: Fraction(k),
          errors: [
            ErrorAnswer('no-flip', total * piece),
            ErrorAnswer('flipped-wrong-one', piece / total),
          ],
          explanation: '$ts ÷ $ps = ${_i(total)} × ${_i(piece.reciprocal)} = $k',
        );
    }
  }
}

/// A fraction of a number: Samacheer Grade 4 Terms II-III ("Fraction": half,
/// quarter, three-fourths; the fractional part of a collection) and
/// Grade 5. Whole-number answers only.
class FractionOf extends Template {
  const FractionOf();
  @override
  String get id => 'frac.of-amount';
  @override
  String get title => 'Fraction of a number';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Half or a quarter of a number',
        2: 'One part of a group, like 1/3 of 24',
        3: 'Several parts, like 3/4 of 20',
        4: 'Word problems',
      };

  Question _q(Rng rng, int level, String skillId, bool mcq, String prompt, int ans, List<ErrorAnswer> errors, String why, int ms) =>
      numberQuestion(
        templateId: id,
        skillId: skillId,
        level: level,
        prompt: prompt,
        answer: Fraction(ans),
        errors: errors,
        explanation: why,
        expectedMs: ms,
        mcq: mcq,
        rng: rng,
        form: NumberForm.any,
      );

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    if (level == 1) {
      final half = rng.nextBool();
      final k = half ? 2 : 4;
      final n = k * rng.range(2, 12);
      final ans = n ~/ k;
      return _q(rng, level, skillId, mcq, 'What is ${half ? 'half' : 'a quarter'} of $n?', ans, [
        ErrorAnswer('wrong-fraction', Fraction(half ? n ~/ 4 : n ~/ 2)),
        ErrorAnswer('multiplied', Fraction(n * k)),
      ], '${half ? 'Half' : 'A quarter'} means $k equal parts: $n ÷ $k = $ans.', 6000);
    }
    final k = rng.range(level == 2 ? 2 : 3, 10);
    final m = rng.range(2, 10);
    final n = k * m;
    final a = level == 2 ? 1 : rng.range(2, k - 1);
    final ans = a * m;
    final part = fractionMarkup(a, k);
    final errors = [
      if (a > 1) ErrorAnswer('unit-part-only', Fraction(m)),
      ErrorAnswer('multiplied', Fraction(a == 1 ? n * k : n * a)),
      ErrorAnswer('remaining', Fraction(n - ans)),
      if (a > 1 && n % a == 0) ErrorAnswer('used-numerator', Fraction(n ~/ a)),
    ];
    final why = '$n ÷ $k = $m in each part${a > 1 ? '; $a parts make $a × $m = $ans' : ''}.';
    if (level < 4) return _q(rng, level, skillId, mcq, 'What is $part of $n?', ans, errors, why, level == 2 ? 10000 : 15000);
    final (things, how) = rng.pick(const [('mangoes', 'are ripe'), ('students', 'walk to school'), ('pages', 'have pictures'), ('marbles', 'are blue')]);
    return _q(rng, level, skillId, mcq, 'There are $n $things. $part of them $how. How many $things $how?', ans, errors, why, 30000);
  }
}

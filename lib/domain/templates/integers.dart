import '../fraction.dart';
import '../question.dart';
import '../rng.dart';
import 'template.dart';

// Integers. Samacheer Kalvi Grade 6 Term III Chapter 2 (represent, number
// line, opposite, successor/predecessor, compare, order) and NIOS OBE
// Level C Lesson 2 (absolute value, the four operations, grouping symbols).

const _box = '□';
String _n(int v) => showInt(v);
String _o(int v) => showOperand(v);

Question _intQ(Template t, Rng rng, int level, String skillId, bool mcq, String prompt, int answer, List<ErrorAnswer> errors, String explanation) =>
    numberQuestion(
      templateId: t.id,
      skillId: skillId,
      level: level,
      prompt: prompt,
      answer: Fraction(answer),
      errors: errors,
      explanation: explanation,
      expectedMs: expectedMsFor(level),
      mcq: mcq,
      rng: rng,
      form: NumberForm.any,
    );

ErrorAnswer _e(String kind, int v) => ErrorAnswer(kind, Fraction(v));

class RepresentIntegers extends Template {
  const RepresentIntegers();
  @override
  String get id => 'int.represent';
  @override
  String get title => 'Integers in daily life';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Write the integer for a situation (below ground, loss, ...)',
        2: 'Use the opposite situation (east is +, so west is ...)',
        3: 'Pick the situation that an integer stands for',
        4: 'Two-step situations (temperature falls, diver goes deeper)',
      };

  static const _situations = <(String, int)>[
    ('{x} m below ground level', -1),
    ('{x} m above sea level', 1),
    ('a loss of ₹{x}', -1),
    ('a profit of ₹{x}', 1),
    ('{x} °C below zero', -1),
    ('{x} °C above zero', 1),
    ('a depth of {x} feet in a swimming pool', -1),
    ('{x} floors above the ground floor', 1),
    ('a withdrawal of ₹{x} from a bank', -1),
    ('a deposit of ₹{x} in a bank', 1),
  ];

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    switch (level) {
      case 1:
        final s = rng.pick(_situations);
        final x = rng.range(2, 500);
        final v = s.$2 * x;
        return _intQ(this, rng, level, skillId, mcq, 'Write the integer for: ${s.$1.replaceAll('{x}', '$x')}.', v,
            [_e('sign', -v)], '${s.$2 < 0 ? 'Below, loss, withdrawal: negative' : 'Above, profit, deposit: positive'}, so ${_n(v)}');
      case 2:
        final pairs = const [('{x} km east', '{y} km west'), ('a profit of ₹{x}', 'a loss of ₹{y}'), ('{x} m above sea level', '{y} m below sea level'), ('{x} steps forward', '{y} steps backward')];
        final p = rng.pick(pairs);
        final x = rng.range(5, 90), y = rng.range(5, 90);
        return _intQ(this, rng, level, skillId, mcq,
            'If ${p.$1.replaceAll('{x}', '$x')} is written as +$x, what integer stands for ${p.$2.replaceAll('{y}', '$y')}?', -y,
            [_e('sign', y), _e('other', -x)], 'The opposite direction gets the opposite sign: ${_n(-y)}');
      case 3:
        final x = rng.range(2, 20);
        final neg = rng.nextBool();
        final v = neg ? -x : x;
        final right = neg ? '$x floors below the ground floor' : 'a gain of $x marks';
        final wrongs = neg
            ? ['$x °C above zero', 'a profit of ₹$x', '$x steps forward']
            : ['a loss of $x marks', '$x m below sea level', '$x steps backward'];
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: expectedMsFor(level),
          prompt: 'Which situation does the integer ${_n(v)} stand for?',
          answerKey: right,
          choices: [Choice(key: right, label: right), for (final w in wrongs) Choice(key: w, label: w, error: 'sign')],
          explanation: '${_n(v)} is ${neg ? 'negative: below, loss, backward' : 'positive: above, gain, forward'}.',
        );
      default:
        if (rng.nextBool()) {
          final t = rng.range(2, 12), fall = rng.range(t + 1, t + 15);
          final ans = t - fall;
          return _intQ(this, rng, level, skillId, mcq,
              'The temperature in the morning was $t °C. By night it fell by $fall °C. What was the temperature at night (in °C)?', ans,
              [_e('sign', -ans), _e('wrong-operation', t + fall)], '$t $minus $fall = ${_n(ans)}, so ${_n(ans)} °C');
        }
        final d1 = rng.range(2, 15), d2 = rng.range(2, 15);
        return _intQ(this, rng, level, skillId, mcq,
            'A diver is $d1 m below the water surface. She dives $d2 m deeper. Write her position as an integer (in m).', -(d1 + d2),
            [_e('sign', d1 + d2), _e('wrong-operation', -(d1 - d2).abs())], 'Below the surface is negative: ${_n(-d1)} $minus $d2 = ${_n(-(d1 + d2))}');
    }
  }
}

class NumberLine extends Template {
  const NumberLine();
  @override
  String get id => 'int.number-line';
  @override
  String get title => 'Integers on the number line';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'One unit to the right or left of an integer',
        2: 'Several units to the right or left',
        3: 'Find the integers at a given distance',
        4: 'Follow a route of moves on the number line',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    switch (level) {
      case 1:
      case 2:
        final start = rng.range(-12, 12);
        final steps = level == 1 ? 1 : rng.range(2, 9);
        final right = rng.nextBool();
        final ans = right ? start + steps : start - steps;
        final unit = steps == 1 ? 'unit' : 'units';
        return _intQ(this, rng, level, skillId, mcq, 'Which integer is $steps $unit to the ${right ? 'right' : 'left'} of ${_n(start)}?', ans,
            [_e('wrong-direction', right ? start - steps : start + steps), if (ans != 0) _e('sign', -ans)],
            'Moving ${right ? 'right adds' : 'left takes away'} $steps: ${_n(start)} ${right ? '+' : minus} $steps = ${_n(ans)}');
      case 3:
        final c = rng.range(-9, 9), k = rng.range(2, 9);
        String pair(int a, int b) => '${_n(a)} and ${_n(b)}';
        final right = pair(c - k, c + k);
        final options = <Choice>[Choice(key: right, label: right)];
        void add(String kind, int a, int b) {
          final l = pair(a, b);
          if (l == right || pair(b, a) == right || options.any((o) => o.key == l)) return;
          options.add(Choice(key: l, label: l, error: kind));
        }

        add('from-zero', -k, k);
        add('sign', -(c - k), -(c + k));
        add('wrong-direction', c - k + 1, c + k - 1);
        add('other', c - 2 * k, c + 2 * k);
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: expectedMsFor(level),
          prompt: 'Which two integers are $k units away from ${_n(c)}?',
          answerKey: right,
          choices: options.take(4).toList(),
          explanation: '${_n(c)} $minus $k = ${_n(c - k)} and ${_n(c)} + $k = ${_n(c + k)}',
        );
      default:
        final m1 = rng.range(1, 5), m2 = rng.range(1, 4), m3 = rng.range(2, 6);
        final library = -m1, post = library + m2, station = post - m3;
        return _intQ(this, rng, level, skillId, mcq,
            'Home is at 0. The library is $m1 units to the left of home. The post office is $m2 units to the right of the library. The railway station is $m3 units to the left of the post office. Which integer marks the railway station?',
            station,
            [_e('wrong-direction', m1 + m2 - m3), _e('wrong-direction', library - m2 - m3), if (station != 0) _e('sign', -station)],
            'Library ${_n(library)}, post office ${_n(library)} + $m2 = ${_n(post)}, railway station ${_n(post)} $minus $m3 = ${_n(station)}');
    }
  }
}

class OppositeIntegers extends Template {
  const OppositeIntegers();
  @override
  String get id => 'int.opposite';
  @override
  String get title => 'Opposite of a number';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 3;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Write the opposite of an integer',
        2: 'Opposite of a point described on the number line',
        3: 'Pick the true statement about opposites',
      };

  static const _true = ['The opposite of 0 is 0.', 'An integer and its opposite are the same distance from 0.', 'The opposite of a negative integer is positive.'];
  static const _false = [
    ('{a} and {b} are the same distance from 1.', 'from-zero'),
    ('The opposite of a negative integer is negative.', 'same'),
    ('Every integer is greater than its opposite.', 'other'),
    ('The opposite of {b} is {b}.', 'same'),
  ];

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    switch (level) {
      case 1:
        final v = rng.chance(0.1) ? 0 : (rng.nextBool() ? -1 : 1) * rng.range(1, 999);
        return _intQ(this, rng, level, skillId, mcq, 'What is the opposite of ${_n(v)}?', -v, [if (v != 0) _e('same', v)],
            v == 0 ? '0 is its own opposite.' : 'Change the sign: the opposite of ${_n(v)} is ${_n(-v)}');
      case 2:
        final k = rng.range(2, 40);
        final left = rng.nextBool();
        final point = left ? -k : k;
        return _intQ(this, rng, level, skillId, mcq, 'What is the opposite of the integer that is $k units to the ${left ? 'left' : 'right'} of 0?', -point,
            [_e('same', point)], 'That integer is ${_n(point)}; its opposite is ${_n(-point)}');
      default:
        final a = rng.range(2, 20);
        final right = rng.pick(_true);
        final falses = [..._false];
        rng.shuffle(falses);
        final choices = <Choice>[Choice(key: right, label: right)];
        for (final f in falses.take(3)) {
          final l = f.$1.replaceAll('{a}', _n(-a)).replaceAll('{b}', '$a');
          choices.add(Choice(key: l, label: l, error: f.$2));
        }
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: expectedMsFor(level),
          prompt: 'Which statement is true?',
          answerKey: right,
          choices: choices,
          explanation: right,
        );
    }
  }
}

class SuccessorPredecessor extends Template {
  const SuccessorPredecessor();
  @override
  String get id => 'int.succ-pred';
  @override
  String get title => 'Predecessor and successor';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 3;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Successor or predecessor of a small integer',
        2: 'Successor or predecessor of a large negative integer',
        3: 'Two steps, or pick the right one',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final succ = rng.nextBool();
    final word = succ ? 'successor' : 'predecessor';
    switch (level) {
      case 1:
      case 2:
        final v = level == 1 ? rng.range(-10, 10) : -rng.range(10, 1000);
        final ans = succ ? v + 1 : v - 1;
        return _intQ(this, rng, level, skillId, mcq, 'What is the $word of ${_n(v)}?', ans,
            [_e('wrong-direction', succ ? v - 1 : v + 1), if (ans != 0) _e('sign', -ans)],
            'The $word is one ${succ ? 'more' : 'less'}: ${_n(v)} ${succ ? '+' : minus} 1 = ${_n(ans)}');
      default:
        final v = -rng.range(2, 60);
        if (rng.nextBool()) {
          final ans = succ ? v + 2 : v - 2;
          return _intQ(this, rng, level, skillId, mcq, 'What is the $word of the $word of ${_n(v)}?', ans,
              [_e('wrong-direction', succ ? v - 2 : v + 2), _e('other', v)], 'Two steps ${succ ? 'up' : 'down'}: ${_n(ans)}');
        }
        final ans = succ ? v + 1 : v - 1;
        final right = _n(ans);
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: expectedMsFor(level),
          prompt: 'Which integer is the $word of ${_n(v)}?',
          answerKey: right,
          choices: [
            Choice(key: right, label: right),
            Choice(key: _n(succ ? v - 1 : v + 1), label: _n(succ ? v - 1 : v + 1), error: 'wrong-direction'),
            Choice(key: _n(-ans), label: _n(-ans), error: 'sign'),
            Choice(key: _n(-(succ ? v - 1 : v + 1)), label: _n(-(succ ? v - 1 : v + 1)), error: 'sign'),
          ],
          explanation: 'The $word is one ${succ ? 'more' : 'less'}: ${_n(ans)}',
        );
    }
  }
}

class CompareIntegers extends Template {
  const CompareIntegers();
  @override
  String get id => 'int.compare';
  @override
  String get title => 'Compare integers';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Compare a positive and a negative integer',
        2: 'Compare two negative integers',
        3: 'Pick the greatest or the least of four integers',
        4: 'Word problem: which is colder?',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    if (level <= 2) {
      int a, b;
      if (level == 1) {
        a = -rng.range(1, 99);
        b = rng.range(0, 99);
        if (rng.nextBool()) (a, b) = (b, a);
      } else {
        a = -rng.range(1, 999);
        b = rng.chance(0.1) ? a : -rng.range(1, 999);
      }
      final answer = signFromCompare(a.compareTo(b));
      final errorFor = <String, String>{};
      final bySize = signFromCompare(a.abs().compareTo(b.abs()));
      if (bySize != answer) errorFor[bySize] = 'compared-sizes';
      final rev = signFromCompare(b.compareTo(a));
      if (rev != answer) errorFor.putIfAbsent(rev, () => 'reversed');
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
        prompt: 'Which sign goes in the box?\n${_n(a)}  $_box  ${_n(b)}',
        answerKey: answer,
        choices: signChoices(answer, errorFor),
        shuffle: false,
        explanation: answer == '='
            ? 'They are the same integer.'
            : '${_n(answer == '<' ? a : b)} is to the left of ${_n(answer == '<' ? b : a)} on the number line, so ${_n(a)} $answer ${_n(b)}',
      );
    }
    if (level == 3) {
      final vals = <int>{};
      while (vals.length < 4) {
        vals.add(rng.range(-40, 20));
      }
      final list = vals.toList();
      final greatest = rng.nextBool();
      final right = greatest ? list.reduce((p, q) => p > q ? p : q) : list.reduce((p, q) => p < q ? p : q);
      // The "biggest-looking" number a student who ignores signs would pick.
      final bySize = greatest ? list.reduce((p, q) => p.abs() > q.abs() ? p : q) : list.reduce((p, q) => p.abs() < q.abs() ? p : q);
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
        prompt: 'Which integer is the ${greatest ? 'greatest' : 'least'}?',
        answerKey: _n(right),
        choices: [for (final v in list) Choice(key: _n(v), label: _n(v), error: v == right ? null : (v == bySize ? 'compared-sizes' : 'other'))],
        explanation: 'On the number line, the ${greatest ? 'rightmost' : 'leftmost'} integer is ${_n(right)}',
      );
    }
    final places = ['Ooty', 'Kodaikanal', 'Shimla', 'Leh', 'Gulmarg'];
    rng.shuffle(places);
    final t1 = -rng.range(1, 15);
    var t2 = -rng.range(1, 15);
    while (t2 == t1) {
      t2 = -rng.range(1, 15);
    }
    final colder = t1 < t2 ? places[0] : places[1];
    final warmer = t1 < t2 ? places[1] : places[0];
    return choiceQuestion(
      templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
      prompt: 'One winter morning it was ${_n(t1)} °C in ${places[0]} and ${_n(t2)} °C in ${places[1]}. Which place was colder?',
      answerKey: colder,
      choices: [
        Choice(key: colder, label: colder),
        Choice(key: warmer, label: warmer, error: 'compared-sizes'),
        const Choice(key: 'same', label: 'Both were equally cold', error: 'other'),
      ],
      shuffle: false,
      explanation: '${_n(t1 < t2 ? t1 : t2)} < ${_n(t1 < t2 ? t2 : t1)}, so $colder was colder.',
    );
  }
}

class OrderIntegers extends Template {
  const OrderIntegers();
  @override
  String get id => 'int.order';
  @override
  String get title => 'Order integers';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 3;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Put three integers in order',
        2: 'Put five integers in ascending or descending order',
        3: 'Count the integers between two numbers',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final ms = expectedMsFor(level);
    if (level <= 2) {
      final n = level == 1 ? 3 : 5;
      final vals = <int>{};
      while (vals.length < n) {
        vals.add(rng.range(-30, 30));
      }
      // Make sure ordering by size differs from ordering by value.
      if (!vals.any((v) => v < 0)) return generate(rng, level, skillId: skillId, mcq: mcq);
      final asc = rng.nextBool();
      final sorted = vals.toList()..sort();
      final right = asc ? sorted : sorted.reversed.toList();
      String show(List<int> xs) => xs.map(_n).join(', ');
      final bySize = vals.toList()..sort((p, q) => p.abs().compareTo(q.abs()));
      final bySizeOrder = asc ? bySize : bySize.reversed.toList();
      final options = <Choice>[Choice(key: show(right), label: show(right))];
      void add(List<int> xs, String kind) {
        final l = show(xs);
        if (options.any((o) => o.key == l)) return;
        options.add(Choice(key: l, label: l, error: kind));
      }

      add(right.reversed.toList(), 'reversed');
      add(bySizeOrder, 'compared-sizes');
      final shuffled = vals.toList();
      for (var i = 0; i < 6 && options.length < 4; i++) {
        rng.shuffle(shuffled);
        add([...shuffled], 'other');
      }
      final given = vals.toList();
      rng.shuffle(given);
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: ms,
        prompt: 'Arrange in ${asc ? 'ascending (smallest first)' : 'descending (largest first)'} order:\n${show(given)}',
        answerKey: show(right),
        choices: options,
        explanation: '${asc ? 'Ascending' : 'Descending'}: ${show(right)}',
      );
    }
    final a = -rng.range(1, 12), b = rng.range(1, 12);
    if (rng.nextBool()) {
      final ans = b - a - 1;
      return _intQ(this, rng, level, skillId, mcq, 'How many integers are there between ${_n(a)} and $b?', ans,
          [_e('counted-ends', ans + 2), _e('counted-ends', ans + 1), _e('missed-zero', ans - 1)],
          'From ${_n(a + 1)} to ${b - 1}: ${b - 1} $minus (${_n(a + 1)}) + 1 = $ans (the end numbers are not counted)');
    }
    final ans = b - a + 1;
    return _intQ(this, rng, level, skillId, mcq, 'How many integers are there from ${_n(a)} to $b (both included)?', ans,
        [_e('missed-ends', ans - 2), _e('missed-zero', ans - 1), _e('other', b - a)], '$b $minus (${_n(a)}) + 1 = $ans');
  }
}

class AbsoluteValue extends Template {
  const AbsoluteValue();
  @override
  String get id => 'int.absolute';
  @override
  String get title => 'Absolute value';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 3;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Absolute value of an integer',
        2: 'Add or subtract absolute values',
        3: 'Pick the integer with the greatest absolute value',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    switch (level) {
      case 1:
        final v = (rng.chance(0.8) ? -1 : 1) * rng.range(1, 300);
        return _intQ(this, rng, level, skillId, mcq, 'What is |${_n(v)}|?', v.abs(), [if (v < 0) _e('kept-sign', v)],
            'Absolute value is the distance from 0: |${_n(v)}| = ${v.abs()}');
      case 2:
        final a = -rng.range(2, 50), b = rng.range(2, 50) * (rng.nextBool() ? 1 : -1);
        final add = rng.nextBool();
        final ans = add ? a.abs() + b.abs() : a.abs() - b.abs();
        final op = add ? '+' : minus;
        return _intQ(this, rng, level, skillId, mcq, '|${_n(a)}| $op |${_n(b)}| = ?', ans,
            [_e('kept-sign', add ? a + b : a - b), _e('wrong-operation', add ? a.abs() - b.abs() : a.abs() + b.abs())],
            '|${_n(a)}| = ${a.abs()} and |${_n(b)}| = ${b.abs()}, so ${a.abs()} $op ${b.abs()} = ${_n(ans)}');
      default:
        final vals = <int>{};
        while (vals.length < 4) {
          vals.add(rng.range(-40, 40));
        }
        final list = vals.toList();
        final byAbs = list.reduce((p, q) => p.abs() >= q.abs() ? p : q);
        if (list.where((v) => v.abs() == byAbs.abs()).length > 1 || byAbs > 0) {
          return generate(rng, level, skillId: skillId, mcq: mcq);
        }
        final byValue = list.reduce((p, q) => p > q ? p : q);
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: expectedMsFor(level),
          prompt: 'Which integer has the greatest absolute value?',
          answerKey: _n(byAbs),
          choices: [for (final v in list) Choice(key: _n(v), label: _n(v), error: v == byAbs ? null : (v == byValue ? 'compared-values' : 'other'))],
          explanation: '|${_n(byAbs)}| = ${byAbs.abs()} is the largest distance from 0.',
        );
    }
  }
}

class AddSubIntegers extends Template {
  const AddSubIntegers();
  @override
  String get id => 'int.add-sub';
  @override
  String get title => 'Add and subtract integers';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Add or subtract small integers',
        2: 'Larger integers; subtracting a negative number',
        3: 'Three integers in one sum',
        4: 'Word problems',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    switch (level) {
      case 1:
      case 2:
        final big = level == 2;
        final a = rng.range(big ? -600 : -10, big ? 600 : 10);
        var b = rng.range(big ? -600 : -10, big ? 600 : 10);
        if (a >= 0 && b >= 0) b = -b - 1;
        final add = rng.nextBool();
        final ans = add ? a + b : a - b;
        final op = add ? '+' : minus;
        return _intQ(this, rng, level, skillId, mcq, '${_n(a)} $op ${_o(b)} = ?', ans, [
          if (ans != 0) _e('sign', -ans),
          if (!add && b < 0) _e('subtract-negative', a + b),
          _e('wrong-operation', add ? a - b : a + b),
        ], add ? '${_n(a)} + ${_o(b)} = ${_n(ans)}' : '${_n(a)} $minus ${_o(b)} = ${_n(a)} + ${_o(-b)} = ${_n(ans)}');
      case 3:
        final a = rng.range(-60, 60), b = -rng.range(1, 60), c = rng.range(-90, 90);
        final ans = a + b + c;
        return _intQ(this, rng, level, skillId, mcq, '${_n(a)} + ${_o(b)} + ${_o(c)} = ?', ans, [
          if (ans != 0) _e('sign', -ans),
          _e('dropped-sign', a.abs() + b.abs() + c.abs()),
          _e('wrong-operation', a - b + c),
        ], 'Add the positives and the negatives separately, then combine: ${_n(ans)}');
      default:
        final kind = rng.nextInt(3);
        if (kind == 0) {
          final depth = rng.range(50, 300), up = rng.range(10, depth - 1);
          final ans = -depth + up;
          return _intQ(this, rng, level, skillId, mcq,
              'A submarine is at ${_n(-depth)} m (below sea level). It rises $up m. Where is it now (in m)?', ans,
              [_e('sign', -ans), _e('wrong-operation', -depth - up)], '${_n(-depth)} + $up = ${_n(ans)}');
        }
        if (kind == 1) {
          final t = -rng.range(1, 12), rise = rng.range(2, 20);
          final ans = t + rise;
          return _intQ(this, rng, level, skillId, mcq,
              'At night it was ${_n(t)} °C. By noon the temperature rose by $rise °C. What was the temperature at noon (in °C)?', ans,
              [if (ans != 0) _e('sign', -ans), _e('wrong-operation', t - rise)], '${_n(t)} + $rise = ${_n(ans)}');
        }
        final f = -rng.range(1, 3), up = rng.range(2, 9);
        final ans = f + up;
        return _intQ(this, rng, level, skillId, mcq,
            'A lift is at floor ${_n(f)} (in the basement). It goes up $up floors. Which floor is it on now?', ans,
            [if (ans != 0) _e('sign', -ans), _e('wrong-operation', f - up)], '${_n(f)} + $up = ${_n(ans)}');
    }
  }
}

class MulDivIntegers extends Template {
  const MulDivIntegers();
  @override
  String get id => 'int.mul-div';
  @override
  String get title => 'Multiply and divide integers';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Sign rules with small integers',
        2: 'Larger integers',
        3: 'Three numbers in one expression',
        4: 'Word problems',
      };

  int _signed(Rng rng, int lo, int hi) => rng.range(lo, hi) * (rng.nextBool() ? 1 : -1);

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    switch (level) {
      case 1:
      case 2:
        final big = level == 2;
        var a = _signed(rng, 2, big ? 25 : 10), b = _signed(rng, 2, big ? 15 : 10);
        if (a > 0 && b > 0) a = -a;
        if (rng.nextBool()) {
          final ans = a * b;
          return _intQ(this, rng, level, skillId, mcq, '${_n(a)} × ${_o(b)} = ?', ans, [_e('sign', -ans), _e('wrong-operation', a + b)],
              '${a.abs()} × ${b.abs()} = ${ans.abs()}. ${(a < 0) == (b < 0) ? 'Same signs give +' : 'Different signs give −'}: ${_n(ans)}');
        }
        final dividend = a * b;
        return _intQ(this, rng, level, skillId, mcq, '${_n(dividend)} ÷ ${_o(a)} = ?', b, [_e('sign', -b), _e('wrong-operation', dividend - a)],
            '${dividend.abs()} ÷ ${a.abs()} = ${b.abs()}. ${(dividend < 0) == (a < 0) ? 'Same signs give +' : 'Different signs give −'}: ${_n(b)}');
      case 3:
        final a = _signed(rng, 2, 9), b = _signed(rng, 2, 9), c = _signed(rng, 2, 6);
        if (rng.nextBool()) {
          final ans = a * b * c;
          return _intQ(this, rng, level, skillId, mcq, '${_n(a)} × ${_o(b)} × ${_o(c)} = ?', ans, [_e('sign', -ans), _e('other', a * b + c)],
              'Multiply the sizes: ${ans.abs()}. Count the minus signs: ${[a, b, c].where((v) => v < 0).length}, so ${_n(ans)}');
        }
        final dividend = a * b;
        final ans = b * c;
        return _intQ(this, rng, level, skillId, mcq, '${_n(dividend)} ÷ ${_o(a)} × ${_o(c)} = ?', ans, [_e('sign', -ans), _e('other', dividend ~/ a + c)],
            'Left to right: ${_n(dividend)} ÷ ${_o(a)} = ${_n(b)}, then ${_n(b)} × ${_o(c)} = ${_n(ans)}');
      default:
        final kind = rng.nextInt(3);
        if (kind == 0) {
          final r = rng.range(2, 6), h = rng.range(2, 9);
          return _intQ(this, rng, level, skillId, mcq,
              'The temperature falls by $r °C every hour. What is the change in temperature after $h hours (in °C)?', -r * h,
              [_e('sign', r * h), _e('wrong-operation', -(r + h))], '${_n(-r)} × $h = ${_n(-r * h)}');
        }
        if (kind == 1) {
          final r = rng.range(2, 9), m = rng.range(2, 9);
          return _intQ(this, rng, level, skillId, mcq,
              'A diver goes down $r m every minute from the surface. Write her position after $m minutes as an integer (in m).', -r * m,
              [_e('sign', r * m), _e('wrong-operation', -(r + m))], '${_n(-r)} × $m = ${_n(-r * m)}');
        }
        final step = rng.range(2, 12), n = rng.range(2, 9);
        return _intQ(this, rng, level, skillId, mcq,
            'A diver reaches ${_n(-step * n)} m in $n equal steps. Write each step as an integer (in m).', -step,
            [_e('sign', step), _e('wrong-operation', -step * n - n)], '${_n(-step * n)} ÷ $n = ${_n(-step)}');
    }
  }
}

class GroupingSymbols extends Template {
  const GroupingSymbols();
  @override
  String get id => 'int.grouping';
  @override
  String get title => 'Order of operations and brackets';
  @override
  int get minLevel => 2;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        2: 'Multiply or divide before you add or subtract',
        3: 'Brackets first, with negative numbers',
        4: 'Brackets inside brackets',
      };

  // Every expression avoids "a − b + c" chains, where the NIOS "add before
  // subtract" rule and the usual left-to-right rule would disagree.
  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    int s(int lo, int hi) => rng.range(lo, hi) * (rng.nextBool() ? 1 : -1);
    switch (level) {
      case 2:
        final a = rng.range(2, 30), b = rng.range(2, 9), c = s(2, 9);
        final add = rng.nextBool();
        final ans = add ? a + b * c : a - b * c;
        final op = add ? '+' : minus;
        return _intQ(this, rng, level, skillId, mcq, '$a $op $b × ${_o(c)} = ?', ans,
            [_e('left-to-right', (add ? a + b : a - b) * c), if (ans != 0) _e('sign', -ans)],
            'Multiply first: $b × ${_o(c)} = ${_n(b * c)}, then $a $op ${_o(b * c)} = ${_n(ans)}');
      case 3:
        final form = rng.nextInt(3);
        if (form == 0) {
          final a = s(2, 20), b = s(2, 9), c = s(2, 6);
          final ans = (a + b) * c;
          return _intQ(this, rng, level, skillId, mcq, '(${_n(a)} + ${_o(b)}) × ${_o(c)} = ?', ans,
              [_e('ignored-brackets', a + b * c), if (ans != 0) _e('sign', -ans)], 'Brackets first: ${_n(a)} + ${_o(b)} = ${_n(a + b)}, then × ${_o(c)} = ${_n(ans)}');
        }
        if (form == 1) {
          final a = s(2, 9), b = s(2, 20), c = s(2, 9);
          final ans = a * (b - c);
          return _intQ(this, rng, level, skillId, mcq, '${_n(a)} × (${_n(b)} $minus ${_o(c)}) = ?', ans,
              [_e('ignored-brackets', a * b - c), if (ans != 0) _e('sign', -ans)], 'Brackets first: ${_n(b)} $minus ${_o(c)} = ${_n(b - c)}, then ${_n(a)} × ${_o(b - c)} = ${_n(ans)}');
        }
        final c = s(2, 6), q = s(2, 9), a = s(2, 30);
        final b = c * q;
        final ans = a + q;
        return _intQ(this, rng, level, skillId, mcq, '${_n(a)} + ${_o(b)} ÷ ${_o(c)} = ?', ans,
            [if ((a + b) % c == 0) _e('left-to-right', (a + b) ~/ c), if (ans != 0) _e('sign', -ans)],
            'Divide first: ${_o(b)} ÷ ${_o(c)} = ${_n(q)}, then ${_n(a)} + ${_o(q)} = ${_n(ans)}');
      default:
        final a = rng.range(10, 40), b = rng.range(5, 30), c = rng.range(2, 9), d = rng.range(2, 9);
        final ans = a - (b - (c + d));
        return _intQ(this, rng, level, skillId, mcq, '$a $minus [$b $minus ($c + $d)] = ?', ans,
            [_e('sign-in-brackets', a - b - c - d), _e('ignored-brackets', a - b - c + d), if (ans != 0) _e('sign', -ans)],
            'Inside out: $c + $d = ${c + d}; $b $minus ${c + d} = ${_n(b - c - d)}; $a $minus ${_o(b - c - d)} = ${_n(ans)}');
    }
  }
}

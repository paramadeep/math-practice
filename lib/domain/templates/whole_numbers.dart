import '../fraction.dart';
import '../question.dart';
import '../rng.dart';
import 'template.dart';

// Whole numbers, Samacheer Kalvi Grades 3-5, "Numbers" units:
//   Grade 3: place value to 999, compare and order, add and subtract
//            (Term I); multiply 2-digit by 1-digit (Term II); divide (Term III)
//   Grade 4: to 9,999: forming, ordering, add and subtract (Term I);
//            multiply 3-digit by 1-digit (Term II); divide, estimate (Term III)
//   Grade 5: to 99,999: add, subtract, 3-digit x 2-digit, 4-digit / 2-digit
//            (Term I); factors, multiples, LCM (Term II); estimation (Term III)
// Families that grow with the grade come in sizes, so each grade has its own
// ladder: a Grade 3 child never gets a Grade 5 sum.

const _box = '□';
const _placeNames = ['ones', 'tens', 'hundreds', 'thousands', 'ten thousands'];
const _placeOne = ['one', 'ten', 'hundred', 'thousand', 'ten thousand'];

String _n(int v) => showInt(v);

int _pow10(int k) {
  var p = 1;
  for (var i = 0; i < k; i++) {
    p *= 10;
  }
  return p;
}

/// Digits of [n], ones first.
List<int> _digits(int n) {
  final out = <int>[];
  var x = n;
  do {
    out.add(x % 10);
    x ~/= 10;
  } while (x > 0);
  return out;
}

/// Number from digits given ones first (a "digit" may be 10 or more).
int _value(List<int> onesFirst) {
  var v = 0;
  for (var i = onesFirst.length - 1; i >= 0; i--) {
    v = v * 10 + onesFirst[i];
  }
  return v;
}

/// A random number with exactly [d] digits.
int _withDigits(Rng rng, int d) => rng.range(_pow10(d - 1), _pow10(d) - 1);

String _sizeLabel(int digits) => switch (digits) { 3 => 'up to 999', 4 => 'up to 9,999', _ => 'up to 99,999' };

ErrorAnswer _e(String kind, int v) => ErrorAnswer(kind, Fraction(v));

Question _numQ(Template t, Rng rng, int level, String skillId, bool mcq, String prompt, int answer, List<ErrorAnswer> errors,
        String explanation, int ms) =>
    numberQuestion(
      templateId: t.id,
      skillId: skillId,
      level: level,
      prompt: prompt,
      answer: Fraction(answer),
      errors: [for (final e in errors) if (e.value.num >= 0) e],
      explanation: explanation,
      expectedMs: ms,
      mcq: mcq,
      rng: rng,
      form: NumberForm.any,
    );

// ---------------------------------------------------------------- place value

class PlaceValue extends Template {
  const PlaceValue(this.digits);
  final int digits;

  @override
  String get id => 'whole.place-value.$digits';
  @override
  String get title => 'Place value (${_sizeLabel(digits)})';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'The place value of a digit',
        2: 'From expanded form to the number, with empty places',
        3: 'A number from regrouped parts, like 2 hundreds + 13 tens',
        4: 'Word problem: count bundles and packets',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    if (level == 1) {
      // All digits different, so "the 7" points at one place.
      late List<int> ds;
      do {
        ds = _digits(_withDigits(rng, digits));
      } while (ds.toSet().length != ds.length);
      final places = [for (var i = 1; i < ds.length; i++) if (ds[i] != 0) i];
      final p = rng.pick(places);
      final d = ds[p];
      final ans = d * _pow10(p);
      return _numQ(this, rng, level, skillId, mcq, 'What is the place value of $d in ${_n(_value(ds))}?', ans, [
        _e('face-value', d),
        _e('wrong-place', d * _pow10(p + 1)),
        _e('wrong-place', d * _pow10(p - 1)),
      ], 'The $d is in the ${_placeNames[p]} place: $d × ${_n(_pow10(p))} = ${_n(ans)}', 8000);
    }
    if (level == 2) {
      final ds = _digits(_withDigits(rng, digits));
      if (rng.chance(digits == 3 ? 0.5 : 0.75)) {
        ds[rng.range(1, digits - 2)] = 0; // an empty middle place
        if (digits >= 4 && rng.chance(0.3)) ds[0] = 0;
      }
      final n = _value(ds);
      final parts = [for (var i = ds.length - 1; i >= 0; i--) if (ds[i] != 0) ds[i] * _pow10(i)];
      final squeezed = int.parse([for (var i = ds.length - 1; i >= 0; i--) if (ds[i] != 0) ds[i]].join());
      // Non-zero digits packed to the left (4,000 + 30 + 2 -> 4,320), and the
      // last part one place off (4,000 + 30 + 2 -> 4,000 + 3 + 2 ... -> 4,023).
      final nonZero = [for (var i = ds.length - 1; i >= 0; i--) if (ds[i] != 0) ds[i]];
      final packed = int.parse(nonZero.join().padRight(digits, '0'));
      final last = parts.last;
      final shifted = last >= 10 ? n - last + last ~/ 10 : n - last + last * 10;
      return _numQ(this, rng, level, skillId, mcq, '${parts.map(_n).join(' + ')} = ?', n, [
        _e('zero-placeholder', squeezed),
        _e('wrong-place', packed),
        _e('wrong-place', shifted),
      ], 'Write each part in its place, with 0 for an empty place: ${_n(n)}', 10000);
    }
    if (level == 3) {
      // One middle place holds 10 to 19 units: it must be regrouped.
      final ds = _digits(_withDigits(rng, digits));
      final p = rng.range(1, digits - 2);
      ds[p] = rng.range(10, 19);
      final n = _value(ds);
      final names = [
        for (var i = ds.length - 1; i >= 0; i--)
          if (ds[i] != 0) '${ds[i]} ${ds[i] == 1 ? _placeOne[i] : _placeNames[i]}',
      ];
      final joined = int.parse([for (var i = ds.length - 1; i >= 0; i--) ds[i]].join());
      final dropped = n - ds[p] * _pow10(p) + (ds[p] % 10) * _pow10(p);
      final asOnes = n - ds[p] * _pow10(p) + ds[p] * _pow10(p - 1);
      return _numQ(this, rng, level, skillId, mcq, 'Write as a number:\n${names.join(' + ')}', n, [
        _e('concatenated', joined),
        _e('no-carry', dropped),
        _e('wrong-place', asOnes),
      ], '${ds[p]} ${_placeNames[p]} = ${_n(ds[p] * _pow10(p))}, so the number is ${_n(n)}', 20000);
    }
    // Level 4: bundles and packets.
    final (item, one) = rng.pick(const [('pencils', 'pencil'), ('beads', 'bead'), ('stickers', 'sticker'), ('buttons', 'button')]);
    const plural = ['', 'bundles of 10', 'packets of 100', 'boxes of 1,000', 'cartons of 10,000'];
    const single = ['', 'bundle of 10', 'packet of 100', 'box of 1,000', 'carton of 10,000'];
    final ds = _digits(_withDigits(rng, digits));
    if (rng.chance(0.5)) ds[rng.range(1, digits - 2)] = 0;
    final n = _value(ds);
    final parts = [
      for (var i = ds.length - 1; i >= 1; i--)
        if (ds[i] != 0) '${ds[i]} ${ds[i] == 1 ? single[i] : plural[i]} $item',
      if (ds[0] != 0) '${ds[0]} loose ${ds[0] == 1 ? one : item}',
    ];
    final listed = parts.length == 1 ? parts.first : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
    final squeezed = int.parse([for (var i = ds.length - 1; i >= 0; i--) if (ds[i] != 0) ds[i]].join());
    return _numQ(this, rng, level, skillId, mcq, 'A shop has $listed. How many $item are there in all?', n, [
      _e('added-counts', ds.fold(0, (s, d) => s + d)),
      _e('zero-placeholder', squeezed),
      _e('wrong-place', n + 9 * ds[0]),
    ], 'Each count goes in its place: ${_n(n)} $item', 30000);
  }
}

// ---------------------------------------------------------------- compare and order

class CompareNumbers extends Template {
  const CompareNumbers(this.digits);
  final int digits;

  @override
  String get id => 'whole.compare.$digits';
  @override
  String get title => 'Compare and order numbers (${_sizeLabel(digits)})';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Compare two numbers with <, = or >',
        2: 'Put four numbers in ascending or descending order',
        3: 'Make the largest or the smallest number from digits',
        4: 'Word problem: which is the most or the least?',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    if (level == 1) {
      int a, b;
      final roll = rng.nextDouble();
      if (roll < 0.3) {
        // Different number of digits; the shorter one starts with a big digit.
        a = rng.range(1, 3) * _pow10(digits - 1) + rng.range(0, _pow10(digits - 1) - 1);
        b = rng.range(7, 9) * _pow10(digits - 2) + rng.range(0, _pow10(digits - 2) - 1);
      } else if (roll < 0.9) {
        // Same length, differing from some place on.
        a = _withDigits(rng, digits);
        final ds = _digits(a);
        final p = rng.range(0, digits - 2);
        ds[p] = (ds[p] + rng.range(1, 9)) % 10;
        b = _value(ds);
      } else {
        a = _withDigits(rng, digits);
        b = a;
      }
      if (rng.nextBool()) (a, b) = (b, a);
      final answer = signFromCompare(a.compareTo(b));
      final errorFor = <String, String>{};
      final firstDigit = signFromCompare(_digits(a).last.compareTo(_digits(b).last));
      if (_digits(a).length != _digits(b).length && firstDigit != answer) errorFor[firstDigit] = 'compared-first-digit';
      final rev = signFromCompare(b.compareTo(a));
      if (rev != answer) errorFor.putIfAbsent(rev, () => 'reversed');
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: 6000,
        prompt: 'Which sign goes in the box?\n${_n(a)}  $_box  ${_n(b)}',
        answerKey: answer,
        choices: signChoices(answer, errorFor),
        shuffle: false,
        explanation: answer == '='
            ? 'They are the same number.'
            : (_digits(a).length != _digits(b).length
                ? 'The number with more digits is bigger, so ${_n(a)} $answer ${_n(b)}'
                : 'Compare from the left: the first different digit decides. ${_n(a)} $answer ${_n(b)}'),
      );
    }
    if (level == 2) {
      // Mixed lengths, so ordering by the first digit gives a wrong order.
      final vals = <int>{};
      while (vals.length < 4) {
        vals.add(_withDigits(rng, vals.length.isEven ? digits : digits - 1));
      }
      final asc = rng.nextBool();
      final sorted = vals.toList()..sort();
      final right = asc ? sorted : sorted.reversed.toList();
      final byText = vals.toList()..sort((p, q) => '$p'.compareTo('$q'));
      String show(List<int> xs) => xs.map(_n).join(', ');
      final options = <Choice>[Choice(key: show(right), label: show(right))];
      void add(List<int> xs, String kind) {
        final l = show(xs);
        if (!options.any((o) => o.key == l)) options.add(Choice(key: l, label: l, error: kind));
      }

      add(right.reversed.toList(), 'reversed');
      add(asc ? byText : byText.reversed.toList(), 'compared-first-digit');
      final mixed = vals.toList();
      for (var i = 0; i < 8 && options.length < 4; i++) {
        rng.shuffle(mixed);
        add([...mixed], 'other');
      }
      final given = vals.toList();
      rng.shuffle(given);
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: 20000,
        prompt: 'Arrange in ${asc ? 'ascending order (smallest first)' : 'descending order (largest first)'}:\n${show(given)}',
        answerKey: show(right),
        choices: options,
        explanation: 'Fewer digits means smaller. Then compare from the left. ${asc ? 'Ascending' : 'Descending'}: ${show(right)}',
      );
    }
    if (level == 3) {
      final pool = [for (var d = 1; d <= 9; d++) d];
      rng.shuffle(pool);
      final ds = [...pool.take(digits - 1), if (rng.chance(0.7)) 0 else pool[digits - 1]];
      rng.shuffle(ds);
      final down = [...ds]..sort((p, q) => q.compareTo(p));
      final up = [...ds]..sort();
      final largest = int.parse(down.join());
      // Smallest: the smallest non-zero digit first, then the rest in order.
      final firstNonZero = up.firstWhere((d) => d != 0);
      final rest = [...up]..remove(firstNonZero);
      final smallest = int.parse([firstNonZero, ...rest].join());
      final wantLargest = rng.nextBool();
      final ans = wantLargest ? largest : smallest;
      final errors = wantLargest
          ? [_e('reversed', smallest), _e('other', int.parse([...down.take(digits - 2), down[digits - 1], down[digits - 2]].join()))]
          : [
              if (up.first == 0) _e('leading-zero', int.parse(up.join())),
              _e('reversed', largest),
              _e('other', int.parse([firstNonZero, ...rest.reversed].join())),
            ];
      return _numQ(this, rng, level, skillId, mcq,
          'Use each of the digits ${ds.join(', ')} once. What is the ${wantLargest ? 'largest' : 'smallest'} $digits-digit number you can make?',
          ans, errors,
          wantLargest
              ? 'Biggest digits first: ${_n(largest)}'
              : 'Smallest digits first, but a number cannot start with 0: ${_n(smallest)}',
          15000);
    }
    // Level 4: which place has the most or the fewest?
    const places = ['Kalur', 'Melur', 'Kilur', 'Palur', 'Vadalur', 'Thenur'];
    final names = [...places];
    rng.shuffle(names);
    final base = _withDigits(rng, digits);
    final vals = <int>{base};
    final bd = _digits(base);
    while (vals.length < 4) {
      // Same digits in a different order: close numbers that need care.
      final ds = [...bd];
      final i = rng.range(0, digits - 2), j = rng.range(0, digits - 2);
      final t = ds[i];
      ds[i] = ds[j];
      ds[j] = t;
      final v = _value(ds);
      final step = rng.range(1, 9) * _pow10(rng.range(0, digits - 2));
      vals.add(v != base ? v : (base + step < _pow10(digits) ? base + step : base - step));
    }
    final list = vals.toList();
    final most = rng.nextBool();
    final right = most ? list.reduce((p, q) => p > q ? p : q) : list.reduce((p, q) => p < q ? p : q);
    final wrongEnd = most ? list.reduce((p, q) => p < q ? p : q) : list.reduce((p, q) => p > q ? p : q);
    final lines = [for (var i = 0; i < 4; i++) '${names[i]}: ${_n(list[i])}'];
    return choiceQuestion(
      templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: 25000,
      prompt: 'Number of people in four villages:\n${lines.join('\n')}\nWhich village has the ${most ? 'most' : 'fewest'} people?',
      answerKey: names[list.indexOf(right)],
      choices: [
        for (var i = 0; i < 4; i++)
          Choice(key: names[i], label: names[i], error: list[i] == right ? null : (list[i] == wrongEnd ? 'reversed' : 'other')),
      ],
      explanation: '${_n(right)} is the ${most ? 'largest' : 'smallest'}, so ${names[list.indexOf(right)]}.',
    );
  }
}

// ---------------------------------------------------------------- add and subtract

/// Number of columns that carry when adding.
int _carries(int a, int b) {
  var count = 0, carry = 0, x = a, y = b;
  while (x > 0 || y > 0) {
    carry = x % 10 + y % 10 + carry >= 10 ? 1 : 0;
    count += carry;
    x ~/= 10;
    y ~/= 10;
  }
  return count;
}

/// Adding without carrying: each column's ones digit, the last column in full.
int _addNoCarry(int a, int b) {
  final da = _digits(a), db = _digits(b);
  final n = da.length > db.length ? da.length : db.length;
  final sums = [for (var i = 0; i < n; i++) (i < da.length ? da[i] : 0) + (i < db.length ? db[i] : 0)];
  return int.parse([sums.last, for (var i = n - 2; i >= 0; i--) sums[i] % 10].join());
}

int _borrows(int a, int b) {
  var count = 0, borrow = 0, x = a, y = b;
  while (x > 0) {
    if (x % 10 - borrow - y % 10 < 0) {
      count++;
      borrow = 1;
    } else {
      borrow = 0;
    }
    x ~/= 10;
    y ~/= 10;
  }
  return count;
}

/// Taking the smaller digit from the larger in every column.
int _subSmallerFromLarger(int a, int b) {
  final da = _digits(a), db = _digits(b);
  return _value([for (var i = 0; i < da.length; i++) (da[i] - (i < db.length ? db[i] : 0)).abs()]);
}

/// Borrowing a ten without making the next digit smaller.
int _subNoReduce(int a, int b) {
  final da = _digits(a), db = _digits(b);
  return _value([
    for (var i = 0; i < da.length; i++)
      if (da[i] < (i < db.length ? db[i] : 0)) da[i] + 10 - db[i] else da[i] - (i < db.length ? db[i] : 0),
  ]);
}

int _columnMs(int level, int digits) => switch (level) { 1 => 4000 * digits, 2 => 6000 * digits, 3 => 8000 * digits, _ => 45000 };

class AddWhole extends Template {
  const AddWhole(this.digits);
  final int digits;

  @override
  String get id => 'whole.add.$digits';
  @override
  String get title => 'Add numbers (${_sizeLabel(digits)})';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Add without regrouping',
        2: 'Add with regrouping in one place',
        3: 'Add with regrouping in two or more places',
        4: 'Word problems',
      };

  (int, int) _pair(Rng rng, int level) {
    final limit = _pow10(digits);
    if (level == 1) {
      final da = <int>[], db = <int>[];
      for (var i = 0; i < digits; i++) {
        final lead = i == digits - 1;
        final x = rng.range(lead ? 1 : 0, lead ? 7 : 8);
        da.add(x);
        db.add(rng.range(lead ? 1 : 0, 9 - x));
      }
      return (_value(da), _value(db));
    }
    while (true) {
      final a = _withDigits(rng, digits);
      final b = _withDigits(rng, rng.chance(0.7) ? digits : digits - 1);
      final c = _carries(a, b);
      final ok = level == 2 ? c == 1 : c >= 2;
      if (ok && a + b < limit) return (a, b);
    }
  }

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final (a, b) = _pair(rng, level == 4 ? rng.range(2, 3) : level);
    final ans = a + b;
    final errors = [_e('no-carry', _addNoCarry(a, b)), _e('wrong-operation', (a - b).abs()), _e('other', a + b + 10)];
    if (level < 4) {
      return _numQ(this, rng, level, skillId, mcq, '${_n(a)} + ${_n(b)} = ?', ans, errors,
          'Add the ones first, then the tens and so on, carrying when a column makes 10 or more: ${_n(a)} + ${_n(b)} = ${_n(ans)}',
          _columnMs(level, digits));
    }
    final prompt = rng.pick([
      'A library has ${_n(a)} English books and ${_n(b)} Tamil books. How many books are there in all?',
      '${_n(a)} people watched a match on Saturday and ${_n(b)} on Sunday. How many people watched in the two days?',
      'A farmer picked ${_n(a)} coconuts last month and ${_n(b)} this month. How many coconuts did he pick in all?',
      'A school collected ${_n(a)} rupees in the morning and ${_n(b)} rupees in the evening. How much did it collect in all?',
    ]);
    return _numQ(this, rng, level, skillId, mcq, prompt, ans, errors, '"In all" means add: ${_n(a)} + ${_n(b)} = ${_n(ans)}', 45000);
  }
}

class SubWhole extends Template {
  const SubWhole(this.digits);
  final int digits;

  @override
  String get id => 'whole.sub.$digits';
  @override
  String get title => 'Subtract numbers (${_sizeLabel(digits)})';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Subtract without regrouping',
        2: 'Subtract with regrouping in one place',
        3: 'Regroup across a zero, like 5,004 − 2,378',
        4: 'Word problems: how many more, how many left',
      };

  (int, int) _pair(Rng rng, int level) {
    if (level == 1) {
      while (true) {
        final da = _digits(_withDigits(rng, digits));
        final db = [for (var i = 0; i < digits; i++) rng.range(0, da[i])];
        final a = _value(da), b = _value(db);
        if (b >= 10 && a != b) return (a, b);
      }
    }
    if (level == 2) {
      while (true) {
        final a = _withDigits(rng, digits);
        final b = rng.range(_pow10(digits - 2), a - 1);
        if (_borrows(a, b) == 1 && !_digits(a).sublist(1).contains(0)) return (a, b);
      }
    }
    // Level 3: a zero in the tens (and maybe the hundreds) must pass the borrow on.
    while (true) {
      final da = _digits(_withDigits(rng, digits));
      da[1] = 0;
      if (digits >= 4 && rng.nextBool()) da[2] = 0;
      final a = _value(da);
      final b = rng.range(_pow10(digits - 2), a - 1);
      if (b % 10 > a % 10) return (a, b);
    }
  }

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    final (a, b) = _pair(rng, level == 4 ? rng.range(2, 3) : level);
    final ans = a - b;
    final errors = [
      _e('smaller-from-larger', _subSmallerFromLarger(a, b)),
      _e('no-reduce', _subNoReduce(a, b)),
      _e('wrong-operation', a + b),
    ];
    if (level < 4) {
      return _numQ(this, rng, level, skillId, mcq, '${_n(a)} $minus ${_n(b)} = ?', ans, errors,
          'Start from the ones. When the top digit is smaller, borrow 1 from the next place: ${_n(a)} $minus ${_n(b)} = ${_n(ans)}',
          _columnMs(level, digits));
    }
    final pick = rng.nextInt(3);
    final prompt = switch (pick) {
      0 => 'A school has ${_n(a)} students. ${_n(b)} of them are boys. How many girls are there?',
      1 => 'Ravi has ${_n(a)} stamps and Mala has ${_n(b)} stamps. How many more stamps does Ravi have?',
      _ => 'A shop had ${_n(a)} notebooks. It sold ${_n(b)}. How many notebooks are left?',
    };
    return _numQ(this, rng, level, skillId, mcq, prompt, ans, errors, 'Subtract: ${_n(a)} $minus ${_n(b)} = ${_n(ans)}', 45000);
  }
}

// ---------------------------------------------------------------- multiply

class MulWhole extends Template {
  /// '2x1', '3x1' or '3x2': digits of the two numbers.
  const MulWhole(this.kind);
  final String kind;

  int get _aDigits => kind == '2x1' ? 2 : 3;
  int get _bDigits => kind == '3x2' ? 2 : 1;

  @override
  String get id => 'whole.mul.$kind';
  @override
  String get title => 'Multiply ($_aDigits-digit by $_bDigits-digit)';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => {
        1: 'Multiply by 10, 100, 1 and 0',
        2: 'Multiply a $_aDigits-digit number by a $_bDigits-digit number, with carrying',
        3: 'Complete the partial products',
        4: 'Word problems',
      };

  /// Multiplying digit by digit without carrying (the last product in full).
  static int noCarry(int a, int b) {
    final da = _digits(a);
    return int.parse([(da.last * b), for (var i = da.length - 2; i >= 0; i--) (da[i] * b) % 10].join());
  }

  (int, int) _pair(Rng rng) {
    while (true) {
      final a = _withDigits(rng, _aDigits);
      final b = _bDigits == 1 ? rng.range(3, 9) : rng.range(12, 98);
      if (b % 10 == 0) continue;
      if (_bDigits == 1 && noCarry(a, b) == a * b) continue;
      return (a, b);
    }
  }

  List<ErrorAnswer> _errors(int a, int b) => [
        if (_bDigits == 1) _e('no-carry', noCarry(a, b)),
        if (_bDigits == 2) _e('partial-product-shift', a * (b % 10) + a * (b ~/ 10)),
        _e('wrong-operation', a + b),
        _e('other', a * b + _pow10(_bDigits)),
      ];

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    if (level == 1) {
      final n = _withDigits(rng, rng.range(2, _aDigits));
      final m = rng.pick(const [10, 10, 100, 1, 0]);
      final ans = n * m;
      final errors = switch (m) {
        0 => [_e('times-zero', n), _e('other', 10 * n)],
        1 => [_e('times-one', 0), _e('wrong-operation', n + 1)],
        10 => [_e('zeros-wrong', n * 100), _e('wrong-operation', n + 10)],
        _ => [_e('zeros-wrong', n * 10), _e('zeros-wrong', n * 1000), _e('wrong-operation', n + 100)],
      };
      final why = switch (m) {
        0 => 'Any number times 0 is 0.',
        1 => 'Any number times 1 is the same number.',
        10 => 'Times 10: write one 0 after the number.',
        _ => 'Times 100: write two 0s after the number.',
      };
      return _numQ(this, rng, level, skillId, mcq, '${_n(n)} × $m = ?', ans, errors, '$why ${_n(n)} × $m = ${_n(ans)}', 6000);
    }
    final (a, b) = _pair(rng);
    final ans = a * b;
    if (level == 2) {
      return _numQ(this, rng, level, skillId, mcq, '${_n(a)} × $b = ?', ans, _errors(a, b),
          _bDigits == 1
              ? 'Multiply each digit by $b from the ones, carrying the tens: ${_n(ans)}'
              : '${_n(a)} × ${b % 10} = ${_n(a * (b % 10))}; ${_n(a)} × ${b ~/ 10 * 10} = ${_n(a * (b ~/ 10) * 10)}; together ${_n(ans)}',
          _bDigits == 1 ? 20000 : 45000);
    }
    if (level == 3) {
      if (_bDigits == 1) {
        final da = _digits(a);
        final parts = [for (var i = da.length - 1; i >= 0; i--) da[i] * _pow10(i) * b];
        final ones = parts.last;
        final shown = parts.sublist(0, parts.length - 1).where((p) => p != 0).map(_n).join(' + ');
        return _numQ(this, rng, level, skillId, mcq, 'Fill in the missing part:\n${_n(a)} × $b = $shown + ?', ones, [
          _e('whole-product', ans),
          _e('other', da[0]),
          _e('other', ones + b),
        ], '${da[0]} × $b = ${_n(ones)}; ${parts.map(_n).join(' + ')} = ${_n(ans)}', 15000);
      }
      final tens = a * (b ~/ 10) * 10;
      return _numQ(this, rng, level, skillId, mcq,
          'Fill in the missing part:\n${_n(a)} × $b = ${_n(a)} × ${b ~/ 10 * 10} + ${_n(a)} × ${b % 10} = ? + ${_n(a * (b % 10))}', tens, [
        _e('partial-product-shift', tens ~/ 10),
        _e('whole-product', ans),
        _e('other', a * (b % 10)),
      ], '${_n(a)} × ${b ~/ 10 * 10} = ${_n(a)} × ${b ~/ 10} × 10 = ${_n(tens)}', 25000);
    }
    final prompt = rng.pick([
      'One box holds ${_n(a)} pins. How many pins are there in $b boxes?',
      'A worker earns ₹${_n(a)} a day. How much does the worker earn in $b days?',
      'A factory makes ${_n(a)} toys a day. How many toys does it make in $b days?',
      if (_aDigits == 2) 'Each row of a hall has $a chairs. How many chairs are there in $b rows?',
      if (_aDigits == 2) 'One box holds $a mangoes. How many mangoes are there in $b boxes?',
      if (_aDigits == 3) 'A train carries ${_n(a)} passengers on each trip. How many passengers does it carry in $b trips?',
    ]);
    return _numQ(this, rng, level, skillId, mcq, prompt, ans, _errors(a, b), 'Equal groups: multiply. ${_n(a)} × $b = ${_n(ans)}', 45000);
  }
}

// ---------------------------------------------------------------- divide

class DivWhole extends Template {
  /// '2by1', '4by1' or '4by2'.
  const DivWhole(this.kind);
  final String kind;

  @override
  String get id => 'whole.div.$kind';
  @override
  String get title => switch (kind) {
        '2by1' => 'Divide a 2-digit number by a 1-digit number',
        '4by1' => 'Divide by a 1-digit number (up to 4 digits)',
        _ => 'Divide by a 2-digit number',
      };
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => switch (kind) {
        '2by1' => const {
            1: 'Divide when each digit divides exactly, like 69 ÷ 3',
            2: 'Divide with regrouping, like 72 ÷ 4',
            3: 'Quotient and remainder',
            4: 'Word problems: share equally, make groups',
          },
        '4by1' => const {
            1: 'A 3-digit number, each digit divides exactly',
            2: 'A 4-digit number, with regrouping',
            3: 'A 0 in the quotient, or a remainder',
            4: 'Word problems',
          },
        _ => const {
            1: 'A 3-digit number by a 2-digit number, 1-digit answer',
            2: 'A 4-digit number by a 2-digit number',
            3: 'Quotient and remainder',
            4: 'Word problems',
          },
      };

  /// [q] with its internal zeros dropped: 103 -> 13 (or null if none).
  static int? droppedZero(int q) {
    final s = '$q';
    if (!s.substring(1).contains('0')) return null;
    final t = s.substring(0, 1) + s.substring(1).replaceAll('0', '');
    return int.parse(t);
  }

  Question _exact(Rng rng, int level, String skillId, bool mcq, int n, int d, int ms) {
    final q = n ~/ d;
    final z = droppedZero(q);
    return _numQ(this, rng, level, skillId, mcq, '${_n(n)} ÷ $d = ?', q, [
      if (z != null) _e('quotient-zero', z),
      _e('off-by-one', q + 1),
      _e('off-by-one', q - 1),
      _e('wrong-operation', n - d),
    ], '$d × ${_n(q)} = ${_n(n)}, so ${_n(n)} ÷ $d = ${_n(q)}', ms);
  }

  Question _withRemainder(Rng rng, int level, String skillId, bool mcq, int n, int d, int ms) {
    final q = n ~/ d, r = n % d;
    final askRemainder = rng.nextBool();
    if (askRemainder) {
      return _numQ(this, rng, level, skillId, mcq, 'Divide ${_n(n)} by $d. What is the remainder?', r, [
        _e('gave-quotient', q),
        _e('remainder-too-big', r + d),
        _e('off-by-one', r + 1),
      ], '${_n(n)} = $d × ${_n(q)} + $r. The remainder is $r (less than $d).', ms);
    }
    final z = droppedZero(q);
    return _numQ(this, rng, level, skillId, mcq, 'Divide ${_n(n)} by $d. What is the quotient?', q, [
      if (z != null) _e('quotient-zero', z),
      _e('gave-remainder', r),
      _e('off-by-one', q + 1),
      _e('off-by-one', q - 1),
    ], '${_n(n)} = $d × ${_n(q)} + $r. The quotient is ${_n(q)}.', ms);
  }

  /// A quotient whose every digit times [d] is a single digit.
  static int _easyQuotient(Rng rng, int d, int len) {
    final ds = [for (var i = 0; i < len; i++) rng.range(i == len - 1 ? 1 : 0, 9 ~/ d)];
    return _value(ds);
  }

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    if (level == 4) return _word(rng, skillId, mcq);
    switch (kind) {
      case '2by1':
        if (level == 1) {
          final d = rng.range(2, 4);
          final q = _easyQuotient(rng, d, 2);
          return _exact(rng, level, skillId, mcq, q * d, d, 10000);
        }
        if (level == 2) {
          while (true) {
            final d = rng.range(3, 9);
            final q = rng.range(11, 99 ~/ d);
            final n = q * d;
            if ((n ~/ 10) % d != 0) return _exact(rng, level, skillId, mcq, n, d, 20000);
          }
        }
        while (true) {
          final d = rng.range(3, 9);
          final n = rng.range(20, 99);
          if (n % d != 0) return _withRemainder(rng, level, skillId, mcq, n, d, 20000);
        }
      case '4by1':
        if (level == 1) {
          final d = rng.range(2, 4);
          return _exact(rng, level, skillId, mcq, _easyQuotient(rng, d, 3) * d, d, 15000);
        }
        if (level == 2) {
          while (true) {
            final d = rng.range(3, 9);
            final q = rng.range(1000 ~/ d + 1, 9999 ~/ d);
            final n = q * d;
            if (DivWhole.droppedZero(q) == null && _digits(n).any((x) => x % d != 0)) return _exact(rng, level, skillId, mcq, n, d, 35000);
          }
        }
        if (rng.nextBool()) {
          // A zero inside the quotient: 618 ÷ 6 = 103.
          while (true) {
            final d = rng.range(2, 9);
            final qd = [rng.range(1, 9), 0, rng.range(1, 9)];
            if (rng.nextBool()) qd.add(rng.range(1, 9));
            final q = _value(qd);
            if (q * d < 10000) return _exact(rng, level, skillId, mcq, q * d, d, 35000);
          }
        }
        while (true) {
          final d = rng.range(3, 9);
          final n = rng.range(100, 999);
          if (n % d != 0) return _withRemainder(rng, level, skillId, mcq, n, d, 30000);
        }
      default:
        if (level == 1) {
          while (true) {
            final d = rng.range(12, 99);
            final q = rng.range(2, 9);
            if (d % 10 != 0 && d * q >= 100 && d * q <= 999) return _exact(rng, level, skillId, mcq, d * q, d, 30000);
          }
        }
        if (level == 2) {
          while (true) {
            final d = rng.range(12, 99);
            final q = rng.range(1000 ~/ d + 1, 9999 ~/ d);
            if (d % 10 != 0) return _exact(rng, level, skillId, mcq, d * q, d, 60000);
          }
        }
        while (true) {
          final d = rng.range(12, 99);
          final n = rng.range(200, 9999);
          if (d % 10 != 0 && n % d != 0 && n > d * 2) return _withRemainder(rng, level, skillId, mcq, n, d, 60000);
        }
    }
  }

  Question _word(Rng rng, String skillId, bool mcq) {
    final (lo, hi) = switch (kind) { '2by1' => (3, 9), '4by1' => (3, 9), _ => (12, 48) };
    final d = rng.range(lo, hi);
    final (qlo, qhi) = switch (kind) { '2by1' => (4, 99 ~/ d), '4by1' => (12, 999 ~/ d), _ => (12, 999 ~/ d) };
    final q = rng.range(qlo, qhi);
    final leftover = rng.chance(0.35);
    final r = leftover ? rng.range(1, d - 1) : 0;
    final n = q * d + r;
    if (leftover) {
      return _numQ(this, rng, 4, skillId, mcq,
          '${_n(n)} sweets are packed in boxes of $d. How many sweets are left over after filling as many boxes as possible?', r, [
        _e('gave-quotient', q),
        _e('remainder-too-big', r + d),
        _e('off-by-one', r + 1),
      ], '${_n(n)} = $d × ${_n(q)} + $r, so $r sweets are left over.', 45000);
    }
    final prompt = rng.pick([
      '${_n(n)} rupees are shared equally among $d children. How much does each child get?',
      '${_n(n)} chairs are arranged in $d equal rows. How many chairs are there in each row?',
      'A farmer packs ${_n(n)} eggs into trays of $d. How many trays does he fill?',
    ]);
    final z = droppedZero(q);
    return _numQ(this, rng, 4, skillId, mcq, prompt, q, [
      if (z != null) _e('quotient-zero', z),
      _e('wrong-operation', n * d),
      _e('off-by-one', q + 1),
      _e('off-by-one', q - 1),
    ], 'Equal sharing: divide. ${_n(n)} ÷ $d = ${_n(q)}', 45000);
  }
}

// ---------------------------------------------------------------- round and estimate

class Rounding extends Template {
  const Rounding();

  @override
  String get id => 'whole.round';
  @override
  String get title => 'Round and estimate';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Round a 2-digit number to the nearest 10',
        2: 'Estimate a sum or difference by rounding to the nearest 10',
        3: 'Round to the nearest 100 or 1,000',
        4: 'Word problems: about how many?',
      };

  static int round(int n, int to) => (n + to ~/ 2) ~/ to * to;
  static int other(int n, int to) => round(n, to) == n ~/ to * to ? n ~/ to * to + to : n ~/ to * to;

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    if (level == 1) {
      var n = rng.range(11, 99);
      if (n % 10 == 0) n++;
      final ans = round(n, 10);
      return _numQ(this, rng, level, skillId, mcq, 'Round $n to the nearest 10.', ans, [
        _e('rounded-wrong-way', other(n, 10)),
        _e('other', n),
      ], '$n is between ${n ~/ 10 * 10} and ${n ~/ 10 * 10 + 10}. ${n % 10 >= 5 ? 'The ones digit is 5 or more: round up' : 'The ones digit is less than 5: round down'} to $ans.', 6000);
    }
    if (level == 2) {
      int pick() {
        var x = rng.range(12, 89);
        if (x % 10 == 0) x++;
        return x;
      }

      var a = pick(), b = pick();
      final add = rng.nextBool();
      if (!add && b > a) (a, b) = (b, a);
      if (!add && round(a, 10) == round(b, 10)) a = (a + 20).clamp(12, 99);
      final ra = round(a, 10), rb = round(b, 10);
      final ans = add ? ra + rb : ra - rb;
      final exact = add ? a + b : a - b;
      return _numQ(this, rng, level, skillId, mcq, 'Estimate $a ${add ? '+' : minus} $b by rounding each number to the nearest 10.', ans, [
        _e('exact-not-estimate', exact),
        _e('rounded-wrong-way', add ? other(a, 10) + rb : other(a, 10) - rb),
        _e('rounded-wrong-way', add ? ra + other(b, 10) : ra - other(b, 10)),
      ], '$a is about $ra and $b is about $rb, so the estimate is $ra ${add ? '+' : minus} $rb = $ans.', 15000);
    }
    if (level == 3) {
      final to = rng.chance(0.6) ? 100 : 1000;
      var n = rng.range(to == 100 ? 120 : 1200, 9899);
      if (n % to == 0) n += to ~/ 4;
      final ans = round(n, to);
      return _numQ(this, rng, level, skillId, mcq, 'Round ${_n(n)} to the nearest ${_n(to)}.', ans, [
        _e('rounded-wrong-way', other(n, to)),
        _e('rounded-wrong-place', round(n, to == 100 ? 10 : 100)),
        _e('rounded-wrong-place', round(n, to * 10)),
      ], 'Look at the digit after the ${to == 100 ? 'hundreds' : 'thousands'} place: ${n % to >= to ~/ 2 ? '5 or more, round up' : 'less than 5, round down'}. ${_n(ans)}', 15000);
    }
    int pick() {
      var x = rng.range(1100, 8900);
      if (x % 100 == 0) x += 37;
      return x;
    }

    var a = pick(), b = pick();
    final add = rng.nextBool();
    if (!add && b > a) (a, b) = (b, a);
    if (!add && round(a, 100) == round(b, 100)) a += 500;
    final ra = round(a, 100), rb = round(b, 100);
    final ans = add ? ra + rb : ra - rb;
    final prompt = add
        ? 'A shop sold ${_n(a)} pencils in June and ${_n(b)} in July. About how many pencils did it sell in all? Round each number to the nearest 100.'
        : 'A stadium has ${_n(a)} seats. ${_n(b)} tickets are sold. About how many seats are still empty? Round each number to the nearest 100.';
    return _numQ(this, rng, level, skillId, mcq, prompt, ans, [
      _e('exact-not-estimate', add ? a + b : a - b),
      _e('rounded-wrong-place', add ? round(a, 1000) + round(b, 1000) : round(a, 1000) - round(b, 1000)),
      _e('rounded-wrong-place', add ? round(a, 10) + round(b, 10) : round(a, 10) - round(b, 10)),
    ], '${_n(a)} ≈ ${_n(ra)} and ${_n(b)} ≈ ${_n(rb)}, so about ${_n(ans)}.', 40000);
  }
}

// ---------------------------------------------------------------- factors, multiples, LCM

int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);

class FactorsMultiples extends Template {
  const FactorsMultiples();

  @override
  String get id => 'whole.factors';
  @override
  String get title => 'Factors, multiples and LCM';
  @override
  int get minLevel => 1;
  @override
  int get maxLevel => 4;
  @override
  Map<int, String> get levelMeaning => const {
        1: 'Is it a factor? Is it a multiple?',
        2: 'Pick the factor or the multiple from four numbers',
        3: 'Find the LCM of two numbers',
        4: 'Word problems: when do they meet again?',
      };

  @override
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false}) {
    if (level == 1) {
      final f = rng.range(2, 12);
      final k = rng.range(2, 9);
      final m = f * k;
      final kind = rng.nextInt(4);
      // 0: factor (yes), 1: multiple (yes), 2: swapped words (no), 3: not a factor (no)
      late String prompt, why;
      late bool yes;
      String? trap;
      switch (kind) {
        case 0:
          prompt = 'Is $f a factor of $m?';
          yes = true;
          why = '$m ÷ $f = $k exactly, so $f is a factor of $m.';
        case 1:
          prompt = 'Is $m a multiple of $f?';
          yes = true;
          why = '$f × $k = $m, so $m is a multiple of $f.';
        case 2:
          prompt = rng.nextBool() ? 'Is $m a factor of $f?' : 'Is $f a multiple of $m?';
          yes = false;
          trap = 'factor-multiple-mixup';
          why = 'A factor is not bigger than the number. $f is a factor of $m, and $m is a multiple of $f.';
        default:
          var g = rng.range(2, 12);
          while (m % g == 0) {
            g = rng.range(2, 12);
          }
          prompt = 'Is $g a factor of $m?';
          yes = false;
          why = '$m ÷ $g leaves a remainder, so $g is not a factor of $m.';
      }
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: 8000,
        prompt: prompt,
        answerKey: yes ? 'yes' : 'no',
        choices: [
          Choice(key: 'yes', label: 'Yes', error: yes ? null : (trap ?? 'other')),
          Choice(key: 'no', label: 'No', error: yes ? 'other' : null),
        ],
        shuffle: false,
        explanation: why,
      );
    }
    if (level == 2) {
      final askFactor = rng.nextBool();
      if (askFactor) {
        final n = rng.pick(const [12, 18, 20, 24, 28, 30, 32, 36, 40, 42, 45, 48]);
        final factors = [for (var i = 2; i < n; i++) if (n % i == 0) i];
        final right = rng.pick(factors);
        final wrong = <int>{};
        wrong.add(n * 2); // a multiple, not a factor
        while (wrong.length < 3) {
          final x = rng.range(2, n - 1);
          if (n % x != 0) wrong.add(x);
        }
        return choiceQuestion(
          templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: 12000,
          prompt: 'Which of these is a factor of $n?',
          answerKey: '$right',
          choices: [
            Choice(key: '$right', label: '$right'),
            for (final w in wrong) Choice(key: '$w', label: _n(w), error: w == n * 2 ? 'factor-multiple-mixup' : 'other'),
          ],
          explanation: '$n ÷ $right = ${n ~/ right} exactly.',
        );
      }
      final f = rng.range(3, 12);
      final right = f * rng.range(3, 12);
      final wrong = <int>{};
      if (f >= 4) {
        final divisors = [for (var i = 2; i < f; i++) if (f % i == 0) i];
        if (divisors.isNotEmpty) wrong.add(rng.pick(divisors)); // a factor, not a multiple
      }
      while (wrong.length < 3) {
        final x = right + rng.range(-5, 5);
        if (x > f && x % f != 0) wrong.add(x);
      }
      return choiceQuestion(
        templateId: id, skillId: skillId, level: level, rng: rng, expectedMs: 12000,
        prompt: 'Which of these is a multiple of $f?',
        answerKey: '$right',
        choices: [
          Choice(key: '$right', label: '$right'),
          for (final w in wrong) Choice(key: '$w', label: '$w', error: w < f ? 'factor-multiple-mixup' : 'other'),
        ],
        explanation: '$f × ${right ~/ f} = $right.',
      );
    }
    // LCM: pairs that share a factor most of the time, so LCM < product.
    late int a, b;
    do {
      a = rng.range(2, 15);
      b = rng.range(2, 15);
    } while (a == b || (rng.chance(0.75) && _gcd(a, b) == 1));
    final g = _gcd(a, b);
    final l = a * b ~/ g;
    final errors = [_e('lcm-product', a * b), if (g > 1) _e('gave-hcf', g), _e('wrong-operation', a + b)];
    if (level == 3) {
      return _numQ(this, rng, level, skillId, mcq, 'What is the LCM of $a and $b?', l, errors,
          'Multiples of $a: ${[for (var i = 1; i <= l ~/ a; i++) a * i].join(', ')}. The first one that $b also divides is $l.', 20000);
    }
    final prompt = rng.pick([
      'Two bells ring every $a minutes and every $b minutes. They ring together now. After how many minutes will they ring together again?',
      'Two lights blink every $a seconds and every $b seconds. They blink together now. After how many seconds will they blink together again?',
      'Kavi visits the library every $a days and Mala every $b days. They met there today. In how many days will they meet there again?',
    ]);
    return _numQ(this, rng, level, skillId, mcq, prompt, l, errors, 'Together again at the LCM of $a and $b: $l.', 40000);
  }
}

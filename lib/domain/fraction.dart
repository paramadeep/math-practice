/// An exact rational number, always stored in lowest terms with a positive
/// denominator. Integers are fractions with denominator 1.
class Fraction implements Comparable<Fraction> {
  factory Fraction(int numerator, [int denominator = 1]) {
    if (denominator == 0) throw ArgumentError('denominator is 0');
    if (denominator < 0) {
      numerator = -numerator;
      denominator = -denominator;
    }
    final g = gcd(numerator.abs(), denominator);
    return Fraction._(numerator ~/ g, denominator ~/ g);
  }

  const Fraction._(this.num, this.den);

  /// [whole] and [num]/[den] as a mixed number, e.g. mixed(2, 1, 3) = 7/3.
  /// A negative [whole] makes the whole value negative.
  factory Fraction.mixed(int whole, int num, int den) {
    final sign = whole < 0 ? -1 : 1;
    return Fraction(sign * (whole.abs() * den + num), den);
  }

  static const zero = Fraction._(0, 1);
  static const one = Fraction._(1, 1);

  final int num;
  final int den;

  bool get isInteger => den == 1;
  bool get isNegative => num < 0;

  /// True for values like 7/3 that can be written as a mixed number.
  bool get isImproperNonInteger => !isInteger && num.abs() > den;

  /// Whole part, truncated toward zero: 7/3 -> 2, -7/3 -> -2.
  int get whole => num ~/ den;

  Fraction get abs => Fraction._(num.abs(), den);
  Fraction get reciprocal => Fraction(den, num);

  Fraction operator +(Fraction o) => Fraction(num * o.den + o.num * den, den * o.den);
  Fraction operator -(Fraction o) => Fraction(num * o.den - o.num * den, den * o.den);
  Fraction operator *(Fraction o) => Fraction(num * o.num, den * o.den);
  Fraction operator /(Fraction o) => Fraction(num * o.den, den * o.num);
  Fraction operator -() => Fraction._(-num, den);

  bool operator <(Fraction o) => compareTo(o) < 0;
  bool operator >(Fraction o) => compareTo(o) > 0;
  bool operator <=(Fraction o) => compareTo(o) <= 0;
  bool operator >=(Fraction o) => compareTo(o) >= 0;

  @override
  int compareTo(Fraction o) => (num * o.den).compareTo(o.num * den);

  @override
  bool operator ==(Object other) => other is Fraction && other.num == num && other.den == den;

  @override
  int get hashCode => Object.hash(num, den);

  /// Canonical plain text: "3/4", "-2", "17/12".
  String get key => den == 1 ? '$num' : '$num/$den';

  /// Prompt markup (see [markup]): improper form unless [mixed] is true.
  String markup({bool mixed = false}) => fractionMarkup(num, den, mixed: mixed);

  @override
  String toString() => key;
}

int gcd(int a, int b) {
  a = a.abs();
  b = b.abs();
  while (b != 0) {
    final t = a % b;
    a = b;
    b = t;
  }
  return a == 0 ? 1 : a;
}

int lcm(int a, int b) => (a ~/ gcd(a, b)) * b;

/// Minus sign used in everything a student reads.
const minus = '−';

/// Shows an integer with a real minus sign: -7 -> "−7".
String showInt(int n) => n < 0 ? '$minus${groupDigits(-n)}' : groupDigits(n);

/// 4732 -> "4,732"; 123456 -> "1,23,456" (Indian grouping, as in the textbooks).
String groupDigits(int n) {
  final s = '$n';
  if (s.length <= 3) return s;
  final head = s.substring(0, s.length - 3);
  final groups = <String>[];
  for (var end = head.length; end > 0; end -= 2) {
    groups.insert(0, head.substring(end - 2 < 0 ? 0 : end - 2, end));
  }
  return '${groups.join(',')},${s.substring(s.length - 3)}';
}

/// Shows an integer that follows an operator, bracketed when negative:
/// "5 + (−3)".
String showOperand(int n) => n < 0 ? '($minus${-n})' : '$n';

/// Markup for a fraction written exactly as given (not reduced).
///
/// Prompt markup: `{3/4}` is a stacked fraction, `{2 1/3}` a mixed number,
/// `{-3/4}` a negative fraction, `{?/8}` has a blank numerator.
/// Whole numbers are plain text.
String fractionMarkup(int num, int den, {bool mixed = false}) {
  if (den < 0) {
    num = -num;
    den = -den;
  }
  if (den == 1) return showInt(num);
  final sign = num < 0 ? '-' : '';
  final n = num.abs();
  if (mixed && n > den) {
    final w = n ~/ den;
    final r = n % den;
    if (r == 0) return showInt(num < 0 ? -w : w);
    return '{$sign$w $r/$den}';
  }
  return '{$sign$n/$den}';
}

/// Markup for a mixed number given by parts: mixedMarkup(2, 1, 3) = "{2 1/3}".
String mixedMarkup(int whole, int num, int den) => num == 0 ? showInt(whole) : '{$whole $num/$den}';

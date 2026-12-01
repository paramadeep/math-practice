import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/fraction.dart';

void main() {
  test('normalises sign and lowest terms', () {
    expect(Fraction(6, 8), Fraction(3, 4));
    expect(Fraction(3, -4).key, '-3/4');
    expect(Fraction(8, 4).key, '2');
    expect(Fraction.mixed(2, 1, 3), Fraction(7, 3));
    expect(Fraction.mixed(-2, 1, 3), Fraction(-7, 3));
  });

  test('arithmetic', () {
    expect(Fraction(3, 4) + Fraction(1, 6), Fraction(11, 12));
    expect(Fraction(5, 6) - Fraction(1, 3), Fraction(1, 2));
    expect(Fraction(2, 3) * Fraction(3, 4), Fraction(1, 2));
    expect(Fraction(3, 4) / Fraction(3), Fraction(1, 4));
    expect(Fraction(2, 3) > Fraction(3, 5), isTrue);
  });

  test('markup', () {
    expect(Fraction(7, 3).markup(), '{7/3}');
    expect(Fraction(7, 3).markup(mixed: true), '{2 1/3}');
    expect(Fraction(-7, 3).markup(mixed: true), '{-2 1/3}');
    expect(Fraction(-4).markup(), '−4');
    expect(fractionMarkup(6, 8), '{6/8}');
  });

  test('big numbers are grouped as in the textbooks', () {
    expect(showInt(999), '999');
    expect(showInt(4732), '4,732');
    expect(showInt(45732), '45,732');
    expect(showInt(123456), '1,23,456');
    expect(showInt(-1000), '${minus}1,000');
  });
}

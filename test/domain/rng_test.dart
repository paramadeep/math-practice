import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/rng.dart';

// Reference values come from the JavaScript Mulberry32 and FNV-1a
// (Math.imul). Run on the Web too: flutter test --platform chrome test/domain/rng_test.dart
void main() {
  test('Mulberry32 matches the JavaScript reference', () {
    final r = Rng(42);
    expect([for (var i = 0; i < 5; i++) r.nextUint32()], [2581720956, 1925393290, 3661312704, 2876485805, 750819978]);
    final r2 = Rng(0xFFFFFFFF);
    expect([for (var i = 0; i < 3; i++) r2.nextUint32()], [3850105811, 813802916, 3073704848]);
  });

  test('FNV-1a matches the JavaScript reference', () {
    expect(fnv1a32('mathme'), 2350946969);
    expect(fnv1a32('daily:2026-12-01'), 151134310);
  });

  test('same seed, same sequence; ranges stay in bounds', () {
    final a = Rng.fromString('session:x:1'), b = Rng.fromString('session:x:1');
    for (var i = 0; i < 1000; i++) {
      final v = a.range(-5, 5);
      expect(v, b.range(-5, 5));
      expect(v, inInclusiveRange(-5, 5));
    }
  });

  test('nextInt is roughly uniform', () {
    final r = Rng(7);
    final counts = List.filled(6, 0);
    for (var i = 0; i < 60000; i++) {
      counts[r.nextInt(6)]++;
    }
    for (final c in counts) {
      expect(c, inInclusiveRange(9500, 10500));
    }
  });
}

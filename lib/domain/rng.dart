import 'dart:convert';

/// Seeded random numbers that never change.
///
/// We do not use `dart:math` `Random(seed)`: its docs say the stream "can
/// change between releases of the library", which would silently change
/// every replayed session and the shared daily challenge.
///
/// This is Mulberry32. All maths stays inside 32 bits, so the Dart VM and the
/// Web (JavaScript numbers) produce exactly the same sequence.
class Rng {
  Rng(int seed) : _state = seed & 0xffffffff;

  /// Seeds from any text, e.g. `'session:<id>:3'`.
  factory Rng.fromString(String text) => Rng(fnv1a32(text));

  int _state;

  /// Next value in 0..2^32-1.
  int nextUint32() {
    _state = (_state + 0x6D2B79F5) & 0xffffffff;
    var t = _state;
    t = imul32(t ^ (t >>> 15), t | 1);
    t = (t ^ ((t + imul32(t ^ (t >>> 7), t | 61)) & 0xffffffff)) & 0xffffffff;
    return (t ^ (t >>> 14)) & 0xffffffff;
  }

  /// Uniform int in 0..max-1 (no modulo bias).
  int nextInt(int max) {
    if (max <= 0) throw ArgumentError.value(max, 'max', 'must be > 0');
    const range = 0x100000000;
    final limit = range - (range % max);
    while (true) {
      final r = nextUint32();
      if (r < limit) return r % max;
    }
  }

  /// Uniform int in min..max (both inclusive).
  int range(int min, int max) => min + nextInt(max - min + 1);

  double nextDouble() => nextUint32() / 0x100000000;

  bool chance(double p) => nextDouble() < p;

  bool nextBool() => nextUint32() & 1 == 1;

  T pick<T>(List<T> items) => items[nextInt(items.length)];

  /// Fisher-Yates shuffle, in place.
  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = items[i];
      items[i] = items[j];
      items[j] = tmp;
    }
  }
}

/// 32-bit multiply (like JavaScript `Math.imul`), exact on the VM and the Web.
int imul32(int a, int b) {
  a &= 0xffffffff;
  b &= 0xffffffff;
  final aHi = a >>> 16, aLo = a & 0xffff;
  final bHi = b >>> 16, bLo = b & 0xffff;
  final mid = ((aHi * bLo + aLo * bHi) & 0xffff) << 16;
  return (aLo * bLo + mid) & 0xffffffff;
}

/// FNV-1a 32-bit hash of the UTF-8 bytes of [text].
int fnv1a32(String text) {
  var h = 0x811c9dc5;
  for (final byte in utf8.encode(text)) {
    h = imul32(h ^ byte, 0x01000193);
  }
  return h;
}

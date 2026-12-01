import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/mastery.dart';
import 'package:mathme/domain/rng.dart';

final t0 = DateTime(2026, 12, 1, 10);

List<AttemptFact> block(int n, int level, {double msFactor = 1.0, bool correct = true, int day = 0}) => [
      for (var i = 0; i < n; i++)
        AttemptFact(
          skillId: 's',
          level: level,
          correct: correct,
          ms: (9000 * msFactor).round(),
          expectedMs: 9000,
          at: t0.add(Duration(days: day, seconds: i)),
        ),
    ];

int levelOf(List<AttemptFact> a, {int days = 0}) =>
    const MasteryModel().standing('s', a, t0.add(Duration(days: days, hours: 1))).level;

void main() {
  test('levels match the evidence (cases from the plan review)', () {
    expect(levelOf(block(30, 2)), 2);
    expect(levelOf(block(30, 5)), 5);
    expect(levelOf(block(30, 1, msFactor: 0.1)), 1);
    expect(levelOf(block(30, 2, msFactor: 0.1)), 2);
    expect(levelOf(block(30, 1, msFactor: 2)), 0, reason: 'L1 recall must be fast');
  });

  test('a few lucky answers are not enough', () {
    expect(levelOf(block(3, 5)), 0);
  });

  test('levels fade without practice; the peak stays', () {
    final a = block(30, 2);
    expect(levelOf(a, days: 21), 2);
    final later = const MasteryModel().standing('s', a, t0.add(const Duration(days: 49)));
    expect(later.level, 0);
    expect(later.peakLevel, 2);
    expect(later.faded, isTrue);
  });

  test('one bad session does not wipe a held level', () {
    final a = [...block(20, 3), ...block(2, 3, day: 1), ...block(8, 3, correct: false, day: 1)];
    expect(levelOf(a, days: 1), 3);
  });

  test('confidence grows with recent evidence', () {
    final now = t0.add(const Duration(hours: 1));
    final few = const MasteryModel().standing('s', block(8, 2), now);
    final many = const MasteryModel().standing('s', block(30, 2), now);
    expect(many.confidence, greaterThan(few.confidence));
  });

  test('recovers the level of simulated students', () {
    final rng = Rng(7);
    double p(int trueLevel, int itemLevel) => itemLevel <= trueLevel ? 0.92 : (itemLevel == trueLevel + 1 ? 0.35 : 0.1);
    for (var trueLevel = 0; trueLevel <= 5; trueLevel++) {
      for (var s = 0; s < 10; s++) {
        final a = <AttemptFact>[
          for (var l = 1; l <= 5; l++)
            for (var i = 0; i < 40; i++)
              AttemptFact(skillId: 's', level: l, correct: rng.nextDouble() < p(trueLevel, l), ms: 4000, expectedMs: 9000, at: t0),
        ];
        expect(const MasteryModel().standing('s', a, t0).level, trueLevel);
      }
    }
  });

  test('error profile counts recent mistakes', () {
    final a = [
      for (var i = 0; i < 3; i++)
        AttemptFact(skillId: 's', level: 2, correct: false, ms: 1, expectedMs: 9000, at: t0, error: 'add-across'),
      AttemptFact(skillId: 's', level: 2, correct: false, ms: 1, expectedMs: 9000, at: t0, error: 'unsimplified'),
    ];
    expect(const MasteryModel().standing('s', a, t0).recentErrors, {'add-across': 3, 'unsimplified': 1});
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/mastery.dart';
import 'package:mathme/domain/path.dart';

import 'curriculum_test.dart' show loadFromDisk;

void main() {
  final c = loadFromDisk();
  final path = PathEngine(c);
  const g6t3 = LearnerPlace(board: 'tn', grade: 6, term: 3);
  final now = DateTime(2027, 1, 20);

  test('prerequisites outrank the skills that depend on them', () {
    expect(path.reach('tn.g6.t3.fractions.equivalent'), greaterThan(path.reach('tn.g6.t3.fractions.divide')));
    expect(path.reach('tn.g6.t3.integers.represent'), greaterThan(path.reach('tn.g6.t3.integers.order')));
    final recs = path.recommend(g6t3, {}, now, limit: 50);
    final ids = recs.map((r) => r.skill.id).toList();
    expect(ids.indexOf('tn.g6.t3.fractions.equivalent'), lessThan(ids.indexOf('tn.g6.t3.fractions.divide')));
    expect(ids.first, startsWith('base.facts.mul'));
  });

  test('later terms are "get ahead", other boards never appear', () {
    const g6t2 = LearnerPlace(board: 'tn', grade: 6, term: 2);
    final recs = path.recommend(g6t2, {}, now, limit: 50);
    final fractions = recs.firstWhere((r) => r.skill.id == 'tn.g6.t3.fractions.compare');
    expect(fractions.kind, RecKind.ahead);
    expect(recs.where((r) => r.skill.id.startsWith('nios.')), isEmpty);
  });

  test('held skills are not gaps; reviews come due', () {
    final held = Standing(
      skillId: 'base.facts.mul',
      level: 2,
      peakLevel: 2,
      confidence: 0.9,
      levels: const [],
      attempts: 40,
      lastPractised: now.subtract(const Duration(days: 4)),
      practiceDays: 2,
      recentErrors: const {},
    );
    final recs = path.recommend(g6t3, {'base.facts.mul': held}, now, limit: 50);
    final mul = recs.where((r) => r.skill.id == 'base.facts.mul').single;
    expect(mul.kind, RecKind.review);
  });

  test('prerequisite gaps are reported, not locked', () {
    expect(path.prerequisiteGaps(c.skills['tn.g6.t3.fractions.divide']!, {}).map((s) => s.id), ['tn.g6.t3.fractions.multiply']);
  });
}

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

  group('young learners: number facts start when school teaches them', () {
    Map<String, Recommendation> recsFor(LearnerPlace p) => {for (final r in path.recommend(p, {}, now, limit: 100)) r.skill.id: r};

    test('Grade 1 Term I: addition is coming up, tables are not shown', () {
      final recs = recsFor(const LearnerPlace(board: 'tn', grade: 1, term: 1));
      expect(recs['base.facts.add']!.kind, RecKind.ahead);
      expect(recs['base.facts.add']!.reason, contains('Term II'));
      expect(recs.keys, isNot(contains('base.facts.mul')));
      expect(recs.keys, isNot(contains('base.facts.div')));
    });

    test('Grade 1 Term II: addition is a gap with target L1', () {
      const p = LearnerPlace(board: 'tn', grade: 1, term: 2);
      final recs = recsFor(p);
      expect(recs['base.facts.add']!.kind, RecKind.gap);
      expect(recs['base.facts.add']!.reason, startsWith('Target L1'));
      expect(targetFor(c.skills['base.facts.add']!, p), 1);
      expect(recs['base.facts.sub']!.kind, RecKind.ahead);
    });

    test('Grade 3 Term II: tables are a gap, division is coming up', () {
      final recs = recsFor(const LearnerPlace(board: 'tn', grade: 3, term: 2));
      expect(recs['base.facts.mul']!.kind, RecKind.gap);
      expect(recs['base.facts.add']!.reason, startsWith('Target L2'));
      expect(recs['base.facts.div']!.kind, RecKind.ahead);
    });

    test('NIOS Level B: all facts are taught; only NIOS chapters appear', () {
      final recs = recsFor(const LearnerPlace(board: 'nios', grade: 5, term: 0));
      for (final op in ['add', 'sub', 'mul', 'div']) {
        expect(recs['base.facts.$op']!.kind, RecKind.gap);
        expect(recs['base.facts.$op']!.reason, startsWith('Target L2'));
      }
      expect(recs.keys.where((id) => id.startsWith('tn.')), isEmpty);
    });
  });

  test('skills from earlier grades start at their target, as a quick check', () {
    const g4t2 = LearnerPlace(board: 'tn', grade: 4, term: 2);
    final g3add = c.skills['tn.g3.t1.numbers.add']!;
    final g4mul = c.skills['tn.g4.t2.numbers.multiply']!;
    expect(path.startLevel(g3add, Standing.empty(g3add.id), g4t2), 3);
    expect(path.startLevel(g4mul, Standing.empty(g4mul.id), g4t2), 1); // this term: from the start
    expect(path.startLevel(c.skills['base.facts.mul']!, Standing.empty('base.facts.mul'), g4t2), 2);
    expect(path.startLevel(g3add, Standing.empty(g3add.id)), 1); // no place: from the start
  });

  test('prerequisite gaps are reported, not locked', () {
    expect(path.prerequisiteGaps(c.skills['tn.g6.t3.fractions.divide']!, {}).map((s) => s.id), ['tn.g6.t3.fractions.multiply']);
  });
}

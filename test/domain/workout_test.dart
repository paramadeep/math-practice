import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/mastery.dart';
import 'package:mathme/domain/path.dart';
import 'package:mathme/domain/session.dart';
import 'package:mathme/domain/templates/registry.dart';
import 'package:mathme/domain/workout.dart';

import 'curriculum_test.dart' show loadFromDisk;

void main() {
  final c = loadFromDisk();
  final planner = WorkoutPlanner(PathEngine(c), templateById);
  const g6t3 = LearnerPlace(board: 'tn', grade: 6, term: 3);
  final now = DateTime(2027, 1, 20, 17);

  Duration total(List<WorkoutPart> parts) => parts.fold(Duration.zero, (sum, p) => sum + p.length);

  Standing practised(String id, {required int level, required DateTime at, int days = 1}) => Standing(
        skillId: id,
        level: level,
        peakLevel: level,
        confidence: 0.6,
        levels: const [],
        attempts: 20,
        lastPractised: at,
        practiceDays: days,
        recentErrors: const {},
      );

  group('planner', () {
    test('a workout is 10 minutes: warm-up, practice, challenge', () {
      final parts = planner.plan(g6t3, {}, now);
      expect(parts.map((p) => p.kind), [PartKind.warmup, PartKind.main, PartKind.challenge]);
      expect(total(parts), const Duration(minutes: 10));
      final main = parts[1];
      expect(main.skills, hasLength(2));
      for (final s in main.skills) {
        expect(main.startLevels[s.id], greaterThanOrEqualTo(1)); // one above L0, or the skill's first level
      }
      expect(parts.first.mcq, isTrue); // warm-up: tap answers
    });

    test('facts are the warm-up; practice goes to chapter skills', () {
      final parts = planner.plan(const LearnerPlace(board: 'tn', grade: 4, term: 2), {}, now);
      expect(parts.first.kind, PartKind.warmup);
      final main = parts.firstWhere((p) => p.kind == PartKind.main);
      expect(main.skills.where((s) => s.isFoundation), isEmpty);
      // Earlier-grade skills start at their target: a quick check.
      for (final s in main.skills) {
        if (s.chapter.grade < 4) expect(main.startLevels[s.id], s.targetLevel);
      }
    });

    test('the challenge is harder than where practice starts', () {
      // A new Grade 4 learner: earlier-grade skills start with a quick check
      // at their target, so the challenge goes above that.
      final parts = planner.plan(const LearnerPlace(board: 'tn', grade: 4, term: 2), {}, now);
      final main = parts.firstWhere((p) => p.kind == PartKind.main);
      final challenge = parts.firstWhere((p) => p.kind == PartKind.challenge);
      final s = challenge.skills.single;
      final start = main.startLevels[s.id] ?? PathEngine(c).startLevel(s, Standing.empty(s.id), const LearnerPlace(board: 'tn', grade: 4, term: 2));
      expect(challenge.startLevels[s.id], start + 1);
    });

    test('back-to-back workouts practise different skills', () {
      final first = planner.plan(g6t3, {}, now).firstWhere((p) => p.kind == PartKind.main).skills;
      final after = {
        for (final s in first) s.id: practised(s.id, level: 0, at: now.subtract(const Duration(minutes: 5))),
      };
      final second = planner.plan(g6t3, after, now).firstWhere((p) => p.kind == PartKind.main).skills;
      expect(second.map((s) => s.id).toSet().intersection(first.map((s) => s.id).toSet()), isEmpty);
    });

    test('skills due for review get a review part', () {
      final st = {'base.facts.mul': practised('base.facts.mul', level: 2, at: now.subtract(const Duration(days: 4)), days: 2)};
      final parts = planner.plan(g6t3, st, now);
      final review = parts.firstWhere((p) => p.kind == PartKind.review);
      expect(review.skills.map((s) => s.id), contains('base.facts.mul'));
      expect(review.startLevels['base.facts.mul'], 2);
      expect(total(parts), const Duration(minutes: 10));
    });

    test('Grade 1 Term I: no facts to warm up with; addition is coming up', () {
      final parts = planner.plan(const LearnerPlace(board: 'tn', grade: 1, term: 1), {}, now);
      expect(parts.map((p) => p.kind), isNot(contains(PartKind.warmup)));
      final main = parts.firstWhere((p) => p.kind == PartKind.main);
      expect(main.skills.map((s) => s.id), contains('base.facts.add'));
      expect(total(parts), const Duration(minutes: 10));
    });

    test('a skill at target is pushed to its next level', () {
      final s = c.skills['tn.g6.t3.fractions.equivalent']!;
      final st = {s.id: practised(s.id, level: 3, at: now.subtract(const Duration(hours: 5)), days: 1)};
      final recs = PathEngine(c).recommend(g6t3, st, now, limit: 100);
      final r = recs.firstWhere((r) => r.skill.id == s.id);
      expect(r.kind, RecKind.stretch);
      expect(r.reason, contains('L4'));
    });
  });

  group('runner', () {
    test('a workout moves through its parts by time and ends on time', () {
      final parts = planner.plan(g6t3, {}, now);
      final r = SessionRunner(SessionConfig.workout(parts), 'seed', templateById);
      r.next(elapsed: Duration.zero);
      expect(r.part!.kind, PartKind.warmup);
      r.next(elapsed: const Duration(seconds: 100));
      expect(r.part!.kind, PartKind.main);
      r.next(elapsed: const Duration(seconds: 590));
      expect(r.part!.kind, PartKind.challenge);
      expect(r.isDone(const Duration(seconds: 599)), isFalse);
      expect(r.isDone(const Duration(minutes: 10)), isTrue);
    });

    test('workout practice takes turns between its skills', () {
      final parts = planner.plan(g6t3, {}, now);
      final main = parts.firstWhere((p) => p.kind == PartKind.main);
      final r = SessionRunner(SessionConfig.workout(parts), 'seed', templateById);
      final asked = [for (var i = 0; i < 6; i++) r.next(elapsed: const Duration(seconds: 200)).skillId];
      expect(asked.toSet(), main.skills.map((s) => s.id).toSet());
    });

    test('levels move per skill within a workout part', () {
      // Facts held, so practice is on skills with room above their start.
      final held = {
        for (final s in c.foundations.skills) s.id: practised(s.id, level: 2, at: now.subtract(const Duration(hours: 3))),
      };
      final parts = planner.plan(g6t3, held, now);
      final main = parts.firstWhere((p) => p.kind == PartKind.main);
      final skill = main.skills.firstWhere((s) => main.startLevels[s.id]! < s.maxLevel);
      final r = SessionRunner(SessionConfig.workout(parts), 'seed', templateById);
      const t = Duration(seconds: 200);
      final key = SessionRunner.levelKey(PartKind.main, skill.id);
      final before = r.levels[key]!;
      var right = 0;
      for (var i = 0; i < 40 && right < 3; i++) {
        final q = r.next(elapsed: t);
        if (q.skillId != skill.id) continue;
        r.record(q, correct: true, ms: 500);
        right++;
      }
      expect(right, 3);
      expect(r.levels[key], before + 1);
    });

    test('never asks the same question twice in a session', () {
      final add = c.skills['base.facts.add']!;
      final r = SessionRunner(SessionConfig.quick([add], 1), 'seed', templateById);
      final keys = [for (var i = 0; i < 60; i++) questionKey(r.next())];
      expect(keys.toSet().length, keys.length);
    });

    test('avoids questions from recent sessions when it can', () {
      final s = c.skills['tn.g6.t3.fractions.add-sub']!;
      final first = SessionRunner(SessionConfig.practice(s, 1, templateById), 'yesterday', templateById);
      final asked = {for (var i = 0; i < 30; i++) first.next()}.map((q) => recentKey(q.templateId, q.prompt)).toSet();
      final second = SessionRunner(SessionConfig.practice(s, 1, templateById), 'yesterday', templateById, avoid: asked);
      for (var i = 0; i < 20; i++) {
        final q = second.next();
        expect(asked, isNot(contains(recentKey(q.templateId, q.prompt))));
      }
    });
  });
}

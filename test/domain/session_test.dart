import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/session.dart';
import 'package:mathme/domain/templates/registry.dart';

import 'curriculum_test.dart' show loadFromDisk;

void main() {
  final c = loadFromDisk();
  final skill = c.skills['tn.g6.t3.fractions.add-sub']!;

  test('practice starts one level above the level held', () {
    expect(SessionConfig.practice(skill, 0, templateById).startLevels[skill.id], 1);
    expect(SessionConfig.practice(skill, 2, templateById).startLevels[skill.id], 3);
    expect(SessionConfig.practice(skill, 4, templateById).startLevels[skill.id], 4);
  });

  test('3 fast right answers move up, 2 wrong move down', () {
    final r = SessionRunner(SessionConfig.practice(skill, 1, templateById), 'seed', templateById);
    expect(r.levels[skill.id], 2);
    for (var i = 0; i < 3; i++) {
      final q = r.next();
      r.record(q, correct: true, ms: 1000);
    }
    expect(r.levels[skill.id], 3);
    for (var i = 0; i < 2; i++) {
      final q = r.next();
      r.record(q, correct: false, ms: 1000);
    }
    expect(r.levels[skill.id], 2);
  });

  test('same seed, same questions', () {
    final a = SessionRunner(SessionConfig.practice(skill, 1, templateById), 'abc', templateById);
    final b = SessionRunner(SessionConfig.practice(skill, 1, templateById), 'abc', templateById);
    for (var i = 0; i < 5; i++) {
      expect(a.next().prompt, b.next().prompt);
    }
  });

  test('grouping skill never asks below its first level', () {
    final g = c.skills['nios.c.integers.grouping']!;
    final r = SessionRunner(SessionConfig.practice(g, 0, templateById), 's', templateById);
    expect(r.levels[g.id], 2);
    for (var i = 0; i < 6; i++) {
      final q = r.next();
      r.record(q, correct: false, ms: 1000);
    }
    expect(r.levels[g.id], 2);
  });

  test('timed sessions end on time', () {
    final f = SessionConfig.fluency(c.skills['base.facts.mul']!, templateById);
    final r = SessionRunner(f, 's', templateById);
    expect(r.isDone(const Duration(seconds: 59)), isFalse);
    expect(r.isDone(const Duration(seconds: 60)), isTrue);
  });
}

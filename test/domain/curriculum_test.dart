import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/curriculum.dart';
import 'package:mathme/domain/templates/registry.dart';

Map<String, dynamic> _read(String p) => jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;

/// [editSkills] may change the parsed skills.json before it is loaded.
Curriculum loadFromDisk({void Function(Map<String, dynamic> skillsFile)? editSkills}) {
  final skills = _read('assets/curriculum/skills.json');
  editSkills?.call(skills);
  return Curriculum.fromJson([_read('assets/curriculum/boards/tn.json'), _read('assets/curriculum/boards/nios.json')], skills);
}

void main() {
  test('curriculum files are valid', () {
    final c = loadFromDisk();
    expect(c.validate(templateById), isEmpty);
    expect(c.skills.length, greaterThanOrEqualTo(20));
  });

  test('both boards are present with chapters', () {
    final c = loadFromDisk();
    expect(c.boards.map((b) => b.id), containsAll(['tn', 'nios']));
    expect(c.chapters['tn.g6.t3.fractions']!.skills, isNotEmpty);
    expect(c.chapters['nios.c.integers']!.skills, isNotEmpty);
  });

  test('the map has Samacheer grades 1-10 and NIOS levels', () {
    final c = loadFromDisk();
    expect(c.board('tn').grades.map((g) => g.grade), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(c.board('nios').grades.map((g) => g.grade), [3, 5, 8]); // Levels A, B, C
    expect(c.chapters['tn.g1.t2.numbers']!.term, 2);
    expect(c.chapters['nios.b.fractions']!.grade, 5);
  });

  test('number facts start in the grade the textbooks teach them', () {
    final c = loadFromDisk();
    final add = c.skills['base.facts.add']!;
    final mul = c.skills['base.facts.mul']!;
    expect(add.targetAt(1, 1), isNull); // Grade 1 Term I: not yet
    expect(add.targetAt(1, 2), 1);
    expect(add.targetAt(2, 1), 1);
    expect(add.targetAt(2, 2), 2); // regrouping
    expect(add.targetAt(8, 0), 2);
    expect(mul.targetAt(2, 3), isNull);
    expect(mul.targetAt(3, 2), 1); // tables 2, 3, 4, 5 and 10
    expect(mul.targetAt(3, 0), 1); // a full-year book (NIOS Level A) counts the whole year
    expect(mul.targetAt(4, 2), 2);
  });

  test('validator checks targets by grade', () {
    List<String> problemsAfter(void Function(Map<String, dynamic> skillsFile) edit) =>
        loadFromDisk(editSkills: edit).validate(templateById);
    Map<String, dynamic> facts(Map<String, dynamic> f, String id) =>
        ((f['foundations'] as Map)['skills'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == id);
    expect(
      problemsAfter((f) => facts(f, 'base.facts.mul')['targets'] = [
            {'grade': 4, 'term': 2, 'level': 2},
            {'grade': 3, 'term': 2, 'level': 1},
          ]),
      contains(contains('school order')),
    );
    expect(
      problemsAfter((f) => facts(f, 'base.facts.mul')['targets'] = [
            {'grade': 3, 'term': 2, 'level': 1},
          ]),
      contains(contains('must equal targetLevel')),
    );
    expect(
      problemsAfter((f) {
        final chapter = (f['chapters'] as Map)['tn.g6.t3.fractions'] as Map;
        ((chapter['skills'] as List).first as Map)['targets'] = [
          {'grade': 6, 'term': 3, 'level': 3},
        ];
      }),
      contains(contains('only for number facts')),
    );
  });

  test('validator catches bad data', () {
    final c = loadFromDisk();
    final s = c.skills['tn.g6.t3.fractions.divide']!;
    s.prereqs.add('tn.g6.t3.fractions.divide');
    expect(c.validate(templateById), contains(contains('lists itself')));
  });

  test('descendants count each skill once', () {
    final c = loadFromDisk();
    final d = c.descendants('base.facts.mul');
    expect(d, contains('tn.g6.t3.fractions.divide'));
    expect(d.length, d.toSet().length);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/domain/curriculum.dart';
import 'package:mathme/domain/templates/registry.dart';

Curriculum loadFromDisk() {
  Map<String, dynamic> read(String p) => jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
  return Curriculum.fromJson(
    [read('assets/curriculum/boards/tn.json'), read('assets/curriculum/boards/nios.json')],
    read('assets/curriculum/skills.json'),
  );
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

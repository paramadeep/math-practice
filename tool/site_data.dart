// Writes docs/data.js for the project page (docs/index.html): the chapter
// lists, skills, sample questions, example workouts and practice rules.
//
//   make site
//
// Everything comes from the app's own code (templates, path engine, workout
// planner), so the page shows what the app really does.
import 'dart:convert';
import 'dart:io';

import 'package:mathme/domain/curriculum.dart';
import 'package:mathme/domain/errors.dart';
import 'package:mathme/domain/mastery.dart';
import 'package:mathme/domain/path.dart';
import 'package:mathme/domain/question.dart';
import 'package:mathme/domain/rng.dart';
import 'package:mathme/domain/session.dart';
import 'package:mathme/domain/templates/registry.dart';
import 'package:mathme/domain/templates/template.dart';
import 'package:mathme/domain/workout.dart';

const samplesPerLevel = 8;
const out = 'docs/data.js';

Map<String, dynamic> _read(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final c = Curriculum.fromJson(
    [_read('assets/curriculum/boards/tn.json'), _read('assets/curriculum/boards/nios.json')],
    _read('assets/curriculum/skills.json'),
  );
  final path = PathEngine(c);
  final planner = WorkoutPlanner(path, templateById);
  int minOf(Skill s) => SessionConfig.minLevelOf(s, templateById);

  String meaning(Skill s, int level) {
    for (final id in s.templates) {
      final m = templateById[id]!.levelMeaning[level];
      if (m != null) return m;
    }
    return '';
  }

  // Sample questions, as 4-button questions (the warm-up form), so the page
  // can mark them. Different seeds, no repeats.
  List<Map<String, Object?>> samples(Skill s, int level) {
    final list = <Map<String, Object?>>[];
    final seen = <String>{};
    final candidates = [for (final id in s.templates) templateById[id]!].where((t) => t.supports(level)).toList();
    for (var i = 0; list.length < samplesPerLevel && i < samplesPerLevel * 8; i++) {
      final rng = Rng.fromString('site:${s.id}:$level:$i');
      final Question q = rng.pick(candidates).generate(rng, level, skillId: s.id, mcq: true);
      if (!seen.add(questionKey(q))) continue;
      list.add({
        'p': q.prompt,
        'c': [for (final ch in q.choices) ch.label],
        'e': [for (final ch in q.choices) ch.error],
        'r': q.choices.indexWhere((ch) => ch.key == q.answerKey),
        'x': q.explanation,
        'ms': q.expectedMs,
      });
    }
    return list;
  }

  Map<String, Object?> skill(Skill s) {
    final min = minOf(s);
    return {
      'title': s.title,
      'summary': s.summary,
      'chapter': s.chapter.id,
      'section': s.section,
      'ref': s.ref,
      'target': s.targetLevel,
      'min': min,
      'max': s.maxLevel,
      'prereqs': s.prereqs,
      'templates': s.templates,
      if (s.targets.isNotEmpty) 'targets': [for (final t in s.targets) [t.grade, t.term, t.level]],
      'levels': {for (var l = min; l <= s.maxLevel; l++) '$l': meaning(s, l)},
      'samples': {for (var l = min; l <= s.maxLevel; l++) '$l': samples(s, l)},
    };
  }

  // Every place a learner can pick, with what the app does there for a new
  // learner: each skill's status, target and start level, and the first
  // workout.
  final now = DateTime(2027, 1, 4, 17);
  final places = [
    for (final b in c.boards)
      for (final g in b.grades)
        for (final bk in g.books)
          () {
            final p = LearnerPlace(board: b.id, grade: g.grade, term: bk.term);
            String status(Skill s) => path.earlier(s, p)
                ? 'earlier'
                : path.taught(s, p)
                    ? 'now'
                    : path.upcoming(s, p)
                        ? 'ahead'
                        : 'later';
            return {
              'board': b.id,
              'grade': g.grade,
              'term': bk.term,
              'skills': {
                for (final s in c.skills.values)
                  if (path.inBoard(s, p))
                    s.id: [status(s), targetFor(s, p), path.startLevel(s, Standing.empty(s.id), p).clamp(minOf(s), s.maxLevel)],
              },
              'workout': [
                for (final part in planner.plan(p, const {}, now))
                  {
                    'kind': part.kind.name,
                    'secs': part.length.inSeconds,
                    'mcq': part.mcq,
                    'skills': [for (final s in part.skills) [s.id, part.startLevels[s.id]]],
                  },
              ],
            };
          }(),
  ];

  final data = {
    'boards': [
      for (final b in c.boards)
        {
          'id': b.id,
          'name': b.name,
          'full': b.fullName,
          'grades': [
            for (final g in b.grades)
              {
                'grade': g.grade,
                'label': g.label,
                'books': [
                  for (final bk in g.books)
                    {
                      'term': bk.term,
                      'chapters': [
                        for (final ch in bk.chapters) {'id': ch.id, 'n': ch.number, 'title': ch.title, 'skills': [for (final s in ch.skills) s.id]},
                      ],
                    },
                ],
              },
          ],
        },
    ],
    'facts': [for (final s in c.foundations.skills) s.id],
    'skills': {for (final s in c.skills.values) s.id: skill(s)},
    'templates': {for (final t in allTemplates) t.id: {'title': t.title, 'min': t.minLevel, 'max': t.maxLevel}},
    'errors': errorTips,
    'places': places,
    'rules': {
      'upAfter': SessionRunner.upAfter,
      'downAfter': SessionRunner.downAfter,
      'slowFactor': SessionRunner.slowFactor,
      'avoidDays': SessionRunner.avoidWindow.inDays,
      'expectedMs': {for (var l = 1; l <= 5; l++) '$l': expectedMsFor(l)},
      'halfLifeDays': MasteryModel.halfLifeDays,
      'minEvidence': MasteryModel.minEvidence,
      'thresholds': {for (final e in MasteryModel.thresholds.entries) '${e.key}': e.value},
      'reviewDays': PathEngine.reviewDays,
      'workoutMinutes': WorkoutPlanner.length.inMinutes,
      'sideSeconds': WorkoutPlanner.sideLength.inSeconds,
      'recentHours': WorkoutPlanner.recentWindow.inHours,
    },
  };
  File(out).writeAsStringSync('// Made by `make site` (tool/site_data.dart). Do not edit.\nwindow.MATHME = ${jsonEncode(data)};\n');
  final kb = File(out).lengthSync() ~/ 1024;
  stdout.writeln('Wrote $out ($kb KB): ${c.skills.length} skills, ${places.length} places.');
}

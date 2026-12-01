import 'curriculum.dart';
import 'mastery.dart';
import 'path.dart';
import 'session.dart';
import 'templates/template.dart';

/// Plans a daily workout: a fixed time, built fresh from where the learner
/// stands, so each workout picks up where the last one left off.
///
///   Warm-up    number facts taught so far, tap answers, at the level held
///   Practice   up to two skills (gaps first, then harder levels, then
///              later topics; chapter skills before number facts, which
///              the warm-up covers), from PathEngine.startLevel
///   Review     skills due for review, at the level held
///   Challenge  one skill, one level above where its practice would start
///              (two above the level held; above the quick check)
///
/// Skills practised in the last two hours go to the back of the queue, so
/// back-to-back workouts practise different things. Pure: same inputs,
/// same plan.
class WorkoutPlanner {
  WorkoutPlanner(this.path, this.templates);

  final PathEngine path;
  final Map<String, Template> templates;

  static const length = Duration(minutes: 10);
  static const sideLength = Duration(seconds: 90);
  static const recentWindow = Duration(hours: 2);

  List<WorkoutPart> plan(LearnerPlace place, Map<String, Standing> standings, DateTime now) {
    Standing st(Skill s) => standings[s.id] ?? Standing.empty(s.id);
    int minOf(Skill s) => SessionConfig.minLevelOf(s, templates);
    int clampLevel(Skill s, int l) => l.clamp(minOf(s), s.maxLevel);
    bool recent(Skill s) {
      final last = st(s).lastPractised;
      return last != null && now.difference(last) < recentWindow;
    }

    final recs = path.recommend(place, standings, now, limit: 1 << 20);

    // Practice: best first; skills practised in the last two hours go last,
    // least recently practised first.
    final queue = [
      for (final kind in [RecKind.gap, RecKind.stretch, RecKind.ahead])
        for (final r in recs)
          if (r.kind == kind) r.skill,
    ];
    final fresh = queue.where((s) => !recent(s)).toList();
    final stale = queue.where(recent).toList()..sort((a, b) => st(a).lastPractised!.compareTo(st(b).lastPractised!));
    final ordered = [...fresh, ...stale];

    // Number facts get the warm-up, so practice goes to chapter skills when
    // there are any: more variety in one workout.
    final facts = [for (final s in path.curriculum.foundations.skills) if (path.taught(s, place)) s];
    final chapterFirst = facts.isEmpty ? ordered : [...ordered.where((s) => !s.isFoundation), ...ordered.where((s) => s.isFoundation)];
    final main = chapterFirst.take(2).toList();

    final reviews = [
      for (final r in recs)
        if (r.kind == RecKind.review && !main.contains(r.skill)) r.skill,
    ].take(2).toList();

    // Challenge: one level above where practice on the skill would start
    // (so above a quick check too), on a practice skill if one has room,
    // else on another skill from the queue.
    int challengeLevel(Skill s) => path.startLevel(s, st(s), place) + 1;
    Skill? challenge;
    for (final s in [...main, ...queue]) {
      if (challengeLevel(s) <= s.maxLevel) {
        challenge = s;
        break;
      }
    }

    final parts = <WorkoutPart>[];
    if (facts.isNotEmpty) {
      parts.add(WorkoutPart(
        kind: PartKind.warmup,
        skills: facts,
        startLevels: {for (final s in facts) s.id: clampLevel(s, st(s).level)},
        length: sideLength,
        mcq: true,
      ));
    }
    final mainSkills = main.isNotEmpty ? main : (reviews.isNotEmpty ? reviews : facts);
    if (mainSkills.isEmpty) return const [];
    final reviewPart = main.isNotEmpty && reviews.isNotEmpty;
    final used = sideLength * (parts.length + (reviewPart ? 1 : 0) + (challenge != null ? 1 : 0));
    parts.add(WorkoutPart(
      kind: PartKind.main,
      skills: mainSkills,
      startLevels: {for (final s in mainSkills) s.id: clampLevel(s, main.isNotEmpty ? path.startLevel(s, st(s), place) : st(s).level)},
      length: length - used,
    ));
    if (reviewPart) {
      parts.add(WorkoutPart(
        kind: PartKind.review,
        skills: reviews,
        startLevels: {for (final s in reviews) s.id: clampLevel(s, st(s).level)},
        length: sideLength,
      ));
    }
    if (challenge != null) {
      parts.add(WorkoutPart(
        kind: PartKind.challenge,
        skills: [challenge],
        startLevels: {challenge.id: clampLevel(challenge, challengeLevel(challenge))},
        length: sideLength,
      ));
    }
    return parts;
  }
}

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/repository.dart';
import '../domain/curriculum.dart';
import '../domain/mastery.dart';
import '../domain/path.dart';

final dbProvider = Provider<AppDb>((ref) => throw UnimplementedError('dbProvider is set in main()'));

final repoProvider = Provider<Repo>((ref) => Repo(ref.watch(dbProvider)));

final curriculumProvider = FutureProvider<Curriculum>((ref) async {
  Future<Map<String, dynamic>> load(String path) async => jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>;
  return Curriculum.fromJson(
    [await load('assets/curriculum/boards/tn.json'), await load('assets/curriculum/boards/nios.json')],
    await load('assets/curriculum/skills.json'),
  );
});

final learnerProvider = StreamProvider<LearnerRow?>((ref) => ref.watch(repoProvider).watchCurrentLearner());

final learnersProvider = StreamProvider<List<LearnerRow>>((ref) => ref.watch(repoProvider).watchLearners());

final attemptsProvider = StreamProvider<List<AttemptRow>>((ref) {
  final learner = ref.watch(learnerProvider).value;
  if (learner == null) return Stream.value(const []);
  return ref.watch(repoProvider).watchAttempts(learner.id);
});

final quickBestProvider = StreamProvider<int>((ref) {
  final learner = ref.watch(learnerProvider).value;
  if (learner == null) return Stream.value(0);
  return ref.watch(repoProvider).watchQuickBest(learner.id);
});

/// Standing of every skill, worked out from the attempt log.
final standingsProvider = Provider<Map<String, Standing>>((ref) {
  final curriculum = ref.watch(curriculumProvider).value;
  final attempts = ref.watch(attemptsProvider).value ?? const [];
  if (curriculum == null) return const {};
  return computeStandings(curriculum, attempts, DateTime.now());
});

Map<String, Standing> computeStandings(Curriculum curriculum, List<AttemptRow> attempts, DateTime now) {
  final bySkill = <String, List<AttemptFact>>{};
  for (final a in attempts) {
    bySkill.putIfAbsent(a.skillId, () => []).add(toFact(a));
  }
  const model = MasteryModel();
  return {
    for (final s in curriculum.skills.values)
      s.id: model.standing(s.id, bySkill[s.id] ?? const [], now, maxLevel: s.maxLevel),
  };
}

final pathEngineProvider = Provider<PathEngine?>((ref) {
  final c = ref.watch(curriculumProvider).value;
  return c == null ? null : PathEngine(c);
});

LearnerPlace placeOf(LearnerRow l) => LearnerPlace(board: l.board, grade: l.grade, term: l.term);

final recommendationsProvider = Provider<List<Recommendation>>((ref) {
  final engine = ref.watch(pathEngineProvider);
  final learner = ref.watch(learnerProvider).value;
  if (engine == null || learner == null) return const [];
  return engine.recommend(placeOf(learner), ref.watch(standingsProvider), DateTime.now(), limit: 3);
});

/// Days in a row (ending today or yesterday) with at least one answer.
final streakProvider = Provider<int>((ref) {
  final attempts = ref.watch(attemptsProvider).value ?? const [];
  return streakOf(attempts.map((a) => DateTime.fromMillisecondsSinceEpoch(a.at)), DateTime.now());
});

int streakOf(Iterable<DateTime> times, DateTime now) {
  DateTime day(DateTime t) => DateTime(t.year, t.month, t.day);
  final days = times.map(day).toSet();
  var cursor = day(now);
  if (!days.contains(cursor)) cursor = cursor.subtract(const Duration(days: 1));
  var streak = 0;
  while (days.contains(cursor)) {
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

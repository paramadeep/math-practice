import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/data/db.dart';
import 'package:mathme/data/repository.dart';

void main() {
  late AppDb db;
  late Repo repo;
  setUp(() {
    db = AppDb(NativeDatabase.memory());
    repo = Repo(db);
  });
  tearDown(() => db.close());

  Future<String> seed() async {
    await repo.saveLearner(name: 'Anbu', board: 'tn', grade: 6, term: 3);
    final learner = (await repo.watchCurrentLearner().first)!;
    final s = await repo.startSession(learnerId: learner.id, kind: 'quick', skillIds: ['base.facts.mul'], seed: 'x');
    for (var i = 0; i < 5; i++) {
      await repo.addAttempt(
        sessionId: s,
        learnerId: learner.id,
        skillId: 'base.facts.mul',
        templateId: 'facts.mul',
        level: 1,
        correct: i != 2,
        ms: 1500,
        expectedMs: 3000,
        answer: '42',
        errorKind: i == 2 ? 'neighbour-fact' : null,
      );
    }
    await repo.endSession(s);
    return learner.id;
  }

  test('saves the learner and makes them current', () async {
    final id = await seed();
    final learner = await repo.watchCurrentLearner().first;
    expect(learner!.id, id);
    expect(learner.name, 'Anbu');
  });

  test('attempts are logged and the quick-game best is counted', () async {
    final id = await seed();
    expect((await repo.watchAttempts(id).first).length, 5);
    expect(await repo.watchQuickBest(id).first, 4);
  });

  test('backup restores into a fresh device and importing twice adds nothing', () async {
    final id = await seed();
    final json = await repo.exportLearner(id);
    final other = AppDb(NativeDatabase.memory());
    addTearDown(other.close);
    final repo2 = Repo(other);
    expect(await repo2.importBackup(json), 5);
    expect(await repo2.importBackup(json), 0);
    expect((await repo2.watchCurrentLearner().first)!.name, 'Anbu');
    expect((await repo2.watchAttempts(id).first).length, 5);
  });

  test('a removed learner is hidden and no longer current', () async {
    final id = await seed();
    await repo.removeLearner(id);
    expect(await repo.watchLearners().first, isEmpty);
    expect(await repo.watchCurrentLearner().first, isNull);
    expect((await repo.watchAttempts(id).first).length, 5); // answers are kept
  });

  test('device id is stable', () async {
    expect(await repo.deviceId(), await repo.deviceId());
  });

  test('questions asked recently are listed by template and prompt', () async {
    await repo.saveLearner(name: 'Anbu', board: 'tn', grade: 4, term: 2);
    final l = (await repo.watchCurrentLearner().first)!;
    final s = await repo.startSession(learnerId: l.id, kind: 'workout', skillIds: ['base.facts.mul'], seed: 'x');
    await repo.addAttempt(
      sessionId: s,
      learnerId: l.id,
      skillId: 'base.facts.mul',
      templateId: 'facts.mul',
      level: 1,
      correct: true,
      ms: 900,
      expectedMs: 3000,
      answer: '12',
      prompt: '3 × 4 = ?',
    );
    final keys = await repo.recentQuestionKeys(l.id, DateTime.now().subtract(const Duration(days: 2)));
    expect(keys, {'facts.mul|3 × 4 = ?'});
    expect(await repo.recentQuestionKeys(l.id, DateTime.now().add(const Duration(minutes: 1))), isEmpty);
  });

  test('workout minutes today count finished workouts, up to 10 minutes each', () async {
    await repo.saveLearner(name: 'Anbu', board: 'tn', grade: 4, term: 2, dailyMinutes: 60);
    final l = (await repo.watchCurrentLearner().first)!;
    expect(l.dailyMinutes, 60);
    final start = DateTime.now().subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    SessionRow row(String id, int minutes, {String kind = 'workout', bool ended = true}) => SessionRow(
          id: id,
          learnerId: l.id,
          kind: kind,
          skillIds: '[]',
          seed: id,
          startedAt: start,
          endedAt: ended ? start + minutes * 60000 : null,
          deviceId: 'd',
        );
    for (final r in [row('a', 10), row('b', 15), row('c', 10, kind: 'practice'), row('d', 10, ended: false)]) {
      await db.into(db.sessions).insert(r);
    }
    final today = DateTime.now().subtract(const Duration(hours: 2));
    expect(await repo.watchWorkoutMinutes(l.id, today).first, 20);
  });

  test('a schema 1 database upgrades and keeps its data', () async {
    final old = AppDb(NativeDatabase.memory(setup: (raw) {
      raw.execute('''
        CREATE TABLE learners (id TEXT NOT NULL, name TEXT NOT NULL, board TEXT NOT NULL, grade INTEGER NOT NULL,
          term INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, deleted_at INTEGER NULL, PRIMARY KEY (id));
        CREATE TABLE sessions (id TEXT NOT NULL, learner_id TEXT NOT NULL, kind TEXT NOT NULL, skill_ids TEXT NOT NULL,
          seed TEXT NOT NULL, started_at INTEGER NOT NULL, ended_at INTEGER NULL, device_id TEXT NOT NULL, PRIMARY KEY (id));
        CREATE TABLE attempts (id TEXT NOT NULL, session_id TEXT NOT NULL, learner_id TEXT NOT NULL, skill_id TEXT NOT NULL,
          template_id TEXT NOT NULL, level INTEGER NOT NULL, correct INTEGER NOT NULL CHECK (correct IN (0, 1)), ms INTEGER NOT NULL,
          expected_ms INTEGER NOT NULL, answer TEXT NOT NULL, error_kind TEXT NULL, at INTEGER NOT NULL, device_id TEXT NOT NULL,
          PRIMARY KEY (id));
        CREATE INDEX attempts_by_learner ON attempts (learner_id, at);
        CREATE TABLE meta (key TEXT NOT NULL, value TEXT NOT NULL, PRIMARY KEY (key));
        INSERT INTO learners VALUES ('L1', 'Anbu', 'tn', 4, 2, 1, 1, NULL);
        INSERT INTO meta VALUES ('current_learner', 'L1');
        INSERT INTO attempts VALUES ('A1', 'S1', 'L1', 'base.facts.mul', 'facts.mul', 1, 1, 900, 3000, '12', NULL, 5, 'd');
        PRAGMA user_version = 1;
      ''');
    }));
    addTearDown(old.close);
    final r = Repo(old);
    final l = (await r.watchCurrentLearner().first)!;
    expect(l.name, 'Anbu');
    expect(l.dailyMinutes, isNull);
    final attempts = await r.watchAttempts('L1').first;
    expect(attempts.single.prompt, isNull);
    await r.addAttempt(
      sessionId: 'S2',
      learnerId: 'L1',
      skillId: 'base.facts.mul',
      templateId: 'facts.mul',
      level: 1,
      correct: true,
      ms: 900,
      expectedMs: 3000,
      answer: '20',
      prompt: '4 × 5 = ?',
    );
    expect(await r.recentQuestionKeys('L1', DateTime(2020)), {'facts.mul|4 × 5 = ?'});
  });
}

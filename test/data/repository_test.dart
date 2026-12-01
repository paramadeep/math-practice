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

  test('device id is stable', () async {
    expect(await repo.deviceId(), await repo.deviceId());
  });
}

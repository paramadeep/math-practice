import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../domain/mastery.dart';
import 'db.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// All reads and writes go through here. Attempts and sessions are only
/// ever added, never changed, so a later sync is a simple union.
class Repo {
  Repo(this.db);
  final AppDb db;

  Future<String?> _meta(String key) async =>
      (await (db.select(db.meta)..where((m) => m.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setMeta(String key, String value) =>
      db.into(db.meta).insertOnConflictUpdate(MetaRow(key: key, value: value));

  Future<String> deviceId() async {
    final existing = await _meta('device_id');
    if (existing != null) return existing;
    final id = newId();
    await _setMeta('device_id', id);
    return id;
  }

  Stream<List<LearnerRow>> watchLearners() =>
      (db.select(db.learners)..where((l) => l.deletedAt.isNull())..orderBy([(l) => OrderingTerm(expression: l.createdAt)])).watch();

  Stream<String?> watchCurrentLearnerId() =>
      (db.select(db.meta)..where((m) => m.key.equals('current_learner'))).watchSingleOrNull().map((r) => r?.value);

  /// The learner currently using the app (null before onboarding).
  Stream<LearnerRow?> watchCurrentLearner() => db
      .customSelect(
        'SELECT l.* FROM learners l JOIN meta m ON m.key = ? AND m.value = l.id WHERE l.deleted_at IS NULL',
        variables: [Variable.withString('current_learner')],
        readsFrom: {db.learners, db.meta},
      )
      .watchSingleOrNull()
      .map((row) => row == null ? null : db.learners.map(row.data));

  /// Most right answers in one 60-second number-facts game.
  Stream<int> watchQuickBest(String learnerId) => db
      .customSelect(
        "SELECT COALESCE(MAX(n), 0) AS best FROM (SELECT SUM(a.correct) AS n FROM attempts a JOIN sessions s ON s.id = a.session_id "
        "WHERE s.kind = 'quick' AND a.learner_id = ? GROUP BY a.session_id)",
        variables: [Variable.withString(learnerId)],
        readsFrom: {db.attempts, db.sessions},
      )
      .watchSingle()
      .map((row) => row.read<int>('best'));

  Future<void> saveLearner({String? id, required String name, required String board, required int grade, required int term}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = id == null ? null : await (db.select(db.learners)..where((l) => l.id.equals(id))).getSingleOrNull();
    final row = LearnerRow(
      id: id ?? newId(),
      name: name,
      board: board,
      grade: grade,
      term: term,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      deletedAt: null,
    );
    await db.into(db.learners).insertOnConflictUpdate(row);
    await _setMeta('current_learner', row.id);
  }

  Future<void> switchLearner(String id) => _setMeta('current_learner', id);

  Future<String> startSession({required String learnerId, required String kind, required List<String> skillIds, required String seed}) async {
    final id = newId();
    await db.into(db.sessions).insert(SessionRow(
          id: id,
          learnerId: learnerId,
          kind: kind,
          skillIds: jsonEncode(skillIds),
          seed: seed,
          startedAt: DateTime.now().millisecondsSinceEpoch,
          endedAt: null,
          deviceId: await deviceId(),
        ));
    return id;
  }

  Future<void> endSession(String id) => (db.update(db.sessions)..where((s) => s.id.equals(id)))
      .write(SessionsCompanion(endedAt: Value(DateTime.now().millisecondsSinceEpoch)));

  Future<void> addAttempt({
    required String sessionId,
    required String learnerId,
    required String skillId,
    required String templateId,
    required int level,
    required bool correct,
    required int ms,
    required int expectedMs,
    required String answer,
    String? errorKind,
  }) async {
    await db.into(db.attempts).insert(AttemptRow(
          id: newId(),
          sessionId: sessionId,
          learnerId: learnerId,
          skillId: skillId,
          templateId: templateId,
          level: level,
          correct: correct,
          ms: ms,
          expectedMs: expectedMs,
          answer: answer,
          errorKind: errorKind,
          at: DateTime.now().millisecondsSinceEpoch,
          deviceId: await deviceId(),
        ));
  }

  Stream<List<AttemptRow>> watchAttempts(String learnerId) =>
      (db.select(db.attempts)..where((a) => a.learnerId.equals(learnerId))..orderBy([(a) => OrderingTerm(expression: a.at)])).watch();

  Future<List<AttemptRow>> sessionAttempts(String sessionId) =>
      (db.select(db.attempts)..where((a) => a.sessionId.equals(sessionId))..orderBy([(a) => OrderingTerm(expression: a.at)])).get();

  /// Backup of one learner: profile, sessions and attempts, as JSON.
  Future<String> exportLearner(String learnerId) async {
    final learner = await (db.select(db.learners)..where((l) => l.id.equals(learnerId))).getSingle();
    final sessions = await (db.select(db.sessions)..where((s) => s.learnerId.equals(learnerId))).get();
    final attempts = await (db.select(db.attempts)..where((a) => a.learnerId.equals(learnerId))).get();
    return const JsonEncoder.withIndent(' ').convert({
      'app': 'mathme',
      'format': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'learner': learner.toJson(),
      'sessions': [for (final s in sessions) s.toJson()],
      'attempts': [for (final a in attempts) a.toJson()],
    });
  }

  /// Restores a backup. Rows are merged by id (nothing is overwritten
  /// except the learner profile), so importing twice is harmless.
  /// Returns how many new answers were added.
  Future<int> importBackup(String json) async {
    final data = jsonDecode(json) as Map<String, dynamic>;
    if (data['app'] != 'mathme') throw const FormatException('Not a MathMe backup file');
    final learner = LearnerRow.fromJson(data['learner'] as Map<String, dynamic>);
    Future<int> count() async {
      final c = db.attempts.id.count();
      return (await (db.selectOnly(db.attempts)..addColumns([c])..where(db.attempts.learnerId.equals(learner.id))).getSingle()).read(c) ?? 0;
    }

    final before = await count();
    await db.transaction(() async {
      await db.into(db.learners).insertOnConflictUpdate(learner);
      await db.batch((b) {
        b.insertAll(db.sessions, [for (final s in (data['sessions'] as List).cast<Map<String, dynamic>>()) SessionRow.fromJson(s)],
            mode: InsertMode.insertOrIgnore);
        b.insertAll(db.attempts, [for (final a in (data['attempts'] as List).cast<Map<String, dynamic>>()) AttemptRow.fromJson(a)],
            mode: InsertMode.insertOrIgnore);
      });
      await _setMeta('current_learner', learner.id);
    });
    return await count() - before;
  }
}

AttemptFact toFact(AttemptRow a) => AttemptFact(
      skillId: a.skillId,
      level: a.level,
      correct: a.correct,
      ms: a.ms,
      expectedMs: a.expectedMs,
      at: DateTime.fromMillisecondsSinceEpoch(a.at),
      error: a.errorKind,
    );

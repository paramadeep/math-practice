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

  Future<void> saveLearner({String? id, required String name, required String board, required int grade, required int term, int? dailyMinutes}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = id == null ? null : await (db.select(db.learners)..where((l) => l.id.equals(id))).getSingleOrNull();
    final row = LearnerRow(
      id: id ?? newId(),
      name: name,
      board: board,
      grade: grade,
      term: term,
      dailyMinutes: dailyMinutes ?? existing?.dailyMinutes,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      deletedAt: null,
    );
    await db.into(db.learners).insertOnConflictUpdate(row);
    await _setMeta('current_learner', row.id);
  }

  Future<void> switchLearner(String id) => _setMeta('current_learner', id);

  /// Hides a learner on every device (soft delete; home sync passes it on).
  /// Their answers stay in the database.
  Future<void> removeLearner(String id) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await (db.update(db.learners)..where((l) => l.id.equals(id))).write(LearnersCompanion(deletedAt: Value(now), updatedAt: Value(now)));
    if (await _meta('current_learner') == id) await (db.delete(db.meta)..where((m) => m.key.equals('current_learner'))).go();
  }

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
    String? prompt,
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
          prompt: prompt,
          errorKind: errorKind,
          at: DateTime.now().millisecondsSinceEpoch,
          deviceId: await deviceId(),
        ));
  }

  Stream<List<AttemptRow>> watchAttempts(String learnerId) =>
      (db.select(db.attempts)..where((a) => a.learnerId.equals(learnerId))..orderBy([(a) => OrderingTerm(expression: a.at)])).watch();

  /// Questions asked since [since] ("templateId|prompt"), to avoid asking them again soon.
  Future<Set<String>> recentQuestionKeys(String learnerId, DateTime since) async {
    final rows = await (db.selectOnly(db.attempts)
          ..addColumns([db.attempts.templateId, db.attempts.prompt])
          ..where(db.attempts.learnerId.equals(learnerId) &
              db.attempts.at.isBiggerOrEqualValue(since.millisecondsSinceEpoch) &
              db.attempts.prompt.isNotNull()))
        .get();
    return {for (final r in rows) '${r.read(db.attempts.templateId)}|${r.read(db.attempts.prompt)}'};
  }

  /// Minutes of workouts finished since [since] (each counts up to its planned 10 minutes).
  Stream<int> watchWorkoutMinutes(String learnerId, DateTime since) => db
      .customSelect(
        "SELECT COALESCE(SUM(MIN(ended_at - started_at, 600000)), 0) AS ms FROM sessions "
        "WHERE learner_id = ? AND kind = 'workout' AND ended_at IS NOT NULL AND started_at >= ?",
        variables: [Variable.withString(learnerId), Variable.withInt(since.millisecondsSinceEpoch)],
        readsFrom: {db.sessions},
      )
      .watchSingle()
      .map((row) => (row.read<int>('ms') / 60000).round());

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

extension HomeSyncRows on Repo {
  Future<String?> metaValue(String key) => _meta(key);

  Future<void> setMetaValue(String key, String value) => _setMeta(key, value);

  /// Rows written or changed after [sinceMs] (all rows for 0), as JSON for the home portal.
  Future<Map<String, List<Map<String, dynamic>>>> changesSince(int sinceMs) async {
    final learners = await (db.select(db.learners)..where((l) => l.updatedAt.isBiggerThanValue(sinceMs))).get();
    final sessions = await (db.select(db.sessions)
          ..where((s) => s.startedAt.isBiggerThanValue(sinceMs) | s.endedAt.isBiggerThanValue(sinceMs)))
        .get();
    final attempts = await (db.select(db.attempts)..where((a) => a.at.isBiggerThanValue(sinceMs))).get();
    return {
      'learners': [for (final r in learners) r.toJson()],
      'sessions': [for (final r in sessions) r.toJson()],
      'attempts': [for (final r in attempts) r.toJson()],
    };
  }

  /// Merges rows from the home portal. Learners: the newer edit wins.
  /// Sessions: added, or marked ended if this copy is still open.
  /// Attempts: added once. Rows that do not parse are skipped.
  /// Returns how many attempts were new here.
  Future<int> mergeRemote(Map<String, dynamic> data) async {
    List<T> rows<T>(String key, T Function(Map<String, dynamic>) parse) => [
          for (final j in (data[key] as List?) ?? const [])
            if (_tryParse(j, parse) case final T row) row,
        ];
    final learners = rows('learners', LearnerRow.fromJson);
    final sessions = rows('sessions', SessionRow.fromJson);
    final attempts = rows('attempts', AttemptRow.fromJson);
    if (learners.isEmpty && sessions.isEmpty && attempts.isEmpty) return 0;
    Future<int> count() async {
      final c = db.attempts.id.count();
      return (await (db.selectOnly(db.attempts)..addColumns([c])).getSingle()).read(c) ?? 0;
    }

    final before = await count();
    await db.transaction(() async {
      for (final l in learners) {
        final mine = await (db.select(db.learners)..where((x) => x.id.equals(l.id))).getSingleOrNull();
        if (mine == null || l.updatedAt > mine.updatedAt) await db.into(db.learners).insertOnConflictUpdate(l);
      }
      await db.batch((b) {
        b.insertAll(db.sessions, sessions, mode: InsertMode.insertOrIgnore);
        for (final s in sessions.where((s) => s.endedAt != null)) {
          b.update(db.sessions, SessionsCompanion(endedAt: Value(s.endedAt)), where: (x) => x.id.equals(s.id) & x.endedAt.isNull());
        }
        b.insertAll(db.attempts, attempts, mode: InsertMode.insertOrIgnore);
      });
    });
    return await count() - before;
  }
}

T? _tryParse<T>(Object? json, T Function(Map<String, dynamic>) parse) {
  try {
    return parse(json! as Map<String, dynamic>);
  } catch (_) {
    return null;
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

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'db.g.dart';

// Sync-ready from day one: uuid ids, append-only activity rows (sessions,
// attempts), soft delete and updated_at on editable rows, device id on
// activity. Mastery is never stored: it is worked out from attempts.

@DataClassName('LearnerRow')
class Learners extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get board => text()();
  IntColumn get grade => integer()();

  /// 1..3 for term books, 0 for a full-year book.
  IntColumn get term => integer()();

  /// Daily practice goal in minutes; null = 60. (Schema 2.)
  IntColumn get dailyMinutes => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SessionRow')
class Sessions extends Table {
  TextColumn get id => text()();
  TextColumn get learnerId => text()();
  TextColumn get kind => text()();

  /// JSON list of skill ids.
  TextColumn get skillIds => text()();
  TextColumn get seed => text()();
  IntColumn get startedAt => integer()();
  IntColumn get endedAt => integer().nullable()();
  TextColumn get deviceId => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AttemptRow')
@TableIndex(name: 'attempts_by_learner', columns: {#learnerId, #at})
class Attempts extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text()();
  TextColumn get learnerId => text()();
  TextColumn get skillId => text()();
  TextColumn get templateId => text()();
  IntColumn get level => integer()();
  BoolColumn get correct => boolean()();
  IntColumn get ms => integer()();
  IntColumn get expectedMs => integer()();

  /// What the student typed or picked.
  TextColumn get answer => text()();

  /// The question as shown (prompt markup). Null before schema 2.
  TextColumn get prompt => text().nullable()();
  TextColumn get errorKind => text().nullable()();
  IntColumn get at => integer()();
  TextColumn get deviceId => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MetaRow')
class Meta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Learners, Sessions, Attempts, Meta])
class AppDb extends _$AppDb {
  AppDb(super.e);

  /// The on-device database (SQLite file; on the Web, sqlite3.wasm in a worker).
  AppDb.open()
      : super(driftDatabase(
          name: 'mathme',
          web: DriftWebOptions(sqlite3Wasm: Uri.parse('sqlite3.wasm'), driftWorker: Uri.parse('drift_worker.js')),
        ));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(learners, learners.dailyMinutes);
            await m.addColumn(attempts, attempts.prompt);
          }
        },
      );
}

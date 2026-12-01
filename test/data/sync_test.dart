import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mathme/data/db.dart';
import 'package:mathme/data/repository.dart';
import 'package:mathme/data/sync.dart';

/// The home portal's rules (tool/serve_web.py Store.sync), in memory.
class FakePortal {
  FakePortal({this.page = 5000});
  final int page;
  String server = 'server-1';
  final rows = <String, ({int seq, int stamp, Map<String, dynamic> body})>{};
  int seq = 0;

  static const stampField = {'learners': 'updatedAt', 'sessions': 'endedAt', 'attempts': null};

  void reset() {
    server = 'server-2';
    rows.clear();
    seq = 0;
  }

  Map<String, dynamic> sync(Map<String, dynamic> payload) {
    var cursor = payload['cursor'] as int? ?? 0;
    if (cursor > seq) cursor = 0;
    for (final kind in stampField.keys) {
      for (final row in (payload[kind] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final field = stampField[kind];
        final stamp = field == null ? 0 : (row[field] as int? ?? 0);
        final key = '$kind/${row['id']}';
        final old = rows[key];
        if (old != null && stamp <= old.stamp) continue;
        rows[key] = (seq: ++seq, stamp: stamp, body: row);
      }
    }
    final found = rows.entries.where((e) => e.value.seq > cursor).toList()..sort((a, b) => a.value.seq.compareTo(b.value.seq));
    final more = found.length > page;
    final out = <String, dynamic>{'server': server, 'more': more, 'learners': [], 'sessions': [], 'attempts': []};
    final taken = found.take(page).toList();
    out['cursor'] = taken.isEmpty ? cursor : taken.last.value.seq;
    for (final e in taken) {
      (out[e.key.split('/').first] as List).add(e.value.body);
    }
    return out;
  }

  http.Client client() => MockClient((req) async {
        if (req.url.path.endsWith('/api/ping')) return http.Response(jsonEncode({'app': 'mathme', 'sync': 1, 'server': server}), 200);
        if (req.url.path.endsWith('/api/sync')) return http.Response(jsonEncode(sync(jsonDecode(req.body) as Map<String, dynamic>)), 200);
        return http.Response('not found', 404);
      });
}

class Device {
  Device(FakePortal portal) : db = AppDb(NativeDatabase.memory()) {
    repo = Repo(db);
    sync = HomeSync(repo, Uri.parse('http://mac.local:8765/'), client: portal.client());
  }
  final AppDb db;
  late final Repo repo;
  late final HomeSync sync;

  Future<String> addLearner(String name) async {
    await repo.saveLearner(name: name, board: 'tn', grade: 4, term: 2);
    return (await repo.watchCurrentLearner().first)!.id;
  }

  Future<String> practise(String learnerId, int answers, {bool end = true}) async {
    final s = await repo.startSession(learnerId: learnerId, kind: 'workout', skillIds: ['base.facts.mul'], seed: 's');
    for (var i = 0; i < answers; i++) {
      await repo.addAttempt(
        sessionId: s,
        learnerId: learnerId,
        skillId: 'base.facts.mul',
        templateId: 'facts.mul',
        level: 1,
        correct: true,
        ms: 900,
        expectedMs: 3000,
        answer: '12',
        prompt: '3 × $i = ?',
      );
    }
    if (end) await repo.endSession(s);
    return s;
  }

  Future<int> answers(String learnerId) async => (await repo.watchAttempts(learnerId).first).length;
}

void main() {
  late FakePortal portal;
  late Device tablet;
  late Device phone;
  setUp(() {
    portal = FakePortal();
    tablet = Device(portal);
    phone = Device(portal);
  });
  tearDown(() async {
    await tablet.db.close();
    await phone.db.close();
  });

  test('progress made on one device shows on the other, both ways', () async {
    expect(await tablet.sync.available(), isTrue);
    final kavi = await tablet.addLearner('Kavi');
    await tablet.practise(kavi, 5);
    expect(await tablet.sync.run(), 0);

    expect(await phone.sync.run(), 5);
    expect((await phone.repo.watchLearners().first).single.name, 'Kavi');
    expect(await phone.answers(kavi), 5);

    await phone.practise(kavi, 3);
    await phone.sync.run();
    expect(await tablet.sync.run(), 3);
    expect(await tablet.answers(kavi), 8);

    // Nothing new: nothing changes, and nothing is counted twice.
    expect(await tablet.sync.run(), 0);
    expect(await phone.sync.run(), 0);
    expect(await phone.answers(kavi), 8);
  });

  test('a session ended after a sync is ended on the other device too', () async {
    final kavi = await tablet.addLearner('Kavi');
    final s = await tablet.practise(kavi, 2, end: false);
    await tablet.sync.run();
    await phone.sync.run();
    await tablet.repo.endSession(s);
    await tablet.sync.run();
    await phone.sync.run();
    final row = await (phone.db.select(phone.db.sessions)..where((x) => x.id.equals(s))).getSingle();
    expect(row.endedAt, isNotNull);
  });

  test('the newest profile edit wins', () async {
    final kavi = await tablet.addLearner('Kavi');
    await tablet.sync.run();
    await phone.sync.run();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await phone.repo.saveLearner(id: kavi, name: 'Kavi', board: 'tn', grade: 5, term: 1);
    await phone.sync.run();
    await tablet.sync.run();
    final l = (await tablet.repo.watchLearners().first).single;
    expect(l.grade, 5);
  });

  test('a reset store on the Mac gets everything again', () async {
    final kavi = await tablet.addLearner('Kavi');
    await tablet.practise(kavi, 4);
    await tablet.sync.run();
    portal.reset(); // e.g. home.sqlite was deleted
    await tablet.sync.run();
    expect(await phone.sync.run(), 4);
  });

  test('large histories come across in pages', () async {
    portal = FakePortal(page: 3);
    tablet = Device(portal);
    phone = Device(portal);
    final kavi = await tablet.addLearner('Kavi');
    await tablet.practise(kavi, 10);
    await tablet.sync.run();
    expect(await phone.sync.run(), 10);
  });

  test('bad rows from the portal are skipped', () async {
    final added = await phone.repo.mergeRemote({
      'attempts': [
        {'id': 'x'},
        'nonsense',
      ],
      'learners': [null],
    });
    expect(added, 0);
  });
}

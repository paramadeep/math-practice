import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'repository.dart';

/// Keeps this device in step with the home portal: the Mac that serves the
/// web app also keeps one shared copy of everyone's progress
/// (`tool/serve_web.py`, `POST api/sync`).
///
/// One run sends the rows changed here since the last run, then takes the
/// rows other devices sent. Attempts never change and sessions only end,
/// so merging is a union; learner profiles keep the newest edit. Safe to
/// run at any time, as often as needed.
class HomeSync {
  HomeSync(this.repo, this.base, {http.Client? client}) : _client = client ?? http.Client();

  final Repo repo;

  /// The portal's address: on the Web, the page's own address.
  final Uri base;
  final http.Client _client;
  Future<int>? _running;

  static const _serverKey = 'sync_server';
  static const _cursorKey = 'sync_cursor';
  static const _pushedKey = 'sync_pushed_at';

  /// Rows changed this close before the last run are sent again, in case a
  /// write landed while that run was reading.
  static const _margin = Duration(seconds: 5);

  /// True when [base] is a MathMe portal.
  Future<bool> available() async {
    try {
      final r = await _client.get(base.resolve('api/ping')).timeout(const Duration(seconds: 5));
      return r.statusCode == 200 && (jsonDecode(r.body) as Map<String, dynamic>)['app'] == 'mathme';
    } catch (_) {
      return false;
    }
  }

  /// One sync. If one is running already, waits for that one.
  /// Returns how many answers came from other devices.
  Future<int> run() => _running ??= _run().whenComplete(() => _running = null);

  Future<int> _run() async {
    final known = await repo.metaValue(_serverKey);
    var added = 0;
    var cursor = int.tryParse(await repo.metaValue(_cursorKey) ?? '') ?? 0;
    var pushedAt = int.tryParse(await repo.metaValue(_pushedKey) ?? '') ?? 0;
    for (var round = 0; round < 2; round++) {
      final startedAt = DateTime.now().millisecondsSinceEpoch;
      final changes = await repo.changesSince(pushedAt == 0 ? 0 : pushedAt - _margin.inMilliseconds);
      var reply = await _post({'cursor': cursor, ...changes});
      final server = reply['server'] as String;
      if (known != null && server != known && round == 0) {
        // A new or reset store on the Mac: send everything and read from the start.
        cursor = 0;
        pushedAt = 0;
        await repo.setMetaValue(_serverKey, server);
        continue;
      }
      await repo.setMetaValue(_serverKey, server);
      added += await repo.mergeRemote(reply);
      cursor = reply['cursor'] as int;
      while (reply['more'] == true) {
        reply = await _post({'cursor': cursor});
        added += await repo.mergeRemote(reply);
        cursor = reply['cursor'] as int;
      }
      await repo.setMetaValue(_cursorKey, '$cursor');
      await repo.setMetaValue(_pushedKey, '$startedAt');
      break;
    }
    return added;
  }

  Future<Map<String, dynamic>> _post(Map<String, dynamic> body) async {
    final r = await _client
        .post(base.resolve('api/sync'), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) throw StateError('Home sync failed (${r.statusCode})');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }
}

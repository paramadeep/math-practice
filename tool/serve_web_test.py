"""Tests for the home portal's sync store and API: make test-server."""
import json
import os
import sys
import tempfile
import threading
import unittest
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import serve_web  # noqa: E402


def learner(id, updated, name='Anbu'):
    return {'id': id, 'name': name, 'board': 'tn', 'grade': 4, 'term': 2, 'createdAt': 1, 'updatedAt': updated}


def session(id, ended=None):
    return {'id': id, 'learnerId': 'L1', 'kind': 'workout', 'skillIds': '[]', 'seed': 's', 'startedAt': 10,
            'endedAt': ended, 'deviceId': 'd1'}


def attempt(id):
    return {'id': id, 'sessionId': 'S1', 'learnerId': 'L1', 'skillId': 'base.facts.mul', 'templateId': 'facts.mul',
            'level': 1, 'correct': True, 'ms': 900, 'expectedMs': 3000, 'answer': '12', 'at': 20, 'deviceId': 'd1'}


class StoreTest(unittest.TestCase):
    def setUp(self):
        self.store = serve_web.Store(':memory:')

    def test_rows_are_shared_and_cursor_moves(self):
        a = self.store.sync({'cursor': 0, 'learners': [learner('L1', 5)], 'attempts': [attempt('A1')]})
        self.assertEqual(len(a['learners']), 1)
        self.assertEqual(len(a['attempts']), 1)
        b = self.store.sync({'cursor': 0})  # a second device gets everything
        self.assertEqual([r['id'] for r in b['attempts']], ['A1'])
        c = self.store.sync({'cursor': b['cursor']})  # nothing new
        self.assertEqual(c['attempts'], [])
        self.assertEqual(c['cursor'], b['cursor'])

    def test_attempts_are_added_once(self):
        self.store.sync({'attempts': [attempt('A1')]})
        self.store.sync({'attempts': [attempt('A1')]})
        self.assertEqual(self.store.counts()['attempts'], 1)

    def test_newest_learner_edit_wins(self):
        self.store.sync({'learners': [learner('L1', 5, 'Anbu')]})
        self.store.sync({'learners': [learner('L1', 3, 'Old name')]})
        self.store.sync({'learners': [learner('L1', 9, 'Anbu K')]})
        got = self.store.sync({'cursor': 0})['learners']
        self.assertEqual([r['name'] for r in got], ['Anbu K'])

    def test_ended_session_replaces_open_one(self):
        self.store.sync({'sessions': [session('S1')]})
        self.store.sync({'sessions': [session('S1', ended=99)]})
        self.store.sync({'sessions': [session('S1')]})  # an old open copy does not undo it
        got = self.store.sync({'cursor': 0})['sessions']
        self.assertEqual(got[0]['endedAt'], 99)

    def test_rows_missing_fields_are_skipped(self):
        bad = attempt('A2')
        del bad['learnerId']
        self.store.sync({'attempts': [bad, {'id': 3}, 'x'], 'learners': 'not a list'})
        self.assertEqual(self.store.counts(), {})

    def test_paging(self):
        old = serve_web.PAGE
        serve_web.PAGE = 2
        try:
            self.store.sync({'attempts': [attempt(f'A{i}') for i in range(5)]})
            seen, cursor, more = [], 0, True
            while more:
                r = self.store.sync({'cursor': cursor})
                seen += [a['id'] for a in r['attempts']]
                cursor, more = r['cursor'], r['more']
            self.assertEqual(sorted(seen), [f'A{i}' for i in range(5)])
        finally:
            serve_web.PAGE = old

    def test_cursor_from_another_store_starts_over(self):
        self.store.sync({'attempts': [attempt('A1')]})
        r = self.store.sync({'cursor': 999})
        self.assertEqual([a['id'] for a in r['attempts']], ['A1'])

    def test_server_id_is_kept(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, 'home.sqlite')
            first = serve_web.Store(path).server
            self.assertEqual(serve_web.Store(path).server, first)


class HttpTest(unittest.TestCase):
    def test_ping_sync_and_files(self):
        with tempfile.TemporaryDirectory() as web:
            with open(os.path.join(web, 'index.html'), 'w') as f:
                f.write('<html>hi</html>')
            store = serve_web.Store(':memory:')
            server = serve_web.make_server(web, 0, store, host='127.0.0.1')
            threading.Thread(target=server.serve_forever, daemon=True).start()
            base = f'http://127.0.0.1:{server.server_address[1]}'
            try:
                ping = json.load(urllib.request.urlopen(base + '/api/ping'))
                self.assertEqual(ping['app'], 'mathme')
                self.assertEqual(ping['server'], store.server)
                req = urllib.request.Request(base + '/api/sync', data=json.dumps({'attempts': [attempt('A1')]}).encode(),
                                             headers={'Content-Type': 'application/json'})
                got = json.load(urllib.request.urlopen(req))
                self.assertEqual([a['id'] for a in got['attempts']], ['A1'])
                page = urllib.request.urlopen(base + '/').read().decode()
                self.assertIn('hi', page)
            finally:
                server.shutdown()
                server.server_close()


if __name__ == '__main__':
    unittest.main()

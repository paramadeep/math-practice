#!/usr/bin/env python3
"""MathMe home portal: serves the web app to the devices on your home Wi-Fi,
and keeps one shared copy of everyone's progress, so a child can use any
device at home. Use the Makefile (`make help`); it calls this script.

  python3 tool/serve_web.py               serve now, in this terminal (Ctrl+C stops)
  python3 tool/serve_web.py --install     serve always: starts when you log in (with
                                          FileVault, that is at machine start) and
                                          restarts if it stops
  python3 tool/serve_web.py --uninstall   stop serving always
  python3 tool/serve_web.py --start | --stop | --restart | --status

Sync: each browser keeps its own copy of the data and sends new rows here
(POST /api/sync) every minute and after each session; it gets back the rows
it has not seen. Learners: the newest edit wins. Sessions: an ended session
replaces an open one. Answers (attempts) never change, so they simply add up.
This Mac's copy: ~/Library/Application Support/MathMe/home.sqlite.
"""
import argparse
import functools
import http.server
import json
import mimetypes
import os
import socket
import sqlite3
import subprocess
import sys
import threading
import uuid

LABEL = 'local.mathme.portal'
PLIST = os.path.expanduser(f'~/Library/LaunchAgents/{LABEL}.plist')
LOG = os.path.expanduser('~/Library/Logs/mathme-portal.log')
DATA = os.path.expanduser('~/Library/Application Support/MathMe/home.sqlite')
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORT = 8765

# Rows the app syncs, the field that decides which copy wins, and the fields
# a row must have (others are optional).
KINDS = {
    'learners': ('updatedAt', ('id', 'name', 'board', 'grade', 'term', 'createdAt', 'updatedAt')),
    'sessions': ('endedAt', ('id', 'learnerId', 'kind', 'skillIds', 'seed', 'startedAt', 'deviceId')),
    'attempts': (None, ('id', 'sessionId', 'learnerId', 'skillId', 'templateId', 'level', 'correct', 'ms',
                        'expectedMs', 'answer', 'at', 'deviceId')),
}
PAGE = 5000  # rows per sync reply; the app asks again while "more" is true
MAX_BODY = 64 << 20

mimetypes.add_type('application/wasm', '.wasm')
mimetypes.add_type('text/javascript', '.js')
mimetypes.add_type('application/json', '.json')


# ---------------------------------------------------------------- sync store

class Store:
    """The shared copy of all learners, sessions and attempts (SQLite)."""

    def __init__(self, path):
        if path != ':memory:':
            os.makedirs(os.path.dirname(path), exist_ok=True)
        self.db = sqlite3.connect(path, check_same_thread=False)
        self.lock = threading.Lock()
        with self.lock:
            self.db.executescript('''
                CREATE TABLE IF NOT EXISTS rows (
                  kind TEXT NOT NULL, id TEXT NOT NULL, seq INTEGER NOT NULL,
                  stamp INTEGER NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id));
                CREATE INDEX IF NOT EXISTS rows_seq ON rows (seq);
                CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
            ''')
            row = self.db.execute("SELECT value FROM meta WHERE key = 'server'").fetchone()
            if row is None:
                # A new id means a new, empty store: apps then send everything again.
                self.server = uuid.uuid4().hex
                self.db.execute("INSERT INTO meta VALUES ('server', ?)", (self.server,))
            else:
                self.server = row[0]
            self.db.commit()

    def sync(self, payload):
        """Merges the rows a device sends; returns the rows after its cursor."""
        try:
            cursor = int(payload.get('cursor') or 0)
        except (TypeError, ValueError):
            cursor = 0
        with self.lock:
            seq = self.db.execute('SELECT COALESCE(MAX(seq), 0) FROM rows').fetchone()[0]
            if cursor > seq:
                cursor = 0  # the device knows a newer store than this one: start over
            for kind, (stamp_field, required) in KINDS.items():
                rows = payload.get(kind) or []
                if not isinstance(rows, list):
                    continue
                for row in rows:
                    if not isinstance(row, dict) or any(row.get(k) is None for k in required):
                        continue
                    rid = row['id']
                    if not isinstance(rid, str) or not rid:
                        continue
                    try:
                        stamp = int(row.get(stamp_field) or 0) if stamp_field else 0
                    except (TypeError, ValueError):
                        continue
                    old = self.db.execute('SELECT stamp FROM rows WHERE kind = ? AND id = ?', (kind, rid)).fetchone()
                    if old is not None and stamp <= old[0]:
                        continue
                    seq += 1
                    self.db.execute('INSERT OR REPLACE INTO rows (kind, id, seq, stamp, body) VALUES (?, ?, ?, ?, ?)',
                                    (kind, rid, seq, stamp, json.dumps(row, separators=(',', ':'))))
            self.db.commit()
            found = self.db.execute('SELECT kind, seq, body FROM rows WHERE seq > ? ORDER BY seq LIMIT ?',
                                    (cursor, PAGE + 1)).fetchall()
        more = len(found) > PAGE
        found = found[:PAGE]
        out = {'server': self.server, 'cursor': found[-1][1] if found else cursor, 'more': more}
        for kind in KINDS:
            out[kind] = []
        for kind, _, body in found:
            out[kind].append(json.loads(body))
        return out

    def counts(self):
        with self.lock:
            rows = self.db.execute('SELECT kind, COUNT(*) FROM rows GROUP BY kind').fetchall()
        return {k: n for k, n in rows}


# ---------------------------------------------------------------- web server

class Handler(http.server.SimpleHTTPRequestHandler):
    store = None  # set by make_server()

    def end_headers(self):
        # Check for a newer file on every load, so a rebuild shows up at once.
        self.send_header('Cache-Control', 'no-cache')
        super().end_headers()

    def log_message(self, fmt, *args):
        pass

    def log_request(self, code='-', size='-'):
        # Page opens and errors only: enough to see which devices connect.
        path = self.path.split('?')[0]
        try:
            status = int(code)
        except (TypeError, ValueError):
            status = 0
        if path == '/' or status >= 400:
            import time
            print(f'{time.strftime("%Y-%m-%d %H:%M:%S")} {self.client_address[0]} {self.command} {path} {status}', flush=True)

    def do_GET(self):
        if self.path.split('?')[0] == '/api/ping':
            return self._json({'app': 'mathme', 'sync': 1, 'server': self.store.server})
        return super().do_GET()

    def do_POST(self):
        if self.path.split('?')[0] != '/api/sync':
            return self.send_error(404)
        try:
            n = int(self.headers.get('Content-Length') or 0)
        except ValueError:
            n = -1
        if n <= 0 or n > MAX_BODY:
            return self.send_error(413 if n > MAX_BODY else 400)
        try:
            payload = json.loads(self.rfile.read(n))
        except ValueError:
            return self.send_error(400, 'Bad JSON')
        if not isinstance(payload, dict):
            return self.send_error(400, 'Expected an object')
        self._json(self.store.sync(payload))

    def _json(self, obj):
        body = json.dumps(obj, separators=(',', ':')).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


def make_server(web_dir, port, store, host='0.0.0.0'):
    handler = functools.partial(type('PortalHandler', (Handler,), {'store': store}), directory=web_dir)
    http.server.ThreadingHTTPServer.allow_reuse_address = True
    return http.server.ThreadingHTTPServer((host, port), handler)


def addresses(port):
    out = []
    try:
        name = subprocess.run(['scutil', '--get', 'LocalHostName'], capture_output=True, text=True).stdout.strip()
        if name:
            out.append((f'http://{name}.local:{port}', 'iPhone, iPad, Mac; stays the same'))
    except OSError:
        pass
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(('192.0.2.1', 9))  # no packet is sent; this picks the Wi-Fi address
            out.append((f'http://{s.getsockname()[0]}:{port}', 'any device; changes if the Mac gets a new address'))
    except OSError:
        pass
    return out


def serve(web_dir, port, data):
    if not os.path.isfile(os.path.join(web_dir, 'index.html')):
        sys.exit(f'No web build in {web_dir}. Run: make build')
    store = Store(data)
    with make_server(web_dir, port, store) as server:
        print(f'MathMe is served from {web_dir}; progress copy in {data}', flush=True)
        for url, note in addresses(port):
            print(f'  open {url}   ({note})', flush=True)
        server.serve_forever()


# ---------------------------------------------------------------- login item

def _launchctl(*args):
    return subprocess.run(['launchctl', *args], capture_output=True, text=True)


def _running_pid():
    out = _launchctl('print', f'gui/{os.getuid()}/{LABEL}')
    if out.returncode != 0:
        return None, False
    pid = next((line.split('=')[1].strip() for line in out.stdout.splitlines() if line.strip().startswith('pid =')), None)
    return pid, True


def install(web_dir, port, data):
    plist = f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>{LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/python3</string>
    <string>{os.path.abspath(__file__)}</string>
    <string>--dir</string><string>{web_dir}</string>
    <string>--port</string><string>{port}</string>
    <string>--data</string><string>{data}</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>{LOG}</string>
  <key>StandardErrorPath</key><string>{LOG}</string>
</dict>
</plist>
"""
    _launchctl('bootout', f'gui/{os.getuid()}/{LABEL}')
    os.makedirs(os.path.dirname(PLIST), exist_ok=True)
    with open(PLIST, 'w') as f:
        f.write(plist)
    out = _launchctl('bootstrap', f'gui/{os.getuid()}', PLIST)
    if out.returncode != 0:
        sys.exit(f'launchctl bootstrap failed: {out.stderr.strip()}')
    print(f'Installed. It starts when you log in (with FileVault on, that is at machine start)'
          f' and restarts if it stops.')
    status(port, data)


def uninstall():
    _launchctl('bootout', f'gui/{os.getuid()}/{LABEL}')
    if os.path.exists(PLIST):
        os.remove(PLIST)
        print('Removed. MathMe is no longer served. Progress copy kept in ' + DATA)
    else:
        print('Not installed.')


def start():
    if not os.path.exists(PLIST):
        sys.exit('Not installed. Run: make install')
    _, loaded = _running_pid()
    out = _launchctl('kickstart', f'gui/{os.getuid()}/{LABEL}') if loaded else _launchctl('bootstrap', f'gui/{os.getuid()}', PLIST)
    if out.returncode != 0:
        sys.exit(f'Could not start: {out.stderr.strip()}')
    print('Started.')


def stop():
    out = _launchctl('bootout', f'gui/{os.getuid()}/{LABEL}')
    print('Stopped. It starts again at the next login, or with: make start' if out.returncode == 0 else 'It was not running.')


def restart():
    if not os.path.exists(PLIST):
        sys.exit('Not installed. Run: make install')
    _, loaded = _running_pid()
    out = _launchctl('kickstart', '-k', f'gui/{os.getuid()}/{LABEL}') if loaded else _launchctl('bootstrap', f'gui/{os.getuid()}', PLIST)
    if out.returncode != 0:
        sys.exit(f'Could not restart: {out.stderr.strip()}')
    print('Restarted.')


def status(port, data):
    pid, loaded = _running_pid()
    installed = os.path.exists(PLIST)
    state = f'running (pid {pid})' if pid else ('loaded, not running' if loaded else 'not running')
    print(f'MathMe portal: {state}; {"starts at login" if installed else "not installed (make install)"}')
    for url, note in addresses(port):
        print(f'  open {url}   ({note})')
    index = os.path.join(ROOT, 'build', 'web', 'index.html')
    if os.path.exists(index):
        import time
        built = time.strftime('%Y-%m-%d %H:%M', time.localtime(os.path.getmtime(os.path.join(ROOT, 'build', 'web', 'main.dart.js'))))
        print(f'  web app built {built}')
    else:
        print('  no web build yet (make build)')
    if os.path.exists(data):
        try:
            db = sqlite3.connect(f'file:{data}?mode=ro', uri=True)
            n = dict(db.execute('SELECT kind, COUNT(*) FROM rows GROUP BY kind').fetchall())
            db.close()
            print(f'  progress copy: {n.get("learners", 0)} learners, {n.get("attempts", 0)} answers ({data})')
        except sqlite3.Error:
            print(f'  progress copy: {data}')
    print(f'  log: {LOG}')


def main():
    p = argparse.ArgumentParser(description='MathMe home portal.')
    p.add_argument('--dir', default=os.path.join(ROOT, 'build', 'web'))
    p.add_argument('--port', type=int, default=PORT)
    p.add_argument('--data', default=DATA)
    g = p.add_mutually_exclusive_group()
    for name in ('install', 'uninstall', 'start', 'stop', 'restart', 'status'):
        g.add_argument(f'--{name}', action='store_true')
    a = p.parse_args()
    web_dir = os.path.abspath(a.dir)
    if a.install:
        install(web_dir, a.port, a.data)
    elif a.uninstall:
        uninstall()
    elif a.start:
        start()
    elif a.stop:
        stop()
    elif a.restart:
        restart()
    elif a.status:
        status(a.port, a.data)
    else:
        serve(web_dir, a.port, a.data)


if __name__ == '__main__':
    main()

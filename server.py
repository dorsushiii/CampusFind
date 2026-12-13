"""Optional small-group CampusFind server. Run with Python 3.10+."""
import argparse
import base64
import hashlib
import json
import re
import sqlite3
import uuid
from contextlib import closing
from datetime import date, datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from mimetypes import guess_type
from urllib.parse import urlsplit

WEB = Path(__file__).resolve().parent / 'build' / 'web'
FIELDS = {'title': 60, 'location': 80, 'category': 20, 'kind': 5, 'date': 10,
          'description': 500, 'contact': 120, 'photo': 1000000}


def validated(data):
    if not isinstance(data, dict):
        raise ValueError
    report = {}
    for name, limit in FIELDS.items():
        value = data.get(name, '')
        if not isinstance(value, str) or len(value) > limit:
            raise ValueError
        report[name] = value.strip()
        if not report[name] and name not in ('photo', 'description'):
            raise ValueError
    if report['kind'] not in ('Lost', 'Found') or not re.fullmatch(
            r'[^@\s]+@[^@\s]+\.[^@\s]+', report['contact']):
        raise ValueError
    date.fromisoformat(report['date'])
    if report['photo']:
        image = base64.b64decode(report['photo'], validate=True)
        if not image.startswith((b'\xff\xd8\xff', b'\x89PNG\r\n\x1a\n', b'RIFF')):
            raise ValueError
    report.update(id=uuid.uuid4().hex, created=datetime.now(timezone.utc).isoformat(),
                  resolved=False)
    return report


class Board(ThreadingHTTPServer):
    def __init__(self, address, database, origin=None):
        self.database, self.origin = database, origin
        with closing(sqlite3.connect(database)) as db:
            db.execute('CREATE TABLE IF NOT EXISTS reports '
                       '(id TEXT PRIMARY KEY, owner TEXT, body TEXT)')
        super().__init__(address, Handler)


class Handler(BaseHTTPRequestHandler):
    def respond(self, status, data=None, mime='application/json'):
        body = data if isinstance(data, bytes) else json.dumps(data).encode()
        self.send_response(status)
        if self.server.origin:
            self.send_header('Access-Control-Allow-Origin', self.server.origin)
            self.send_header('Access-Control-Allow-Headers', 'Content-Type, X-Board-Key')
            self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
        self.send_header('Content-Type', mime)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        self.respond(204, b'')

    def do_GET(self):
        path = urlsplit(self.path).path
        if path == '/reports':
            return self.api(path)
        file = (WEB / (path.lstrip('/') or 'index.html')).resolve()
        if not file.is_relative_to(WEB) or not file.is_file():
            return self.respond(404)
        self.respond(200, file.read_bytes(), guess_type(file)[0] or 'application/octet-stream')

    def do_POST(self):
        self.api(urlsplit(self.path).path)

    def api(self, path):
        key = self.headers.get('X-Board-Key', '')
        if not re.fullmatch('[a-f0-9]{64}', key):
            return self.respond(401)
        owner = hashlib.sha256(key.encode()).hexdigest()
        with closing(sqlite3.connect(self.server.database)) as db, db:
            if self.command == 'GET':
                reports = []
                for body, author in db.execute('SELECT body, owner FROM reports ORDER BY rowid DESC'):
                    item = json.loads(body)
                    if author == owner or not item['resolved']:
                        reports.append(dict(item, mine=owner == author))
                return self.respond(200, reports)
            if path == '/reports':
                try:
                    length = int(self.headers.get('Content-Length', '0'))
                    if not 0 < length <= 1010000:
                        return self.respond(413)
                    item = validated(json.loads(self.rfile.read(length)))
                except ValueError:
                    return self.respond(400)
                db.execute('INSERT INTO reports VALUES (?,?,?)',
                           (item['id'], owner, json.dumps(item)))
                db.commit()
                return self.respond(201, dict(item, mine=True))
            match = re.fullmatch(r'/reports/([a-f0-9]{32})/(resolve|delete)', path)
            if not match:
                return self.respond(404)
            item_id, action = match.groups()
            statement = ("UPDATE reports SET body=json_set(body,'$.resolved',json('true'))"
                         if action == 'resolve' else 'DELETE FROM reports')
            count = db.execute(statement + ' WHERE id=? AND owner=?', (item_id, owner)).rowcount
            db.commit()
            return self.respond(200 if count else 404, {'updated': bool(count)})


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--host', default='127.0.0.1')
    parser.add_argument('--port', type=int, default=3000)
    parser.add_argument('--database', default='campus.sqlite')
    parser.add_argument('--origin', help='Exact HTTPS origin of a separate FlutterFlow web client')
    args = parser.parse_args()
    with Board((args.host, args.port), args.database, args.origin) as server:
        server.serve_forever()

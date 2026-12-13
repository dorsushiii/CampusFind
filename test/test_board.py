import json
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from server import Board


class BoardTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.server = Board(('127.0.0.1', 0), Path(directory.name) / 'items.sqlite')
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def request(self, user, body=None, path=''):
        request = urllib.request.Request(
            f'http://127.0.0.1:{self.server.server_port}/reports{path}',
            data=None if body is None else json.dumps(body).encode(),
            headers={'X-Board-Key': user * 64, 'Content-Type': 'application/json'})
        with urllib.request.urlopen(request, timeout=5) as response:
            return json.load(response)

    def test_shared_board(self):
        report = dict(title='Keys', location='Library', category='Keys',
                      kind='Found', contact='reporter@example.org', date='2026-06-01')
        item = self.request('a', report)
        self.assertTrue(item['mine'])
        other, = self.request('b')
        self.assertFalse(other['mine'])
        self.assertEqual(other['contact'], report['contact'])
        path = '/' + item['id']
        for action in ('/resolve', '/delete'):
            with self.assertRaises(urllib.error.HTTPError) as error:
                self.request('b', {}, path + action)
            self.assertEqual(error.exception.code, 404)
        self.request('a', {}, path + '/resolve')
        self.assertEqual(self.request('b'), [])
        self.assertTrue(self.request('a')[0]['resolved'])
        self.request('a', {}, path + '/delete')
        self.assertEqual(self.request('a'), [])

    def test_incomplete_report(self):
        with self.assertRaises(urllib.error.HTTPError) as error:
            self.request('a', {'title': 'Missing bag'})
        self.assertEqual(error.exception.code, 400)
        self.assertEqual(self.request('a'), [])


if __name__ == '__main__':
    unittest.main()

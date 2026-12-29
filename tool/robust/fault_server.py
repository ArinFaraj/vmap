"""Hands on what tool/fixed_views/tile_server.py serves, and spoils it.

    python3 tool/robust/fault_server.py <port> <port of the tile server>

GET /mode/<name> sets what is done from then on to about a third of the tiles,
chosen by address: well, fail, gone, empty, garbage, flipped, cut, short, hang.
"""
import http.client
import http.server
import random
import sys
import time
import zlib

PORT, BEHIND = int(sys.argv[1]), int(sys.argv[2])
mode = 'well'


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def do_GET(self):
        global mode
        if self.path.startswith('/mode/'):
            mode = self.path[6:]
            return self.answer(200, b'ok', {})
        behind = http.client.HTTPConnection('127.0.0.1', BEHIND, timeout=60)
        behind.request('GET', self.path)
        reply = behind.getresponse()
        body = reply.read().replace(b'127.0.0.1:%d' % BEHIND, b'127.0.0.1:%d' % PORT)
        behind.close()
        headers = {k: v for k, v in reply.getheaders()
                   if k in ('Content-Type', 'Content-Encoding')}
        at = zlib.crc32(self.path.encode())
        tile = '/planet/' in self.path or self.path.startswith('/dem/')
        now = mode if tile and at % 3 == 0 else 'well'
        chance = random.Random(at)
        if now == 'fail':
            return self.answer(500, b'', {})
        if now == 'gone':
            return self.answer(404, b'', {})
        if now == 'empty':
            body = b''
            headers.pop('Content-Encoding', None)
        elif now == 'garbage':
            body = chance.randbytes(len(body))
            headers.pop('Content-Encoding', None)
        elif now in ('flipped', 'cut'):
            if headers.pop('Content-Encoding', None):
                body = zlib.decompress(body, 31)
            if now == 'cut':
                body = body[:len(body) * chance.randrange(10, 90) // 100]
            elif body:
                body = bytearray(body)
                for _ in range(1 + len(body) // 5000):
                    body[chance.randrange(len(body))] = chance.randrange(256)
                body = bytes(body)
        elif now == 'hang':
            time.sleep(20)
        self.answer(reply.status, body, headers, short=now == 'short')

    def answer(self, status, body, headers, short=False):
        self.send_response(status)
        for k, v in headers.items():
            self.send_header(k, v)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body[:len(body) // 2] if short else body)
        if short:
            self.close_connection = True

    def handle(self):
        try:
            super().handle()
        except OSError:
            pass

    def log_message(self, *args):
        pass


http.server.ThreadingHTTPServer.request_queue_size = 512
http.server.ThreadingHTTPServer(('127.0.0.1', PORT), Handler).serve_forever()

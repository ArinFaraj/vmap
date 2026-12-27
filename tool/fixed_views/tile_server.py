"""Serves OpenFreeMap styles and tiles, and elevation, from a cache on disk.

    python3 tool/fixed_views/tile_server.py <port> <cache dir> [web root]

What is not in the cache is fetched once and kept, so every later run draws
the same map. /style/<name>/<changes> is a style with a comma separated list
of changes made to it; anything not known here comes from the web root.
"""
import functools
import hashlib
import http.server
import json
import os
import sys
import threading
import time
import urllib.error
import urllib.request

PORT, CACHE = int(sys.argv[1]), sys.argv[2]
ROOT = sys.argv[3] if len(sys.argv) > 3 else CACHE
HERE = f'http://127.0.0.1:{PORT}'
OFM = 'https://tiles.openfreemap.org/'
FONTS = 'https://fonts.gstatic.com/'
DEM = 'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/'


def get(url):
    path = os.path.join(CACHE, hashlib.sha1(url.encode()).hexdigest())
    if os.path.exists(path):
        with open(path, 'rb') as f:
            return f.read()
    request = urllib.request.Request(url, headers={'User-Agent': 'vmap-bench'})
    for attempt in range(4):
        try:
            body = urllib.request.urlopen(request, timeout=30).read()
            break
        except urllib.error.HTTPError as e:
            if e.code in (204, 404):
                body = b''
                break
        except OSError:
            pass
        time.sleep(attempt)
    else:
        raise OSError(f'cannot fetch {url}')
    part = f'{path}.{threading.get_ident()}'
    with open(part, 'wb') as f:
        f.write(body)
    os.replace(part, path)
    return body


def style(name, changes):
    s = json.loads(get(f'{OFM}styles/{name}'))
    tiles = json.loads(get(f'{OFM}planet'))['tiles'][0]
    s['sprite'] = s['sprite'].replace(OFM, f'{HERE}/ofm/')
    s['glyphs'] = f'{HERE}/ofm/fonts/{{fontstack}}/{{range}}.pbf'
    s['sources'] = {'openmaptiles': {
        'type': 'vector', 'tiles': [tiles.replace(OFM, f'{HERE}/ofm/')],
        'minzoom': 0, 'maxzoom': 14}}
    layers = [l for l in s['layers'] if l['type'] != 'raster']
    dem = {'type': 'raster-dem', 'tiles': [f'{HERE}/dem/{{z}}/{{x}}/{{y}}.png'],
           'encoding': 'terrarium', 'tileSize': 256, 'maxzoom': 13}
    if 'sky' in changes:
        s['sky'] = {}
    if 'globe' in changes:
        s['projection'] = {'type': 'globe'}
    if 'terrain' in changes:
        s['sources']['dem'] = dem
        s['terrain'] = {'source': 'dem', 'exaggeration': 1.5}
    if 'nolabels' in changes:
        layers = [l for l in layers if l['type'] != 'symbol']
    if 'nobuildings' in changes:
        layers = [l for l in layers if l['type'] != 'fill-extrusion']
    for change in ('shadeabove', 'shadebelow'):
        if change in changes:
            s['sources']['shade'] = dem
            at = 1 if change == 'shadebelow' else next(
                i for i, l in enumerate(layers) if l['type'] == 'symbol')
            layers.insert(at, {
                'id': 'shade', 'type': 'hillshade', 'source': 'shade',
                'paint': {'hillshade-exaggeration': 1}})
    s['layers'] = layers
    return json.dumps(s).encode()


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def end_headers(self):
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
        self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
        self.send_header('Cross-Origin-Resource-Policy', 'cross-origin')
        super().end_headers()

    def do_GET(self):
        path = self.path.split('?')[0].strip('/')
        kind, _, rest = path.partition('/')
        kind_type = 'application/x-protobuf'
        try:
            if kind == 'style':
                name, _, changes = rest.partition('/')
                body = style(name, changes.split(','))
                kind_type = 'application/json'
            elif kind == 'planet':
                body = get(f'{OFM}planet').replace(OFM.encode(), f'{HERE}/ofm/'.encode())
                kind_type = 'application/json'
            elif kind == 'ofm':
                body = get(OFM + rest)
            elif kind == 'dem':
                body = get(DEM + rest)
            elif kind == 'gstatic':
                body = get(FONTS + rest)
            else:
                return super().do_GET()
        except OSError as e:
            print(e, file=sys.stderr)
            self.send_response(502)
            self.send_header('Content-Length', '0')
            return self.end_headers()
        if path.endswith('.json'):
            kind_type = 'application/json'
        elif body[:4] == b'\x89PNG':
            kind_type = 'image/png'
        elif kind == 'gstatic':
            kind_type = 'font/woff2'
        self.send_response(200 if body else 204 if '/planet/' in path else 404)
        self.send_header('Content-Type', kind_type)
        self.send_header('Content-Length', str(len(body)))
        if body[:2] == b'\x1f\x8b':
            self.send_header('Content-Encoding', 'gzip')
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


os.makedirs(CACHE, exist_ok=True)
http.server.ThreadingHTTPServer.request_queue_size = 512
http.server.ThreadingHTTPServer(
    ('127.0.0.1', PORT),
    functools.partial(Handler, directory=ROOT)).serve_forever()

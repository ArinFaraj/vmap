import http.server,sqlite3,json,os,urllib.parse,threading,sys,functools
ROOT='/tmp/data'
PORT=int(sys.argv[1]) if len(sys.argv)>1 else 8901
STATIC=sys.argv[2] if len(sys.argv)>2 else '/tmp/data/site'
loc=threading.local()
def db():
    if not hasattr(loc,'d'): loc.d=sqlite3.connect(ROOT+'/zurich.mbtiles')
    return loc.d
base='http://127.0.0.1:%d'%PORT
def style(name,extra):
    s=json.load(open(f'{ROOT}/ofm/styles/styles/{name}/style.json'))
    s['sprite']=base+'/sprites/ofm'; s['glyphs']=base+'/fonts/{fontstack}/{range}.pbf'
    s['layers']=[l for l in s['layers'] if l['type']!='raster']
    s['sources']={'openmaptiles':{'type':'vector','tiles':[base+'/tiles/{z}/{x}/{y}.pbf'],'minzoom':0,'maxzoom':14}}
    if 'terrain' in extra:
        s['sources']['dem']={'type':'raster-dem','tiles':[base+'/dem/{z}/{x}/{y}.png'],'encoding':'terrarium','tileSize':256,'maxzoom':13}
        s['terrain']={'source':'dem','exaggeration':1.5}
    if 'globe' in extra: s['projection']={'type':'globe'}
    if 'nolabels' in extra: s['layers']=[l for l in s['layers'] if l['type']!='symbol']
    if 'sky' in extra: s['sky']={}
    if 'empty' in extra: s['layers']=[l for l in s['layers'] if l['type']=='background']; s['sources']={}
    return json.dumps(s).encode()
class H(http.server.SimpleHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def out(self,b,ct,enc=None,code=200):
        self.send_response(code); self.send_header('Content-Type',ct); self.send_header('Content-Length',str(len(b)))
        if enc: self.send_header('Content-Encoding',enc)
        self.end_headers(); self.wfile.write(b)
    def end_headers(self):
        self.send_header('Access-Control-Allow-Origin','*'); self.send_header('Cross-Origin-Opener-Policy','same-origin'); self.send_header('Cross-Origin-Embedder-Policy','require-corp'); self.send_header('Cross-Origin-Resource-Policy','cross-origin'); self.send_header('Cache-Control','max-age=3600' if '/tiles/' in self.path else 'no-cache')
        super().end_headers()
    def do_GET(self):
        p=urllib.parse.unquote(self.path.split('?')[0]).strip('/').split('/')
        if p[0]=='style': return self.out(style(p[1],p[2].split(',') if len(p)>2 else []),'application/json')
        if p[0]=='tiles':
            z,x,y=int(p[1]),int(p[2]),int(p[3].split('.')[0])
            r=db().execute('select tile_data from tiles where zoom_level=? and tile_column=? and tile_row=?',(z,x,(1<<z)-1-y)).fetchone()
            if r is None and z<=6:
                r=db().execute('select tile_data from tiles where zoom_level=?',(z,)).fetchone()
            return self.out(r[0],'application/x-protobuf','gzip') if r else self.out(b'','application/x-protobuf',None,204)
        if p[0]=='fonts':
            f=f'{ROOT}/fonts/{p[1]}/{p[2]}'
            return self.out(open(f,'rb').read(),'application/x-protobuf') if os.path.exists(f) else self.out(b'','text/plain',None,404)
        if p[0]=='sprites': return self.out(open(f'{ROOT}/ofm/styles/sprites/sprites/ofm_f384/{p[1]}','rb').read(),'image/png' if p[1].endswith('png') else 'application/json')
        if p[0]=='dem':
            f=f'{ROOT}/dem/{p[1]}-{p[2]}-{p[3]}'
            return self.out(open(f,'rb').read(),'image/png') if os.path.exists(f) else self.out(b'','text/plain',None,404)
        return super().do_GET()
    def log_message(self,*a): pass
os.makedirs(STATIC,exist_ok=True)
http.server.ThreadingHTTPServer.request_queue_size=256
http.server.ThreadingHTTPServer(('127.0.0.1',PORT),functools.partial(H,directory=STATIC)).serve_forever()

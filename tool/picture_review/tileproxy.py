# /<host>/<path> -> https, cached on disk
import http.server,os,sys,urllib.request,hashlib,threading
C='/home/user/ref/tcache'; os.makedirs(C,exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def do_GET(s):
        f=C+'/'+hashlib.sha1(s.path.encode()).hexdigest(); code=200
        if os.path.exists(f): b=open(f,'rb').read()
        else:
            for t in range(4):
                try:
                    b=urllib.request.urlopen(urllib.request.Request('https:/'+s.path,headers={'User-Agent':'map-review'}),timeout=30).read(); open(f+'.%d'%threading.get_ident(),'wb').write(b); os.replace(f+'.%d'%threading.get_ident(),f); break
                except urllib.error.HTTPError as e: code,b=e.code,b''; break
                except Exception as e: code,b=502,b''
        s.send_response(code); s.send_header('Access-Control-Allow-Origin','*'); s.send_header('Content-Length',str(len(b)))
        ct='application/json' if b[:1] in b'{[' and b else 'application/octet-stream'
        if b[:2]==b'\x1f\x8b': s.send_header('Content-Encoding','gzip')
        s.send_header('Content-Type',ct); s.end_headers(); s.wfile.write(b)
    def log_message(s,*a): pass
http.server.ThreadingHTTPServer.request_queue_size=512
http.server.ThreadingHTTPServer(('127.0.0.1',3902),H).serve_forever()

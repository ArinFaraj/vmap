import json,sys
v=[];cur=[]
for l in open(sys.argv[1]):
    if 'TILE {' in l: cur.append(json.loads(l[l.index('{'):]))
    if 'VIEW {' in l:
        d=json.loads(l[l.index('{'):]); 
        # last build per id
        t=cur
        s=lambda k:sum(x[k] for x in t)
        n=len(t)
        print(d['name'],'n',n,'verts',s('verts'),'once',s('onceVerts'),'x%.2f'%(s('verts')/max(1,s('onceVerts'))),'idx',s('idx'),'outline',s('outlineIdx'),'onceIdx',s('onceIdx'),'int%%%.2f'%(s('intVerts')/max(1,s('verts'))),'MB flat v %.1f i %.1f'%(s('verts')*24/1e6,s('idx')*4/1e6),'ex v',s('exVerts'),'MB %.1f i %.1f'%(s('exBytes')/1e6,s('exIdx')*4/1e6),'slots',s('slots'),'seg',s('segments'))
        print('   ms sum decode %.0f build %.0f stream %.0f shape %.0f'%tuple(s(k) for k in('decodeMs','buildMs','streamMs','shapeMs')))
        b=max(t,key=lambda x:x['verts']+x['exVerts']*2); print('   biggest',b)
        cur=[]

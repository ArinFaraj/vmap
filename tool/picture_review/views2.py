import json,os
P='http://127.0.0.1:3902/'
def S(n):
    s=json.loads(open(n+'.json').read().replace('https://tiles.openfreemap.org',P+'tiles.openfreemap.org'))
    v=s['sources']['openmaptiles']; v['url']='http://127.0.0.1:3900/tj.json'; return s
SKY={'sky-color':'#7DB7F0','horizon-color':'#D9ECFB','fog-color':'#EEF5FB','sky-horizon-blend':.6,'horizon-fog-blend':.7,'fog-ground-blend':.4}
DEM={'type':'raster-dem','tiles':[P+'s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'],'encoding':'terrarium','tileSize':256,'maxzoom':14}
def terr(s,b='water'):
    s['sources'].update(dem=DEM,shade=DEM); i=[l['id'] for l in s['layers']].index(b)
    s['layers'].insert(i,{'id':'hs','type':'hillshade','source':'shade','paint':{'hillshade-exaggeration':.5}}); s['terrain']={'source':'dem','exaggeration':1.3}; return s
V={'nyc-3d':('liberty',-74.0095,40.7075,15.6,70,30,'sky'),'nyc-far':('liberty',-74.0095,40.7075,14.5,80,20,'sky'),'nyc-flat':('liberty',-73.985,40.75,13,0,0,''),
'paris16':('liberty',2.3364,48.8606,16,0,0,''),'paris-tilt':('liberty',2.2945,48.8584,16,60,-40,'sky'),'tokyo14':('liberty',139.7006,35.6895,14,0,0,''),'dubai-3d':('liberty',55.2744,25.1972,15.3,72,-20,'sky'),
'erbil-tilt':('liberty',44.0092,36.1912,15.5,55,30,''),'amalfi':('liberty',14.6,40.63,11.5,0,0,''),'amalfi-terrain':('liberty',14.6,40.65,12.2,70,20,'sky terr'),'zermatt':('liberty',7.7,45.99,12.5,72,200,'sky terr'),
'bright-london':('bright',-0.1,51.51,14,0,0,''),'positron-berlin':('positron',13.39,52.517,13,0,0,''),'globe':('liberty',30,30,1.7,0,0,'globe'),'europe5':('liberty',10,48,4.6,0,0,''),
'b-light-erbil':('b:light',44.0092,36.1912,14.5,0,0,''),'b-dark-nyc':('b:dark',-74.0095,40.7075,15.6,70,30,''),'b-light-nyc':('b:light',-74.0095,40.7075,15.6,70,30,''),'b-light-paris':('b:light',2.3364,48.8606,15,0,0,'')}
for k,(st,lo,la,z,p,b,f) in V.items():
    t={'width':640,'height':440,'pixelRatio':2,'maxPitch':85}
    if st[:2]=='b:': s={'version':8,'sources':{},'layers':[]}; t['builtin']=st[2:]
    else: s=S(st)
    if 'terr' in f: s=terr(s)
    if 'sky' in f: s['sky']=SKY
    if 'globe' in f: s['projection']={'type':'globe'}; s['sky']={'atmosphere-blend':.8}
    s.update(center=[lo,la],zoom=z,pitch=p,bearing=b,metadata={'test':t})
    d='v2/render/tests/'+k; os.makedirs(d,exist_ok=True); json.dump(s,open(d+'/style.json','w'))

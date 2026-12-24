import json,os
A='/home/user/ref/mlgl/test/integration/assets/styles/'
def fix(s,maxz):
    s=json.loads(json.dumps(s).replace('http://localhost:2901','http://127.0.0.1:3901'))
    for v in s['sources'].values(): v['minzoom']=v['maxzoom']=maxz
    return s
sf=fix(json.load(open(A+'sanfrancisco.json')),15); ch=fix(json.load(open(A+'chicago.json')),13); ne=fix(json.load(open(A+'nepal.json')),13); no=fix(json.load(open(A+'norway.json')),12)
src=list(sf['sources'])[0]
def b3(s,op=1,color='#e6e1da',**p):
    s=json.loads(json.dumps(s)); i=next((k for k,l in enumerate(s['layers']) if l['type']=='symbol'),len(s['layers']))
    s['layers']=[l for l in s['layers'] if l.get('source-layer')!='building']
    i=next((k for k,l in enumerate(s['layers']) if l['type']=='symbol'),len(s['layers']))
    s['layers'].insert(i,{'id':'b3','type':'fill-extrusion','source':list(s['sources'])[0],'source-layer':'building','filter':['==','extrude','true'],'paint':{'fill-extrusion-color':color,'fill-extrusion-height':['get','height'],'fill-extrusion-base':['get','min_height'],'fill-extrusion-opacity':op,**p}})
    return s
DEM={'type':'raster-dem','tiles':['http://127.0.0.1:3902/s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'],'encoding':'terrarium','tileSize':256,'maxzoom':14}
SKY={'sky-color':'#7DB7F0','horizon-color':'#D9ECFB','fog-color':'#EEF5FB','sky-horizon-blend':.6,'horizon-fog-blend':.7,'fog-ground-blend':.4}
def terr(s,ex=1.5):
    s=json.loads(json.dumps(s)); s['sources'].update(dem=DEM,shade=DEM); i=next((k for k,l in enumerate(s['layers']) if l['type'] in('line','symbol')),len(s['layers']))
    s['layers'].insert(i,{'id':'hs','type':'hillshade','source':'shade','paint':{'hillshade-exaggeration':.5}}); s['terrain']={'source':'dem','exaggeration':ex}; s['sky']=SKY; return s
night=json.loads(json.dumps(b3(sf,1,'#2a3350'))); 
for l in night['layers']:
    if l['type']=='background': l['paint']={'background-color':'#0f1626'}
    if l['type']=='fill': l['paint']={'fill-color':'#18243a'}
    if l['type']=='line': l['paint']={'line-color':'#4a5878','line-width':2}
    if l['type']=='symbol': l['paint']={'text-color':'#c8d2e8','text-halo-color':'#0f1626','text-halo-width':1.2}
night['light']={'anchor':'map','color':'#8fa6ff','intensity':.4,'position':[1.2,120,60]}; night['sky']={'sky-color':'#0a1022','horizon-color':'#26345a','fog-color':'#141d33'}
relief={'version':8,'glyphs':sf['glyphs'],'sources':{'dem':DEM,'shade':DEM,'land':{'type':'geojson','data':'http://127.0.0.1:3900/countries.geojson'}},'layers':[
 {'id':'cr','type':'color-relief','source':'dem','paint':{'color-relief-color':['interpolate',['linear'],['elevation'],-8000,'#0b2a4a',-3000,'#1d5c8a',-1,'#7fb8d8',0,'#b9d6a0',800,'#e2d8a4',2500,'#b38a5c',4500,'#ffffff']}},
 {'id':'hs','type':'hillshade','source':'shade','paint':{'hillshade-exaggeration':.5}},
 {'id':'bd','type':'line','source':'land','paint':{'line-color':'#444','line-width':.8}},
 {'id':'nm','type':'symbol','source':'land','layout':{'text-field':['get','NAME'],'text-font':['Open Sans Semibold','Arial Unicode MS Bold'],'text-size':12},'paint':{'text-halo-color':'#fff','text-halo-width':1.5}}]}
glob=dict(relief,projection={'type':'globe'},sky={'atmosphere-blend':1,'sky-color':'#0b1630'})
mt=json.loads(json.dumps(relief)); mt['layers']=mt['layers'][:2]; mt['terrain']={'source':'dem','exaggeration':1.2}; mt['sky']=SKY
route=b3(sf); route['sources']['r']={'type':'geojson','lineMetrics':True,'data':{'type':'LineString','coordinates':[[-122.4555,37.7640],[-122.4500,37.7647],[-122.4488,37.7704],[-122.4400,37.7715]]}}
route['layers']+= [{'id':'rc','type':'line','source':'r','layout':{'line-cap':'round','line-join':'round'},'paint':{'line-color':'#fff','line-width':11}},{'id':'r','type':'line','source':'r','layout':{'line-cap':'round','line-join':'round'},'paint':{'line-width':7,'line-gradient':['interpolate',['linear'],['line-progress'],0,'#1a73e8',.5,'#f5a623',1,'#d0021b']}}]
SF=(-122.4486,37.7672)
V={'sf-top':(b3(sf),SF,16,0,0),'sf-flat-tilt':(sf,SF,15.5,45,20),'sf-3d':(b3(sf),SF,16.2,60,-28),'sf-3d-low':(b3(sf,.6),SF,16.6,80,40),'sf-night':(night,SF,16,65,-28),'sf-terrain':(terr(b3(sf)),SF,15.6,65,160),'sf-route':(route,SF,15.6,55,10),
'chicago':(ch,(-87.632,41.881),13,0,0),'chicago-tilt':(ch,(-87.632,41.881),13.6,60,30),'norway-coast':(no,(10.7,65.15),12,0,0),'nepal-terrain':(terr(ne),(86.7,27.98),13,60,20),
'globe':(glob,(20,30),1.6,0,0),'globe-tilt':(glob,(80,25),3.2,50,0),'matterhorn':(mt,(7.6586,45.9766),12.4,72,170)}
nt=sorted(os.listdir('/home/user/ref/fx/node_modules/@mapbox/mvt-fixtures/real-world/nepal')); import math
def ctr(names):
    xs=[tuple(map(int,n[:-4].split('-'))) for n in names]; z=xs[0][0]; x=(min(a[1] for a in xs)+max(a[1] for a in xs)+1)/2; y=(min(a[2] for a in xs)+max(a[2] for a in xs)+1)/2; n=2**z
    return (x/n*360-180,math.degrees(math.atan(math.sinh(math.pi*(1-2*y/n)))))
for k,d in(('nepal-terrain','nepal'),('norway-coast','norway')):
    v=V[k]; V[k]=(v[0],ctr(os.listdir('/home/user/ref/fx/node_modules/@mapbox/mvt-fixtures/real-world/'+d)))+v[2:]
for k,(s,c,z,p,b) in V.items():
    d='/home/user/ref/v1/render/tests/'+k; os.makedirs(d,exist_ok=True)
    s=dict(s,center=list(c),zoom=z,pitch=p,bearing=b,metadata={'test':{'width':640,'height':440,'pixelRatio':2,'maxPitch':85}}); json.dump(s,open(d+'/style.json','w'))

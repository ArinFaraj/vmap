import sys
from PIL import Image,ImageDraw
# sheet.py suite out dest ids... : rows of MapLibre | vmap | diff
su,o,dest,*ids=sys.argv[1:]; rows=[]
for i in ids:
    a=[Image.open(p if __import__('os').path.exists(p) else f'{su}/render/tests/{i}/expected.png').convert('RGB') for p in(f'{su}/render/tests/{i}/expected.png',f'{o}/{i}/actual.png')]
    rows.append((i,[x.resize((w:=700,int(x.height*700/x.width))) for x in a]))
W=1410; H=sum(r[1][0].height+22 for r in rows); s=Image.new('RGB',(W,H),'white'); d=ImageDraw.Draw(s); y=0
for i,(l,v) in rows:
    d.text((4,y+4),i+'   left MapLibre GL JS 6.19, right vmap',fill='black'); s.paste(l,(0,y+22)); s.paste(v,(710,y+22)); y+=l.height+22
s.save(dest)

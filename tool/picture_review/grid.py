import sys
from PIL import Image,ImageDraw
T='/home/user/ref/mlgl/test/integration/render/tests/'
dest,*ids=sys.argv[1:]; n=2; s=230; cw=2*s+14; rows=(len(ids)+n-1)//n
im=Image.new('RGB',(cw*n,rows*(s+16)),'white'); d=ImageDraw.Draw(im)
for k,i in enumerate(ids):
    x=(k%n)*cw; y=(k//n)*(s+16); d.text((x+2,y+2),i[-70:],fill='black')
    for j,p in enumerate((T+i+'/expected.png','suite/'+i+'/actual.png')):
        try:
            a=Image.open(p).convert('RGBA'); bg=Image.new('RGBA',a.size,'white'); a=Image.alpha_composite(bg,a).convert('RGB'); a.thumbnail((s,s)); 
            if max(a.size)<s: a=a.resize((int(a.width*s/max(a.size)),int(a.height*s/max(a.size))),0)
            im.paste(a,(x+j*(s+2),y+15))
        except Exception as e: d.text((x+j*(s+2),y+30),str(e)[:30],fill='red')
im.save(dest)

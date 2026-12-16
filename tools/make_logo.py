from PIL import Image, ImageDraw, ImageFilter
import math
S=2048; OUT=512
GOLD=(232,184,92,255); TEAL=(84,200,220,255); NAVY=(10,25,46,255); NAVY2=(4,16,36,255)
def layer(): return Image.new("RGBA",(S,S),(0,0,0,0))
c=S//2
base=layer(); d=ImageDraw.Draw(base)
d.rectangle((0,0,S-1,S-1),fill=GOLD)
d.rectangle((52,52,S-53,S-53),fill=NAVY2)
d.rectangle((110,110,S-111,S-111),outline=(120,100,60,255),width=10)
d.rectangle((140,140,S-141,S-141),fill=NAVY)
glow=layer(); g=ImageDraw.Draw(glow)
sh=layer(); s=ImageDraw.Draw(sh)
def both(fn):
    fn(g); fn(s)
W=34
# compass star (4 points) centred above middle
cx,cy,R,r=c,c-250,430,110
def star(dr):
    k=0.26
    v=[(cx,cy-R),(cx+R*k*0.7,cy-R*k*0.7),(cx+R*0.8,cy),(cx+R*k*0.7,cy+R*k*0.7),(cx,cy+R*0.8),
       (cx-R*k*0.7,cy+R*k*0.7),(cx-R*0.8,cy),(cx-R*k*0.7,cy-R*k*0.7)]
    for i in range(8):
        p,q=v[i],v[(i+1)%8]
        col=GOLD if i in (0,7) else TEAL
        dr.line([p,q],fill=col,width=W)
    for p in v: dr.ellipse((p[0]-W//2,p[1]-W//2,p[0]+W//2,p[1]+W//2),fill=TEAL if p!=v[0] else GOLD)
    dr.ellipse((cx-60,cy-60,cx+60,cy+60),outline=GOLD,width=W)
both(star)
# group: three person outlines
def person(dr,x,y,sc,col):
    h=int(95*sc); dr.ellipse((x-h,y-h,x+h,y+h),outline=col,width=W)
    bw=int(210*sc); top=y+h+30; bot=top+int(190*sc)
    dr.arc((x-bw,top,x+bw,top+2*int(190*sc)),180,360,fill=col,width=W)
    dr.line((x-bw,bot,x+bw,bot),fill=col,width=W)
def grp(dr):
    y=c+330
    person(dr,c-420,y+20,0.82,TEAL); person(dr,c+420,y+20,0.82,GOLD); person(dr,c,y-30,1.0,TEAL)
both(grp)
gl=glow.filter(ImageFilter.GaussianBlur(38))
out=Image.alpha_composite(base,gl); out=Image.alpha_composite(out,gl)
out=Image.alpha_composite(out,sh)
res=out
res.resize((512,512),Image.LANCZOS).save("PremadeCompass-square-512.png")
res.resize((64,64),Image.LANCZOS).save("PremadeCompass-square-64.png")

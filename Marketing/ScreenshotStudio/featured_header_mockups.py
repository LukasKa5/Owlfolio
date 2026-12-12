import math
import header_daynight as Hd, compose as C
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
st=Hd.Stage(Path('Raw'),'en')
base=st.moment(10).convert('RGBA')
W,H=base.size
OUT=Path('../AppStore/HeaderVideo/Featured-mockups')
def f(size,w='Bold'): return C.font(C.TEXT,size,w)
def centered(d,y,text,font,fill):
    w=d.textlength(text,font=font); d.text(((W-w)/2,y),text,font=font,fill=fill)
def shadowed(img,draw_fn,blur=22,alpha=140):
    layer=Image.new('RGBA',img.size,(0,0,0,0)); draw_fn(ImageDraw.Draw(layer),layer)
    sh=Image.new('RGBA',img.size,(0,0,0,0)); sh.paste((6,11,23,alpha),mask=layer.getchannel('A'))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(blur))); img.alpha_composite(layer)
WHITE=(255,255,255,255); AMBER=(255,190,40,255)
def leaf(layer,x,y,ang,L,wid,col):
    s=4; im=Image.new('RGBA',(int(L*s),int(wid*s)),(0,0,0,0))
    ImageDraw.Draw(im).ellipse((0,0,im.width-1,im.height-1),fill=col)
    im=im.resize((int(L),int(wid)),Image.LANCZOS).rotate(-math.degrees(ang),expand=True,resample=Image.BICUBIC)
    layer.alpha_composite(im,(int(x-im.width/2),int(y-im.height/2)))
def wreath(layer,cx,cy,R,col):
    d=ImageDraw.Draw(layer)
    for side in (-1,1):
        pts=[]
        for k in range(60):
            t=k/59; a=math.radians(100+t*150)  # from bottom, up the side
            pts.append((cx+side*R*math.cos(math.radians(270)-a+math.pi/2*0)*-1 if False else cx+side*R*math.sin(a- math.radians(100))*1.0, cy+R*math.cos(a-math.radians(100))))
        # simple arc: angle from bottom (0) to top-ish (150°)
        arc=[(cx+side*R*math.sin(math.radians(th)), cy+R*math.cos(math.radians(th))) for th in [10+ i*2.4 for i in range(61)]]
        d.line(arc,fill=col,width=10,joint='curve')
        for i in range(1,11):
            th=14+i*13.5; x=cx+side*R*math.sin(math.radians(th)); y=cy+R*math.cos(math.radians(th))
            tang=math.atan2(-math.sin(math.radians(th)), side*math.cos(math.radians(th)))  # direction along arc upward
            size=1.0-i*0.035
            for out in (1,-1):
                ang=tang+out*side*0.55
                lx=x+math.cos(ang)*34*size; ly=y+math.sin(ang)*34*size
                leaf(layer,lx,ly,ang,95*size,38*size,col)

# 1. App of the Day
a=base.copy()
def aotd(d,layer):
    centered(d,150,"APP OF THE DAY",f(66,'Heavy'),AMBER)
    centered(d,235,"Owlfolio",f(200,'Heavy'),WHITE)
    centered(d,480,"Never miss the dip.",f(80,'Semibold'),WHITE)
shadowed(a,aotd); a.convert('RGB').save(OUT/'01-app-of-the-day.png')

# 2. Editors' Choice inside a laurel wreath
b=base.copy()
def ec(d,layer):
    wreath(layer,W/2,330,300,WHITE)
    centered(d,215,"Editors'",f(118,'Heavy'),WHITE)
    centered(d,345,"Choice",f(118,'Heavy'),WHITE)
shadowed(b,ec); b.convert('RGB').save(OUT/'02-editors-choice.png')

# 3. Ratings and two review cards (placeholders until real reviews exist)
c=base.copy()
def rv(d,layer):
    centered(d,120,"★★★★★",f(130),AMBER)
    centered(d,285,"4.9  ·  1,200 Ratings",f(84,'Bold'),WHITE)
shadowed(c,rv)
quotes=["“Finally bought NVDA at my price instead of chasing it.”","“Calm, beautiful, and it just works. Dippy is the best.”"]
for i,q in enumerate(quotes):
    bw,bh=1240,300; x=W/2-bw-50 if i==0 else W/2+50; y=440
    card=Image.new('RGBA',(bw,bh),(0,0,0,0)); cd=ImageDraw.Draw(card)
    cd.rounded_rectangle((0,0,bw-1,bh-1),radius=60,fill=(255,255,255,240))
    cd.text((60,46),"★★★★★",font=f(54),fill=(240,160,20,255))
    fo=f(54,'Semibold'); words=q.split(); lines=[];line=''
    for w_ in words:
        t=(line+' '+w_).strip()
        if cd.textlength(t,font=fo)>bw-120: lines.append(line); line=w_
        else: line=t
    lines.append(line)
    for k,l in enumerate(lines): cd.text((60,126+k*68),l,font=fo,fill=(10,27,46,255))
    sh=Image.new('RGBA',c.size,(0,0,0,0)); ImageDraw.Draw(sh).rounded_rectangle((x,y+24,x+bw,y+bh+24),radius=60,fill=(6,11,23,110))
    c.alpha_composite(sh.filter(ImageFilter.GaussianBlur(30))); c.alpha_composite(card,(int(x),y))
c.convert('RGB').save(OUT/'03-reviews.png')
s=Image.new('RGB',(1920,3*823+40),'white')
for i,n in enumerate(['01-app-of-the-day','02-editors-choice','03-reviews']):
    s.paste(Image.open(OUT/f'{n}.png').resize((1920,823)),(0,i*843))
s.save('/tmp/feat.png')

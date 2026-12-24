"""Crops the 3D renders, cuts the app's cards out of the captures and builds the Home Screen with widgets."""
import glob,os,json
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageChops
os.makedirs('in',exist_ok=True); os.makedirs('obj',exist_ok=True)
for p in glob.glob('ren/*.png'):
    i=Image.open(p).convert('RGBA'); i.crop(i.getchannel('A').point(lambda v:255 if v>8 else 0).getbbox()).save('obj/'+os.path.basename(p)[:-4]+'.webp',quality=92)
C='captures/iphone/'
def rnd(im,r):
    m=Image.new('L',(im.width*2,im.height*2),0); ImageDraw.Draw(m).rounded_rectangle((0,0,m.width-1,m.height-1),r*2,fill=255); im=im.convert('RGBA'); im.putalpha(m.resize(im.size,Image.LANCZOS)); return im
def cards(n):
    """rows where the left inner margin is a card, top to bottom"""
    im=Image.open(C+n+'.png').convert('RGB'); bg=im.getpixel((8,1400)); px=im.load(); W,H=im.size; out=[]; y=300; x=92
    on=lambda x,y: max(abs(a-b) for a,b in zip(px[x,y],bg))>4
    while y<H-1:
        if on(x,y):
            t=y
            while y<H-1 and on(x,y): y+=1
            if y-t>150:
                m=(t+y)//2; l=next(q for q in range(0,x) if on(q,m)); r=next(q for q in range(W-1,x,-1) if on(q,m)); a=t; b=y
                out.append((l,a,r+1,b))
        y+=1
    return im,out
P={}
N=dict(home=['week','step'],tracking=['trip','auto'],footprint=['compare','parts'],log=['beef',None],emitted=['chart','activity'],step=['step2','lesson'])
for n,names in N.items():
    im,c=cards(n); print(n,c)
    for k,b in zip(names,c):
        if k: rnd(im.crop(b),78).save(f'in/{k}.png'); P[k]=[v/1320 for v in b]
im=Image.open(C+'log.png').convert('RGB'); b=(49,2136,1271,2474); rnd(im.crop(b),70).save('in/fact.png'); P['fact']=[v/1320 for v in b]
w=Image.open(C+'widgets.png').convert('RGB'); px=w.load(); bg=px[8,1400]
def rect(x,y):
    on=lambda x,y: max(abs(a-b) for a,b in zip(px[x,y],bg))>6
    l=x; r=x; t=y; b=y
    while on(l,y): l-=1
    while on(r,y): r+=1
    while on(x,t): t-=1
    while on(x,b): b+=1
    return l+1,t+1,r,b
W3={}
for k,(x,y) in dict(wsmall=(150,300),wmedium=(145,870),wlarge=(145,1500)).items():
    b=rect(x,y)
    if k!='wsmall': b=(b[0],b[1],1320-b[0],b[3])
    print(k,b); W3[k]=rnd(w.crop(b),78); W3[k].save(f'in/{k}.png')
# Home Screen
H=Image.new('RGB',(1320,2868)); d=ImageDraw.Draw(H)
for y in range(2868):
    t=y/2868; d.line((0,y,1320,y),fill=tuple(int(a+(b-a)*t) for a,b in zip((255,196,120),(80,150,255))))
o=Image.new('RGBA',H.size,(0,0,0,0)); e=ImageDraw.Draw(o); e.ellipse((-500,1500,1100,3300),fill=(60,205,140,255)); e.ellipse((400,1700,2200,3500),fill=(20,150,110,255)); e.ellipse((820,150,1240,570),fill=(255,240,200,230)); H.paste(o.filter(ImageFilter.GaussianBlur(60)),(0,0),o.filter(ImageFilter.GaussianBlur(60)))
bar=Image.open(C+'tracking.png').convert('L').crop((0,40,1320,165)); H.paste(Image.new('RGB',bar.size,'#fff'),(0,40),bar.point(lambda v:max(0,min(255,(238-v)*2))))
f=ImageFont.truetype('/System/Library/Fonts/SFNS.ttf',36); y=270; d=ImageDraw.Draw(H)
for k in('wmedium','wlarge'):
    q=W3[k]; H.paste(q,((1320-q.width)//2,y),q); y+=q.height+22; d.text((660,y),'Emi & CO2',font=f,fill='#fff',anchor='ma'); y+=80
x=(1320-W3['wmedium'].width)//2; q=W3['wsmall']; H.paste(q,(x,y),q); d.text((x+q.width/2,y+q.height+22),'Emi & CO2',font=f,fill='#fff',anchor='ma')
A='../../../../trackCO2/Assets.xcassets/AppIcon Preview/'
for i,n in enumerate(('claud','world','tree')):
    ic=Image.open(glob.glob(A+n+'.imageset/*.png')[0]).convert('RGB').resize((200,200),Image.LANCZOS); ic=rnd(ic,46); 
    if i==0: H.paste(ic,(x+q.width+90,y+10),ic); d.text((x+q.width+190,y+225),'Emi & CO2',font=f,fill='#fff',anchor='ma')
H.save('in/widgets.png'); json.dump(P,open('in/parts.json','w'))

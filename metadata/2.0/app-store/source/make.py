"""App Store images: python3 make.py LOOK[,LOOK] [languages] [screens]   looks: objects simple components journey world numbers playful
Writes ../looks/<look>/<language>/NN-<screen>.jpg (1320 x 2868)."""
import sys,os,subprocess,html,json,math
from copy_ import T,S7
import playful as PF
D=os.path.abspath('.'); P=json.load(open('in/parts.json')); W,H=1320,2868; INK='#0F1512'
def img(src,x,y,w,r=0,z=2,sh='.28',extra='',flip=0,ay=-50):
    return f'<img src="file://{D}/{src}" style="position:absolute;left:{x*W}px;top:{y*H}px;width:{w*W}px;z-index:{z};transform:translate(-50%,{ay}%) rotate({r}deg) scaleX({-1 if flip else 1});filter:drop-shadow(0 26px 30px rgba(0,0,0,{sh}));{extra}">'
def obj(n,x,y,w,r=0,z=2,sh='.28',flip=0,ay=-50): return img(f'obj/{n}.webp',x,y,w,r,z,sh,'',flip,ay)
def part(n,x,y,w,r=0,z=6,sh='.30',ay=-50): return img(f'in/{n}.png',x,y,w,r,z,sh,'',0,ay)
def phone(s,w,top,r=0,z=4,dim=0):
    dw=w*W; bz=dw*.024; sw=dw-2*bz; src='in/widgets.png' if s=='widgets' else f'captures/iphone/{s}.png'
    return f'<div class=dv style="z-index:{z};left:{(W-dw)/2}px;top:{top*H}px;width:{dw}px;height:{sw*H/W+2*bz}px;border-radius:{dw*.15}px;padding:{bz}px;transform:rotate({r}deg)"><div class=sc style="border-radius:{dw*.126}px"><img src="file://{D}/{src}"><div class=isl style="width:{dw*.236}px;height:{dw*.0885}px;top:{dw*.036}px"></div>{f"<div style=position:absolute;inset:0;background:rgba(0,0,0,{dim})></div>" if dim else ""}</div></div>'
def pop(n,w,top,scale,dy=0):
    """a card enlarged over its own place on the phone"""
    l,t,r,b=P[n]; dw=w*W; bz=dw*.024; sw=dw-2*bz; return part(n,.5,(top*H+bz+(t+b)/2*sw)/H+dy,scale)
def objects(k):
    s=S7[k]; bg=[('#22CC84','#06804F','#fff'),('#5AB6FF','#1C67E8','#fff'),('#FFD54A','#FFB01A',INK),('#FF7D4F','#E33D1B','#fff'),('#2F3170','#12112E','#fff'),('#A07FFF','#5A32DE','#fff'),('#D9F8E6','#9FE8C0',INK)][k]
    o=[obj('tree',.15,.372,.34,-7,2)+obj('earth',.865,.372,.36,8,2)+obj('emi',.50,.352,.60,0,3),
       obj('train',.40,.352,.80,0,2)+obj('pin',.86,.325,.22,8,3),
       obj('house',.17,.372,.36,-6,2)+obj('plane',.83,.318,.42,4,2)+obj('earth',.50,.357,.42,0,3),
       obj('burger',.44,.352,.60,-5,2)+obj('carrot',.86,.352,.17,20,2),
       obj('weight',.30,.350,.40,-6,2)+obj('bars',.72,.347,.44,4,2),
       part('wmedium',.40,.342,.68,-7,2)+part('wsmall',.85,.372,.34,9,3),
       obj('bulb',.50,.347,.34,6,2)+obj('bike',.17,.385,.42,-8,2)+obj('carrot',.85,.366,.16,18,2)][k]
    B=[('car',.905,.40,-4),None,('bag',.90,.30,8),None,('house',.90,.38,-5),('emi',.915,.46,4)]   # one object across two images
    for j,x in((k,1.0),(k-1,.0)):
        if 0<=j<6 and B[j]: n,y,w,r=B[j]; o+=obj(n,x,y,w,r,7)
    return bg,o+phone(s,.80,.435,(-4,4)[k%2]),dict(fs=.112)
def simple(k):
    c=['#1FC77F','#F4F1E8','#0F1512','#FFC93A','#1FC77F','#F4F1E8','#0F1512'][k]
    return (c,c,'#fff' if c=='#0F1512' else INK),phone(S7[k],.835,.243),dict(fs=.122)
def components(k):
    s=S7[k]; bg=['#1FC77F','#2F83FF','#FFC93A','#FF6A3D','#23264F','#7C55F5','#0C6B45'][k]; w,t=.76,.262
    o=[[('week',.97,-.012),('step',.90,.028)],[('trip',.97,-.006)],[('compare',.97,-.012),('parts',.92,.022)],[('beef',.97,-.01),('fact',.94,.0)],[('chart',.97,-.004)],[],[('step2',.97,-.012),('lesson',.92,.050)]][k]
    x=''.join(pop(*[n,w,t,q,dy]) for n,q,dy in o)
    if k==5: x=part('wmedium',.5,.412,.98)+part('wlarge',.5,.755,.98)
    return (bg,bg,INK if k in(0,2) else '#fff'),phone(s,w,t,0,4,.05)+x,dict(fs=.122)
def journey(k):
    Pn=[(-.4,.93),(.0,.925),(.5,.905),(1.0,.44),(1.5,.40),(2.0,.36),(2.5,.40),(3.0,.36),(3.5,.42),(4.0,.38),(4.5,.36),(5.0,.42),(5.5,.37),(6.0,.40),(6.5,.42),(7.0,.36),(7.4,.32)]
    q=[((x-k)*W,y*H) for x,y in Pn]; d=f'M{q[0][0]},{q[0][1]}'
    for i in range(len(q)-1):
        a,b,c,e=q[max(i-1,0)],q[i],q[i+1],q[min(i+2,len(q)-1)]; d+=f' C{b[0]+(c[0]-a[0])/6},{b[1]+(c[1]-a[1])/6} {c[0]-(e[0]-b[0])/6},{c[1]-(e[1]-b[1])/6} {c[0]},{c[1]}'
    g=''.join(f'<stop offset="{i/7}" stop-color="{c}"/>' for i,c in enumerate(['#FF7A2E','#FF9F2E','#FFD43B','#FF7A2E','#FF9F2E','#FFD43B','#58D88A','#2FD07A']))
    line=f'<svg width={W} height={H} style="position:absolute;left:0;top:0;z-index:3;overflow:visible"><defs><linearGradient id=g gradientUnits="userSpaceOnUse" x1="{-k*W}" x2="{(7-k)*W}" y1=0 y2=0>{g}</linearGradient><filter id=b x="-20%" y="-50%" width="140%" height="200%"><feGaussianBlur stdDeviation="36"/></filter></defs><path d="{d}" stroke="url(#g)" stroke-width=46 fill=none opacity=.7 filter="url(#b)"/><path d="{d}" stroke="url(#g)" stroke-width=20 fill=none /><path d="{d}" stroke="#fff" stroke-width=4 stroke-dasharray="26 30" fill=none opacity=.75 /></svg>'
    o=[obj('emi',.52,.60,1.02,0,4,'.5')+obj('pin',.50,.846,.17,0,5),
       obj('train',.50,.347,.66,-4,5)+part('trip',.5,.71,.92),
       obj('earth',.50,.375,.40,0,5)+part('compare',.5,.545,.92)+part('parts',.5,.850,.92),
       obj('burger',.50,.385,.50,-4,5)+part('beef',.5,.64,.92)+part('fact',.5,.835,.92),
       obj('weight',.50,.345,.32,-5,5)+part('chart',.5,.71,.92),
       obj('bike',.52,.345,.50,0,5)+part('wmedium',.5,.553,.92)+part('wlarge',.5,.878,.92),
       obj('tree',.50,.335,.34,0,5)+part('step2',.5,.585,.92)+part('lesson',.5,.79,.92)][k]
    if k==1: o+=obj('emi',-.48,.60,1.02,0,2,'.5')
    return ('#34383F','#0A0C0F','#fff'),line+o,dict(fs=.122)
def world(k):
    sky=['#FFD9A8','#9ED8FF','#6EC3FF','#6EC3FF','#FFC27A','#FF8E6B','#3A2F86','#1B1A52']
    st=''.join(f'<stop offset="{i/7}" stop-color="{c}"/>' for i,c in enumerate(sky))
    def hill(y,am,per,ph,cols,z,sh=''):
        pts=' '.join(f'{x-k*W:.0f},{(y+am*math.sin(x/W*per+ph)+am*.45*math.sin(x/W*per*2.3+ph*2))*H:.0f}' for x in range(k*W-40,(k+1)*W+60,20)); g=''.join(f'<stop offset="{i/(len(cols)-1)}" stop-color="{c}"/>' for i,c in enumerate(cols))
        return f'<svg width={W} height={H} style="position:absolute;left:0;top:0;z-index:{z}"><defs><linearGradient id=h{z} gradientUnits="userSpaceOnUse" x1="{-k*W}" x2="{(7-k)*W}" y1=0 y2=0>{g}</linearGradient><linearGradient id=d{z} x1=0 x2=0 y1=0 y2=1><stop offset=0 stop-color="#fff" stop-opacity=".22"/><stop offset=".25" stop-color="#fff" stop-opacity=0 /><stop offset=1 stop-color="#000" stop-opacity=".25"/></linearGradient></defs><polygon points="-40,{H+40} {pts} {W+60},{H+40}" fill="url(#h{z})"/><polygon points="-40,{H+40} {pts} {W+60},{H+40}" fill="url(#d{z})"/></svg>'
    def hy(x,y,am,per,ph): x=x+k; return y+am*math.sin(x*per+ph)+am*.45*math.sin(x*per*2.3+ph*2)
    F=(.90,.016,2.1,.4); M=(.70,.03,1.7,1.0)
    h=hill(.60,.035,1.3,2.0,['#BFE3B4','#A9E0C2','#8FD8C8','#A8D9A0','#E8B27A','#8A5C9A','#3B3580'],1)+hill(*M,['#7FD08A','#5FCB86','#4CC47E','#6CC46A','#C99A4E','#6A4C8C','#2A2A6B'],2)+hill(*F,['#3DBE5C','#2BB45E','#22A85B','#3DAA4C','#9A7A35','#4B3B7C','#1C1F55'],5)
    def st_(n,x,w,z=6,r=0,dy=.012): return obj(n,x,hy(x,*F)+dy,w,r,z,'.22',0,-100)
    def cl(x,y,w,op=1): return f'<svg viewBox="0 0 200 90" style="position:absolute;z-index:1;left:{x*W}px;top:{y*H}px;width:{w*W}px;opacity:{op}"><g fill="#fff"><circle cx=60 cy=50 r=34 /><circle cx=105 cy=38 r=38 /><circle cx=150 cy=55 r=28 /><rect x=26 y=50 width=152 height=34 rx=17 /></g></svg>'
    o=[st_('tree',.90,.46)+st_('emi',.20,.52),st_('tree',-.10,.46)+st_('bike',.17,.44)+st_('train',.98,.62,dy=.018),
       st_('train',-.02,.62,dy=.018)+st_('earth',.86,.38),st_('burger',.19,.42)+st_('house',.95,.50),
       st_('house',-.05,.50)+st_('weight',.83,.32),st_('car',.12,.50)+st_('emi',.93,.46),st_('emi',-.07,.46)+st_('bulb',.88,.27)][k]
    c=[cl(-.12,.27,.42,.9)+cl(.78,.235,.4,.8),cl(-.22+0,.235,.4,.8)+cl(.80,.30,.36,.9),cl(-.2,.30,.36,.9)+obj('plane',.90,.265,.26,-8,3),cl(.82,.27,.38,.8),cl(-.18,.27,.38,.8),'',''][k]
    if k>=5: import random; r=random.Random(k); c+=''.join(f'<div style="position:absolute;z-index:1;left:{r.random()*W}px;top:{r.random()*H*.5}px;width:{q}px;height:{q}px;border-radius:9px;background:#fff;opacity:{(.25 if k==5 else .75)*r.random()}"></div>' for q in [r.choice((4,6,8)) for _ in range(70)])
    s=f'<svg width={W} height={H} style="position:absolute;left:0;top:0;z-index:0"><defs><linearGradient id=s gradientUnits="userSpaceOnUse" x1="{-k*W}" x2="{(7-k)*W}" y1=0 y2=0>{st}</linearGradient><linearGradient id=v x1=0 x2=0 y1=0 y2=1><stop offset=0 stop-color="#fff" stop-opacity=0 /><stop offset=".6" stop-color="#fff" stop-opacity=".35"/></linearGradient></defs><rect width={W} height={H} fill="url(#s)"/><rect width={W} height={H} fill="url(#v)"/></svg>'
    return ('#9ED8FF','#9ED8FF',INK if k<5 else '#fff'),s+c+h+o+phone(S7[k],.74,.275,0,4),dict(fs=.116)
def numbers(k):
    bg=['#1FC77F','#F4F1E8','#0F1512','#FF6A3D','#FFC93A','#2F83FF','#0C6B45'][k]; ink='#fff' if k in(2,5,6) else INK
    n,u,c,cy,o=[('56','kg left','week',.765,obj('emi',.78,.525,.36,6,7)),('18.9','km','trip',.795,obj('train',.72,.515,.50,0,7)),('6.2','t a year','compare',.655,obj('earth',.81,.505,.27,0,7)+part('parts',.5,.96,.92,0,5)),('9.96','kg CO₂','beef',.695,obj('burger',.79,.525,.36,6,7)+part('fact',.5,.885,.92)),('32','kg','chart',.815,obj('weight',.80,.505,.25,6,7)),('12','days in a row','wlarge',.795,obj('bike',.84,.400,.27,0,2)),('9.4','kg less','step2',.675,obj('carrot',.84,.505,.13,18,7)+part('lesson',.5,.885,.92))][k]
    fs={'56':.66,'18.9':.455,'6.2':.60,'9.96':.435,'32':.66,'12':.64,'9.4':.56}[n]*W
    b=f'<div style="position:absolute;z-index:3;left:{.045*W}px;top:{.245*H}px;font-size:{fs}px;line-height:{.5*W}px;font-weight:900;letter-spacing:-.055em;white-space:pre">{n}</div><div style="position:absolute;z-index:3;left:{.065*W}px;top:{.478*H}px;font-size:{.12*W}px;line-height:1;font-weight:900;letter-spacing:-.02em">{u}</div>'
    return (bg,bg,ink),b+part(c,.5,cy,.92)+o,dict(fs=.094,left=1)
def playful(k,lang='en'):
    o,b=PF.look(k,lambda n:f'{D}/in/{n}.png',lang); return (o['bg'],o['bg'],o['ink']),b,dict(fs=.124,left=1,hi=o['hi'],hink=o['hink'])
LOOK=dict(playful=playful,objects=objects,simple=simple,components=components,journey=journey,world=world,numbers=numbers)
def mark(h,o):
    h=html.escape(h)
    if 'hi' not in o: return h
    a,w,b=h.split('*'); sp=''; pl='.44em' if w[0]=='j' else '.3em'; mt='.17em' if a.endswith('\n') and '₂' in a.split('\n')[-2] else '.06em'
    return f'{a}<span style="position:relative;display:inline-block;color:{o["hink"]};background:{o["hi"]};padding:.03em .3em .09em {pl};margin:{mt} 0 0 -.14em;border-radius:9em;transform:rotate(-2deg)">{w}{sp}</span>{b}'
def page(look,k,lang):
    (c1,c2,ink),body,o=playful(k,lang) if look=='playful' else LOOK[look](k); h,p=(PF.COPY if look=='playful' else T)[lang][k]; fs=o['fs']*W; tw=.91*W; al='left' if o.get('left') else 'center'
    return f'''<!doctype html><meta charset=utf-8><style>html{{zoom:.5}}*{{margin:0;box-sizing:border-box}}body{{width:{W}px;height:{H}px;overflow:hidden;position:relative;background:radial-gradient(120% 70% at 50% 36%,{c1},{c2});color:{ink};font-family:ui-rounded,sans-serif}}
.t{{position:absolute;z-index:8;top:{.052*H}px;left:{.045*W+(.02*W if al=="left" else 0)}px;width:{tw}px;text-align:{al}}}h1{{font-size:{fs}px;line-height:1.03;font-weight:900;letter-spacing:-.022em;white-space:pre;display:inline-block}}p{{font-size:{.0425*W}px;line-height:1.28;font-weight:600;margin-top:{.024*W}px;opacity:.92;text-wrap:balance}}
.dv{{position:absolute;background:#050607;box-shadow:0 0 0 7px #3b3f45,0 0 0 10px #8d939b,0 40px 80px rgba(0,0,0,.34)}}.sc{{height:100%;overflow:hidden;position:relative;background:#f2f2f7}}.sc img{{width:100%;display:block}}.isl{{position:absolute;left:50%;transform:translateX(-50%);background:#000;border-radius:999px}}
</style><body>{body}<div class=t><h1>{mark(h,o)}</h1><p>{html.escape(p)}</p></div>
<script>document.fonts.ready.then(()=>{{const h=document.querySelector('h1');if(h.scrollWidth>{tw})h.style.fontSize=(parseFloat(getComputedStyle(h).fontSize)*{tw}/h.scrollWidth*.995)+'px';document.querySelectorAll('.bb').forEach(b=>{{const w=b.offsetWidth/2+34;b.style.left=Math.min(Math.max(parseFloat(b.style.left),w),{W}-w)+'px'}});if({int(look=='playful')}){{const p=document.querySelector('p');p.style.whiteSpace='nowrap';p.style.display='table';if(p.offsetWidth>{tw})p.style.fontSize=(parseFloat(getComputedStyle(p).fontSize)*{tw}/p.offsetWidth*.995)+'px';const R=[];document.querySelectorAll('h1,p').forEach(e=>{{const r=document.createRange();r.selectNodeContents(e);R.push(...r.getClientRects())}});document.querySelectorAll('.dd svg').forEach(d=>{{const a=d.getBoundingClientRect();if(R.some(b=>a.left<b.right&&a.right>b.left&&a.top<b.bottom&&a.bottom>b.top))d.style.display='none'}})}}}})</script>'''
if __name__=='__main__':
    os.makedirs('html',exist_ok=True); L=[]
    for look in sys.argv[1].split(','):
        for lang in (sys.argv[2] if len(sys.argv)>2 else 'en').split(','):
            for k,s in enumerate(S7):
                if len(sys.argv)>3 and s not in sys.argv[3].split(','): continue
                f=f'{D}/html/{look}-{lang}-{k}.html'; open(f,'w').write(page(look,k,lang)); o=os.path.abspath(f'../looks/{look}/{lang}'); os.makedirs(o,exist_ok=True); L.append(f'{f}\t{o}/{k+1:02d}-{s}.jpg\t{W}\t{H}')
    n=min(3,len(L)); R=[]
    for i in range(n): open(f'html/jobs{i}.txt','w').write('\n'.join(L[i::n])); R.append(subprocess.Popen(['./snap',f'html/jobs{i}.txt'],stdout=subprocess.DEVNULL))
    print([p.wait(300) for p in R],len(L))

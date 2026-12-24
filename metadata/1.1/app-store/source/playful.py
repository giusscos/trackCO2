"""Playful look in the app's own style: its characters (ported from ClaudMascotView), colours, capsules and speech bubbles."""
import math
W,H=1320,2868; INK='#14201A'; K='#111413'
from copy_playful import COPY,bubbles
def svg(x,y,w,vb,body,z=5,r=0,flip=0):
    vw,vh=vb; return f'<svg viewBox="0 0 {vw} {vh}" style="position:absolute;overflow:visible;z-index:{z};left:{x-w/2}px;top:{y}px;width:{w}px;height:{w*vh/vw}px;transform:rotate({r}deg) scaleX({-1 if flip else 1})">{body}</svg>'
def eyes(cx,cy,o,i,p,look=(0,0),open_=1.0,gap=14):
    """the app's EyeView: black, white and black circles; tired eyes are squashed"""
    m=3.4; return ''.join(f'<g transform="translate({cx+sg*(o+gap)/2} {cy}) scale(1 {open_})"><circle r="{o/2}" fill="#000"/><circle r="{i/2}" fill="#fff"/><circle cx="{look[0]*m}" cy="{look[1]*m}" r="{p/2}" fill="#000"/></g>' for sg in(-1,1))
def emi(x,y,w,look=(0,0),score=1.0,z=5,r=0,front=''):
    """ClaudCloudView, same circles and capsule; the grey follows the score as in the app"""
    g=round((.30+score*.68)*255); o=1 if score>=.5 else .82 if score>=.25 else .62
    b=lambda c:f'<g fill="{c}"><circle cx="40" cy="34" r="34"/><circle cx="82" cy="42" r="26"/><rect x="6" y="37" width="108" height="52" rx="26"/></g>'
    return svg(x,y,w,(120,96),b('#000')+f'<g transform="translate(60 48) scale(.92) translate(-60 -48)">{b(f"rgb({g},{g},{g})")}</g>'+eyes(62,62,23,19,9,look,o)+front,z,r)
def tree(x,y,w,look=(0,0),z=4,r=0):
    C=[(52,31,23),(26,43,20),(78,43,20),(28,63,22),(76,63,22),(52,53,21)]
    b=lambda c:f'<g fill="{c}">'+''.join(f'<circle cx="{a}" cy="{e}" r="{q}"/>' for a,e,q in C)+'</g>'
    return svg(x,y,w,(104,118),'<rect x="38" y="70" width="28" height="46" rx="7"/><rect x="41" y="73" width="22" height="42" rx="6" fill="#803D12"/>'+b('#000')+f'<g transform="translate(52 59) scale(.91) translate(-52 -59)">{b("#40702E")}</g>'+eyes(53,61,21,17,8,look),z,r)
def earth(x,y,w,look=(0,0),z=4,r=0):
    E=[(36,44,-4,4),(26,18,-6,-24),(28,16,20,-18),(16,16,14,-6),(22,26,-30,-8),(16,22,-26,18),(18,14,32,22),(14,10,-16,-34),(28,8,-2,38)]
    b=lambda c:f'<g fill="{c}">'+''.join(f'<ellipse cx="{54+a}" cy="{54+e}" rx="{p/2}" ry="{q/2}"/>' for p,q,a,e in E)+'</g>'
    return svg(x,y,w,(108,108),f'<defs><clipPath id="ec"><circle cx="54" cy="54" r="50"/></clipPath></defs><circle cx="54" cy="54" r="54"/><circle cx="54" cy="54" r="50" fill="#3385C7"/><g clip-path="url(#ec)"><g transform="translate(54 54) scale(1.11) translate(-54 -54)">{b("#000")}</g>{b("#3D6B2E")}</g>'+eyes(50,58,22,18,8,look),z,r)
def two(shape,c,cx,cy,s=.92): return f'<g fill="#000">{shape}</g><g fill="{c}" transform="translate({cx} {cy}) scale({s}) translate({-cx} {-cy})">{shape}</g>'
def burger(x,y,w,z=6,r=0,look=(0,.5)):
    """drawn with the same recipe: a black shape and a slightly smaller coloured one"""
    def bar(y,h,x,wd,c): return f'<rect x="{x}" y="{y}" width="{wd}" height="{h}" rx="{h/2}"/><rect x="{x+4}" y="{y+3.4}" width="{wd-8}" height="{h-6.8}" rx="{(h-6.8)/2}" fill="{c}"/>'
    top='M8 56 C8 18 30 2 60 2 C90 2 112 18 112 56 Q112 60 108 60 H12 Q8 60 8 56Z'
    seeds=''.join(f'<ellipse cx="{a}" cy="{b}" rx="3" ry="1.8" fill="#FFE9C2" transform="rotate({q} {a} {b})"/>' for a,b,q in((36,18,-25),(56,12,0),(77,16,20),(94,30,35),(66,23,8),(24,33,-35)))
    return svg(x,y,w,(120,96),bar(76,19,10,100,'#E59A3C')+bar(65,17,5,110,'#6B3418')+bar(54,15,3,114,'#34C759')+two(f'<path d="{top}"/>','#E59A3C',60,32,.93)+seeds+eyes(60,42,20,16,8,look),z,r)
def train(x,y,w,z=6):
    body='M12 4 H128 C146 4 156 22 157 42 Q157 54 146 54 H12 Q3 54 3 45 V13 Q3 4 12 4Z'
    win=''.join(f'<rect x="{a}" y="14" width="24" height="19" rx="5"/><rect x="{a+2.2}" y="16.2" width="19.6" height="14.6" rx="3.4" fill="#fff"/>' for a in(13,42,71,100))
    wh=''.join(f'<circle cx="{a}" cy="58" r="8"/><circle cx="{a}" cy="58" r="5.6" fill="#fff"/><circle cx="{a}" cy="58" r="2.4"/>' for a in(28,48,112,132))
    return svg(x,y,w,(160,68),f'<rect x="-14" y="65" width="190" height="3.4" rx="1.7"/>{wh}<path d="{body}"/><path d="{body}" fill="#FF383C" transform="translate(80 29) scale(.955 .87) translate(-80 -29)"/><rect x="7" y="38" width="146" height="4.5" fill="#fff"/>{win}<path d="M129 14 h3 q12 5 16 19 h-19Z"/><path d="M131.2 16.4 q9.6 4.4 13 14.4 h-13Z" fill="#fff"/>',z)
def barbell(x,y,w,z=6,r=0):
    p=lambda a,y,wd,h,c,rx:f'<rect x="{a}" y="{y}" width="{wd}" height="{h}" rx="{rx}"/><rect x="{a+2.6}" y="{y+2.6}" width="{wd-5.2}" height="{h-5.2}" rx="{rx-2}" fill="{c}"/>'
    t=lambda a,q:f'<text x="0" y="0" transform="translate({a} 31) rotate({q})" text-anchor="middle" dominant-baseline="central" font-size="11" font-weight="900" fill="#fff" font-family="ui-rounded">CO₂</text>'
    return svg(x,y,w,(200,62),p(14,27,172,9,'#C7C7CC',4.5)+p(0,0,24,62,'#FF8D28',9)+p(176,0,24,62,'#FF8D28',9)+p(27,10,15,42,'#0088FF',6)+p(158,10,15,42,'#0088FF',6)+t(12,-90)+t(188,90),z,r)
def bubble(x,y,t,tail=.5,z=9,size=46,up=0):
    """the app's speech bubble"""
    tl=f'<svg viewBox="0 0 26 20" style="position:absolute;left:calc({tail*100}% - 39px);{"top:-52px;transform:scaleY(-1)" if up else "bottom:-52px"};width:78px;height:60px"><path d="M0 0 H26 L13 20Z" fill="#fff"/></svg>'
    return f'<div class=bb style="position:absolute;z-index:{z};left:{x}px;top:{y}px;transform:translateX(-50%);background:#fff;color:#000;border-radius:54px;padding:36px 54px;font-size:{size}px;line-height:1.25;font-weight:600;text-align:center;white-space:pre;filter:drop-shadow(0 12px 20px rgba(0,0,0,.14))">{t}{tl}</div>'
def sparks(x,y,s,c,r=0,z=7): return svg(x,y,s,(100,100),f'<g stroke="{c}" stroke-width="13" stroke-linecap="round"><path d="M14 40 L6 8"/><path d="M42 50 L66 18"/><path d="M54 78 L92 66"/></g>',z,r)
def star(*a,**k): return "<div class=dd>"+_star(*a,**k)+"</div>"
def _star(x,y,s,c,z=3,r=0): return svg(x,y,s,(100,100),f'<path d="M50 4 Q58 42 96 50 Q58 58 50 96 Q42 58 4 50 Q42 42 50 4Z" fill="{c}" stroke="{c}" stroke-width="6" stroke-linejoin="round"/>',z,r)
def loop(*a,**k): return "<div class=dd>"+_loop(*a,**k)+"</div>"
def _loop(x,y,s,c,r=0,flip=0,z=3): return svg(x,y,s,(300,260),f'<g fill="none" stroke="{c}" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"><path d="M296 6 C250 90 150 150 104 116 C66 84 110 24 146 52 C186 88 120 190 28 236"/><path d="M40 178 L24 238 L88 232"/></g>',z,r,flip)
def bend(x,y,s,c,r=0,flip=0,z=8): return svg(x,y,s,(120,170),f'<g fill="none" stroke="{c}" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"><path d="M96 10 C20 30 4 96 52 148"/><path d="M6 128 L56 152 L66 98"/></g>',z,r,flip)
def ground(y,c,z=2):
    d=f'M-20 {H+20} V{y+60} C100 {y-50} 260 {y-40} 330 {y+40} C430 {y-90} 680 {y-110} 780 {y+20} C880 {y-60} 1040 {y-60} 1090 {y+30} C1180 {y-20} 1290 {y-10} 1340 {y+60} V{H+20}Z'
    return f'<svg width="{W}" height="{H}" style="position:absolute;left:0;top:0;z-index:{z}"><path d="{d}" fill="{c}"/></svg>'
def look(k,part,lang="en"):
    BB=bubbles(lang)
    def card(n,y,w,r,tape=None,z=6,tx=.5,x=.5):
        ratio=dict(week=1044/1224,trip=1224/1200,compare=400/1200,parts=1238/1200,beef=624/1224,fact=324/1224,chart=1358/1200,step2=500/1224,lesson=590/1224,wmedium=480/1092,wlarge=1116/1092)[n]; w*=W; h=w*ratio
        t=f'<div style="position:absolute;left:{w*tx-115}px;top:-50px;width:230px;height:72px;background:{tape};opacity:.88;transform:rotate({-r*1.6-3}deg);clip-path:polygon(0 0,3% 12%,0 25%,3% 38%,0 50%,3% 62%,0 75%,3% 88%,0 100%,100% 100%,97% 88%,100% 75%,97% 62%,100% 50%,97% 38%,100% 25%,97% 12%,100% 0)"></div>' if tape else ''
        return f'<div style="position:absolute;z-index:{z};left:{x*W-w/2}px;top:{y}px;width:{w}px;height:{h}px;transform:rotate({r}deg);filter:drop-shadow(0 16px 22px rgba(20,32,26,.16))"><img src="file://{part(n)}" style="width:100%;display:block">{t}</div>'
    G,O,B,P='#34C759','#FF8D28','#0088FF','#CB30E0'; BK='#000000'; Wt='#FFFFFF'
    if k==0: return dict(bg='#4CD471',ink=BK,hi=BK,hink=Wt),tree(175,1230,430,(1,.4),4)+earth(1150,1330,400,(-1,.3),4)+emi(660,1050,920,(0,.9),1,5)+bubble(880,866,BB['hi'],.36)+card('week',1735,.88,-2,None,6)
    if k==1: return dict(bg='#D3EAFF',ink=BK,hi=B,hink=Wt),loop(1120,230,320,B)+bubble(900,846,BB['trip'],.25)+emi(560,1040,440,(1,.2),1,4)+train(660,1335,1060,5)+card('trip',1800,.80,2,None,6)+speed(B)
    if k==2: return dict(bg='#F2F2F7',ink=BK,hi=G,hink=Wt),star(1150,260,140,O)+star(1030,470,70,G)+earth(660,860,640,(.2,1),4)+card('compare',1400,.90,-3,None,6)+card('parts',1885,.84,2.5,None,5)+bend(1190,1790,120,BK,0,1)
    if k==3: return dict(bg='#FFE0C7',ink=BK,hi=O,hink=BK),burger(985,640,500,7,6)+card('beef',1010,.90,-3,None,6)+bend(190,1610,120,BK)+card('fact',1745,.90,2.5,None,6)+bubble(850,2120,BB['hungry'],.25,9)+emi(430,2300,740,(1,-.7),.8,5)
    if k==4: return dict(bg='#1C1C1E',ink=Wt,hi=O,hink=BK),bubble(700,655,BB['sick'],.42)+barbell(660,915,980,6,-3)+emi(660,1075,740,(0,-.9),.12,5)+card('chart',1600,.82,-2,None,6)
    if k==5: return dict(bg='#EBDDFB',ink=BK,hi=P,hink=Wt),card('wmedium',800,.90,-3,None,6)+bend(180,1450,130,BK)+emi(700,1330,740,(.1,1),1,5)+card('wlarge',1850,.86,2.5,None,6)+star(1190,1480,110,O)
    return dict(bg='#D9F6DF',ink=BK,hi=BK,hink=Wt),loop(1170,500,240,G)+card('step2',800,.90,-3,None,6)+bend(1170,1340,120,BK,0,1)+card('lesson',1450,.90,2.5,None,6)+f'<div style="position:absolute;z-index:2;left:-60px;right:-60px;top:2590px;height:600px;border-radius:120px;background:{G}"></div>'+bubble(830,2110,BB['great'],.38)+tree(215,2215,400,(.8,.1),4)+emi(690,2290,500,(-.5,-.4),1,5)+earth(1120,2375,330,(-1,-.2),4)
def speed(c): return f'<svg width="{W}" height="{H}" style="position:absolute;left:0;top:0;z-index:3"><g stroke="{c}" stroke-width="13" stroke-linecap="round"><path d="M20 1430 H92"/><path d="M-20 1510 H80"/><path d="M34 1590 H92"/></g></svg>'

# iPad and iPhone Duo: the whole app on the device, the characters peeking over it
DEV={'ipad':dict(W=2064,H=2752,cap='ipad',w=.86,top=.395,rad=.036,bz=.018,fs=.078,ss=.030,tt=.050,tw=.53,cx=.745,u=700,b=50,pw=.42,nw=0),
     'iphone-duo':dict(W=2853,H=2007,cap='duo',w=.80,top=.43,rad=.050,bz=.013,fs=.0625,ss=.0225,tt=.062,tw=.53,cx=.765,u=640,b=50,pw=.52,nw=1)}
S5=[('home',0),('tracking',1),('footprint',2),('emitted',4),('step',6)]
def group(s,cx,base,u,BB,b):
    if s=='home': w=.98*u; t=base-.742*w; return emi(cx,t+12,w,(0,.8),1,3)+tree(cx-.56*u,base-.40*u*1.115,.40*u,(1,.3),2)+earth(cx+.47*u,base-.35*u,.38*u,(-1,.3),2)+bubble(cx+60,t-175,BB['hi'],.36,9,b)
    if s=='tracking':
        w=1.16*u; t=base-w*68/160; e=.50*u; q=t+.02*u-.742*e; return emi(cx-.06*u,q+8,e,(1,.2),1,2)+train(cx,t,w,3)+bubble(cx+.26*u,q-215,BB['trip'],.25,9,b)
    if s=='footprint': w=.86*u; return earth(cx,base-.84*w,w,(-.4,1),3)+star(cx+.52*u,base-.80*w,130,'#FF8D28')+star(cx-.62*u,base-.42*w,76,'#34C759')
    if s=='emitted': u=min(u,600); w=.84*u; t=base-.742*w; return emi(cx,t+12,w,(0,-.9),.12,3)+barbell(cx,t-.155*u,1.12*u,4,-3)+bubble(cx+20,t-.20*u-225,BB['sick'],.45,9,min(b,46))
    w=.62*u; t=base-.742*w; return tree(cx-.50*u,base-.46*u*1.115,.46*u,(.9,.2),3)+emi(cx,t+10,w,(-.4,.2),1,3)+earth(cx+.45*u,base-.38*u,.41*u,(-1,0),2)+bubble(cx+40,t-180,BB['great'],.4,9,b)
def device(dev,s,D):
    c=DEV[dev]; W_,H_=c['W'],c['H']; dw=c['w']*W_; bz=dw*c['bz']; sw=dw-2*bz
    return f'<div class=dv style="z-index:4;left:{(W_-dw)/2}px;top:{c["top"]*H_}px;width:{dw}px;height:{sw*H_/W_+2*bz}px;border-radius:{dw*c["rad"]}px;padding:{bz}px"><div class=sc style="border-radius:{dw*(c["rad"]-c["bz"])}px"><img src="file://{D}/captures/{c["cap"]}/{s}.png"></div></div>'

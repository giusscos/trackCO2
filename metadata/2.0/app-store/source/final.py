"""The App Store set, look Playful: python3 final.py [languages] [devices]
Writes ../final/<iphone|ipad|iphone-duo>/<language>/NN-<screen>.jpg"""
import sys,os,html,subprocess
import make as M, playful as PF
from copy_playful import COPY,bubbles
def page(dev,i,lang):
    if dev=='iphone': return M.page('playful',i,lang)
    s,k=PF.S5[i]; c=PF.DEV[dev]; W,H=c['W'],c['H']; o,_=PF.look(k,lambda n:'',lang); h,p=COPY[lang][k]; fs=c['fs']*W; tw=(.475 if (dev,s)==('ipad','emitted') else c['tw'])*W
    body=PF.group(s,c['cx']*W,c['top']*H,c['u'],bubbles(lang),c['b'])+PF.device(dev,s,M.D)
    return f'''<!doctype html><meta charset=utf-8><style>html{{zoom:.5}}*{{margin:0;box-sizing:border-box}}body{{width:{W}px;height:{H}px;overflow:hidden;position:relative;background:{o['bg']};color:{o['ink']};font-family:ui-rounded,sans-serif}}
.t{{position:absolute;z-index:8;top:{c['tt']*H}px;left:{.055*W}px;width:{tw}px}}h1{{font-size:{fs}px;line-height:1.03;font-weight:900;letter-spacing:-.022em;white-space:pre;display:inline-block}}p{{font-size:{c['ss']*W}px;line-height:1.28;font-weight:600;margin-top:{.014*W}px;opacity:.92;{'white-space:nowrap;display:table' if c['nw'] else 'max-width:%spx;text-wrap:balance'%(c['pw']*W)}}}
.dv{{position:absolute;background:#050607;box-shadow:0 0 0 7px #3b3f45,0 0 0 10px #8d939b,0 40px 80px rgba(0,0,0,.26)}}.sc{{height:100%;overflow:hidden;position:relative;background:#f2f2f7}}.sc img{{width:100%;display:block}}
</style><body>{body}<div class=t><h1>{M.mark(h,o)}</h1><p>{html.escape(p)}</p></div>
<script>document.fonts.ready.then(()=>{{const h=document.querySelector('h1');if(h.scrollWidth>{tw})h.style.fontSize=(parseFloat(getComputedStyle(h).fontSize)*{tw}/h.scrollWidth*.995)+'px';const p=document.querySelector('p'),pw={c['pw']*W if c['nw'] else 99999};if(p.offsetWidth>pw)p.style.fontSize=(parseFloat(getComputedStyle(p).fontSize)*pw/p.offsetWidth*.995)+'px';document.querySelectorAll('.bb').forEach(b=>{{const w=b.offsetWidth/2+34;b.style.left=Math.min(Math.max(parseFloat(b.style.left),w),{W}-w)+'px'}});const R=[];document.querySelectorAll('h1,p').forEach(e=>{{const r=document.createRange();r.selectNodeContents(e);R.push(...r.getClientRects())}});document.querySelectorAll('.dd svg').forEach(d=>{{const a=d.getBoundingClientRect();if(R.some(b=>a.left<b.right&&a.right>b.left&&a.top<b.bottom&&a.bottom>b.top))d.style.display='none'}})}})</script>'''
langs=(sys.argv[1] if len(sys.argv)>1 and sys.argv[1]!='all' else ','.join(COPY)).split(','); devs=(sys.argv[2] if len(sys.argv)>2 else 'iphone,ipad,iphone-duo').split(','); L={}
os.makedirs('html',exist_ok=True)
for d in devs:
    W,H=(1320,2868) if d=='iphone' else (PF.DEV[d]['W'],PF.DEV[d]['H']); names=M.S7 if d=='iphone' else [s for s,_ in PF.S5]
    for l in langs:
        o=os.path.abspath(f'../final/{d}/{l}'); os.makedirs(o,exist_ok=True)
        for i,s in enumerate(names): f=f'{M.D}/html/f-{d}-{l}-{i}.html'; open(f,'w').write(page(d,i,l)); L.setdefault(d,[]).append(f'{f}\t{o}/{i+1:02d}-{s}.jpg\t{W}\t{H}')
P=[]
for d,j in L.items(): open(f'html/f{d}.txt','w').write('\n'.join(j)); P.append(subprocess.Popen(['./snap',f'html/f{d}.txt'],stdout=subprocess.DEVNULL))
print([p.wait(500) for p in P],sum(map(len,L.values())))

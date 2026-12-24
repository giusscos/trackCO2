"""python3 sheet.py out.png height look[,look] [language]"""
import sys,glob
from PIL import Image,ImageDraw,ImageFont
N=dict(objects='1  3D objects',simple='2  Simple',components='3  App components',journey='4  Journey',world="5  Emi's world",numbers='6  Big numbers',playful='7  Playful')
h=int(sys.argv[2]); L=sys.argv[3].split(','); g=sys.argv[4] if len(sys.argv)>4 else 'en'; w=h*1320//2868; q=14; T=int(h*.09)
c=Image.new('RGB',(7*(w+q)+q,len(L)*(h+T+q)),'#fff'); d=ImageDraw.Draw(c); f=ImageFont.truetype('/System/Library/Fonts/SFNSRounded.ttf',int(T*.55)); f.set_variation_by_axes([900 if b'eight' in a['name'] else a['default'] for a in f.get_variation_axes()])
for j,l in enumerate(L):
    y=j*(h+T+q); d.text((q,y+T*.2),N[l],font=f,fill='#111')
    for i,p in enumerate(sorted(glob.glob(f'../looks/{l}/{g}/*.jpg'))): c.paste(Image.open(p).resize((w,h),Image.LANCZOS),(q+i*(w+q),y+T))
c.save(sys.argv[1])

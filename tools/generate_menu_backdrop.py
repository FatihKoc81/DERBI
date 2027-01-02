"""Original deterministic background artwork: no third-party photos or logos."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import random

W,H=2400,1080
rng=np.random.default_rng(146); random.seed(146)
y,x=np.mgrid[0:H,0:W].astype(np.float32)
nx=(x-W/2)/(W/2); ny=y/H
a=np.zeros((H,W,3),np.float32); a[:]=[5,12,22]
for rgb,intensity in [([13,27,45],np.exp(-((ny-.40)/.38)**2)),([16,47,115],np.exp(-((nx+.72)/.44)**2-((ny-.38)/.30)**2)),([74,17,29],np.exp(-((nx-.7)/.34)**2-((ny-.42)/.32)**2))]:
    a+=np.asarray(rgb)*intensity[...,None]
im=Image.fromarray(np.uint8(np.clip(a,0,255)),'RGB').convert('RGBA')
crowd=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(crowd)
palette=[(113,143,160),(43,98,169),(182,196,194),(111,42,52),(151,109,74),(38,68,91),(64,79,115),(201,186,151)]
for tier,(cy,curve,rows) in enumerate([(342,125,8),(428,103,11),(555,73,9)]):
    for row in range(rows):
        yy=cy+row*8
        d.line([(xx,yy-curve*((xx-W/2)/(W/2))**2) for xx in range(-50,W+50,14)],fill=(12,21,35,232),width=7)
        for xx in range(-40,W+40,random.choice([11,12,13])):
            ax=xx+random.randint(-3,3); ay=yy-curve*((xx-W/2)/(W/2))**2+random.randint(-2,2)
            if abs((xx+80)%300-150)>139: continue
            fade=.56+tier*.08+random.random()*.17; c=tuple(int(v*fade) for v in random.choice(palette))
            d.ellipse((ax-2,ay-4,ax+2,ay+1),fill=(*c,205)); d.rounded_rectangle((ax-3,ay,ax+3,ay+5),radius=2,fill=(*c,190))
    line=[(xx,cy+rows*8+6-curve*((xx-W/2)/(W/2))**2) for xx in range(-50,W+50,10)]
    d.line(line,fill=(3,9,17,255),width=16); d.line(line,fill=(57,92,116,190),width=3)
im=Image.alpha_composite(im,crowd.filter(ImageFilter.GaussianBlur(1.55)))
roof=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(roof)
for k in range(5):
    y0=92+k*24; d.line([(xx,y0+80*((xx-W/2)/(W/2))**2) for xx in range(-200,W+200,16)],fill=(66,102,140,100-k*10),width=4)
for side in [-1,1]:
    for j in range(7):
        xx=1200+side*(300+j*130); yy=155+int(48*((xx-1200)/1200)**2); d.line([(xx,yy-85),(xx+side*110,yy+28)],fill=(30,50,76,145),width=6)
    for j in range(25):
        xx=1200+side*(310+j*38); yy=224+int(25*((xx-1200)/1200)**2); d.rounded_rectangle((xx-13,yy-4,xx+13,yy+5),radius=3,fill=(183,219,255,224))
im=Image.alpha_composite(im,roof)
field=Image.new('RGBA',(W,H)); fd=ImageDraw.Draw(field); fd.rectangle((0,758,W,H),fill=(8,27,31,255))
for i in range(-10,11):
    cx=W/2+i*170; col=(14,49,48,255) if i%2==0 else (7,32,36,255)
    fd.polygon([(W/2+(cx-W/2)*.35,758),(W/2+(cx+170-W/2)*.35,758),(cx+330,H),(cx-130,H)],fill=col)
for j in range(11000):
    xx=random.randrange(W); yy=random.randrange(758,H); z=(yy-758)/(H-758); fd.line((xx,yy,xx+random.choice([-1,0,1]),yy-max(1,int(z*6))),fill=(35,81,63,random.randint(20,95)),width=1)
im=Image.alpha_composite(im,field.filter(ImageFilter.GaussianBlur(.55)))
glow=np.zeros((H,W,4),np.float32)
for side in [-1,1]:
    for sx,sy in [(1200+side*940,246),(1200+side*690,231)]:
        strength=np.exp(-((x-sx)/190)**2-((y-sy)/110)**2)*.39
        glow[:,:,:3]+=strength[...,None]*np.array([143,184,232]); glow[:,:,3]+=strength*180
        q=np.clip((y-sy)/(H-sy),0,1); target=sx-side*q*440; beam=np.exp(-((x-target)/(14+q*120))**2)*q*(1-q)*.21
        glow[:,:,:3]+=beam[...,None]*np.array([84,143,214]); glow[:,:,3]+=beam*255
glow[:,:,:3]=np.clip(glow[:,:,:3]*2,0,255); im=Image.alpha_composite(im,Image.fromarray(np.uint8(np.clip(glow,0,255)),'RGBA'))
shirts=Image.new('RGBA',(W,H)); sd=ImageDraw.Draw(shirts)
for side in [-1,1]:
    cx=1200+side*635; cy=350
    shape=[(-101,-124),(-225,-72),(-267,54),(-159,109),(-129,53),(-121,258),(121,258),(129,53),(159,109),(267,54),(225,-72),(101,-124),(69,-139),(-69,-139)]
    poly=[(cx+u,cy+v) for u,v in shape]
    mask=Image.new('L',(W,H)); ImageDraw.Draw(mask).polygon(poly,fill=235)
    # Shaded cloth with soft folds, richer core and luminous blue/red rim.
    xx=(x-cx)/180; yy=(y-cy)/410; fac=np.clip(.81+.22*np.cos(xx*4.4)+.07*np.sin(xx*23+yy*4)-.4*yy,.28,1.2)
    col=np.array([25,77,166] if side<0 else [155,38,56]); rgb=np.uint8(np.clip(fac[...,None]*col+rng.normal(0,.85,(H,W,1)),0,255)); cloth=Image.fromarray(rgb,'RGB').convert('RGBA'); cloth.putalpha(mask); shirts=Image.alpha_composite(shirts,cloth); sd=ImageDraw.Draw(shirts)
    sd.line(poly+[poly[0]],fill=(101,161,235,172) if side<0 else (229,117,128,172),width=3)
    for m in [-1,1]:
        sd.line([(cx+m*101,cy-124),(cx+m*123,cy-56),(cx+m*129,cy+53)],fill=(160,183,210,100),width=3); sd.line([(cx+m*163,cy+101),(cx+m*250,cy+54)],fill=(196,214,228,120),width=4)
    sd.arc((cx-76,cy-158,cx+76,cy-71),0,180,fill=(5,12,24,235),width=18); sd.arc((cx-74,cy-156,cx+74,cy-73),0,180,fill=(149,185,220,160),width=3)
im=Image.alpha_composite(im,shirts.filter(ImageFilter.GaussianBlur(.55)))
arr=np.asarray(im.convert('RGB'),dtype=np.float32); vign=1-np.clip((np.abs(nx)**1.65)*.20+(np.maximum(ny-.58,0))*.77,0,.55); arr=arr*vign[...,None]; arr+=rng.normal(0,.8,(H,W,1))
out=Path(__file__).resolve().parents[1]/'native/assets/menu_2027_stadium.jpg'; Image.fromarray(np.uint8(np.clip(arr,0,255)),'RGB').save(out,quality=91,optimize=True,subsampling=0)
print(out.name,out.stat().st_size)

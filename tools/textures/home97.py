"""Original menu artwork for DERBİ 97; no external assets except included OFL font."""
from pathlib import Path
import math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
ASSET=ROOT/'native/assets'
W,H=1870,841
r=random.Random(97)
yy,xx=np.mgrid[0:H,0:W]
glow=np.exp(-(((xx-W/2)/800)**2+((yy-220)/370)**2))
bg=np.stack([5+14*glow,13+29*glow,26+44*glow],-1).astype(np.uint8)
im=Image.fromarray(bg,'RGB')
d=ImageDraw.Draw(im)
# angular stadium, three original stand tiers
for k in range(3):
 y=180+k*96
 d.polygon([(0,y),(480,y+120),(1390,y+120),(1870,y),(1870,y+87),(1390,y+194),(480,y+194),(0,y+87)], fill=(12+5*k,24+5*k,37+6*k))
 for i in range(1500):
  x=r.randrange(W); by=y+int(120*(1-min(1,abs(x-W/2)/W*2)))+r.randrange(8,86)
  c=r.choice([(36,65,88),(77,103,122),(31,80,131),(118,45,58),(144,147,152),(64,83,100)])
  d.ellipse((x,by,x+3,by+5),fill=c)
 for side in [0,1]:
  start=0 if side==0 else 1390; end=480 if side==0 else W
  d.line((start,y+85,end,y+140),fill=(42,63,82),width=5)
# Reflective field lines and pitch stripes
d.polygon([(0,633),(W,633),(W,H),(0,H)],fill=(20,62,38))
for i in range(12):
 x=i*W//12; d.polygon([(x,633),(x+W//12,633),(int((x-W/2)*1.1+W/2)+W//12,H),(int((x-W/2)*1.1+W/2),H)],fill=(25+5*(i%2),71+9*(i%2),40+4*(i%2)))
d.line((935,633,935,840),fill=(140,175,137),width=4)
# Light banks
lights=Image.new('RGBA',(W,H)); ld=ImageDraw.Draw(lights)
for side in [0,1]:
 for i in range(9):
  x=35+i*38 if side==0 else W-35-i*38; y=118+int(i*7)
  ld.ellipse((x-18,y-18,x+18,y+18),fill=(150,210,255,255))
bl=lights.filter(ImageFilter.GaussianBlur(24))
im=Image.alpha_composite(im.convert('RGBA'),bl); im=Image.alpha_composite(im,lights.filter(ImageFilter.GaussianBlur(4)))
d=ImageDraw.Draw(im)
# Fictional players: original stylised illustrations with no real-world face or badge.
def player(cx,base,kit,light,flip):
 def q(points): return [(cx+x*flip,base+y) for x,y in points]
 shadow=(15,24,34); skin=(169,124,83); darker=(127,91,67)
 d.polygon(q([(-160,340),(-143,200),(-85,135),(-55,102),(62,102),(113,140),(156,220),(160,340)]),fill=shadow)
 d.polygon(q([(-151,333),(-142,205),(-85,141),(-56,108),(55,104),(114,149),(146,218),(150,333)]),fill=kit)
 d.polygon(q([(-136,218),(-58,164),(-18,154),(-54,247),(-15,333),(-91,333)]),fill=light)
 d.polygon(q([(44,112),(83,132),(124,170),(109,227),(43,206),(22,164)]),fill=light)
 d.polygon(q([(-35,80),(-22,131),(18,138),(45,93),(31,66)]),fill=darker)
 d.polygon(q([(-52,3),(-48,-30),(-16,-53),(23,-46),(50,-22),(55,18),(41,58),(19,85),(-11,82),(-40,58)]),fill=skin)
 d.polygon(q([(-52,3),(-48,-30),(-16,-53),(23,-46),(50,-22),(55,18),(27,-5),(8,-30),(-16,-19),(-38,12)]),fill=(27,34,44))
 # Simple angular faceless shadow plane; no identifiable facial details.
 d.polygon(q([(8,-28),(29,-9),(42,15),(33,53),(18,80),(0,67),(15,31)]),fill=(149,108,76))
 d.polygon(q([(-132,204),(-143,244),(-108,272),(82,229),(68,200)]),fill=skin)
 d.polygon(q([(126,195),(139,234),(112,266),(-63,227),(-51,199)]),fill=darker)
 d.line(q([(-61,110),(-17,137),(27,122),(55,106)]),fill=(218,230,236),width=7)
 d.rounded_rectangle((cx-43,base+143,cx+43,base+174),radius=7,fill=(20,34,52),outline=(183,207,220),width=2)
 f=font(21); d.text((cx,base+160),'FK',fill=(237,243,250),font=f,anchor='mm')
def font(s): return ImageFont.truetype(str(ASSET/'fonts/InterDisplay-Bold.otf'),s)
player(535,112,(29,70,127),(53,116,191),1)
player(1335,112,(127,35,51),(189,52,73),-1)
# Title, own shield and ball
d.polygon([(935,66),(1098,115),(1087,235),(935,368),(783,235),(771,115)],fill=(10,24,44),outline=(106,193,243),width=5)
d.polygon([(935,79),(1082,122),(1072,225),(935,348),(798,225),(787,122)],outline=(39,89,128),width=3)
d.ellipse((899,107,971,179),fill=(242,246,248),outline=(85,124,145),width=4)
for a in range(5):
 t=a*2*math.pi/5; x=935+23*math.cos(t); y=143+23*math.sin(t)
 p=[(x+9*math.cos(t+i*2*math.pi/5),y+9*math.sin(t+i*2*math.pi/5)) for i in range(5)]
 d.polygon(p,fill=(12,28,45))
d.text((935,218),"DERBİ",font=font(83),anchor='mm',fill=(245,250,255),stroke_width=1,stroke_fill=(8,26,47))
d.text((935,277),"FUTBOL OYUNU",font=font(26),anchor='mm',fill=(107,211,251))
d.text((935,314),"FK GAME",font=font(18),anchor='mm',fill=(203,222,232))
# Same positions as MainMenu HOME_RECTS.
tiles=[(115,433,475,645,'HIZLI MAÇ','Hemen maça başla',(49,161,248),'ball'),
(475,433,780,645,'LİG','',(75,146,245),'shield'),(790,433,1090,645,'KUPA','',(245,189,65),'cup'),
(1105,433,1425,645,'PENALTILAR','Penaltı atışları',(237,75,108),'target'),(1420,433,1765,645,'VİTRİN MAÇI','CPU - CPU maç izle',(170,134,255),'screen'),
(318,673,615,757,'TAKTİK','',(84,166,233),'small'),(627,673,925,757,'KADRO','',(84,166,233),'small'),(945,673,1245,757,'AYARLAR','',(84,166,233),'small'),(1262,673,1548,757,'ÇIKIŞ','',(236,101,122),'small')]
def mark(kind,x,y,c):
 if kind=='ball':
  d.ellipse((x-34,y-34,x+34,y+34),fill=(232,244,255),outline=c,width=4)
  d.regular_polygon((x,y,15),n_sides=5,fill=(13,32,59))
  for a in range(5):
   t=a*2*math.pi/5; d.line((x+13*math.cos(t),y+13*math.sin(t),x+33*math.cos(t),y+33*math.sin(t)),fill=(13,32,59),width=5)
 elif kind=='shield':
  d.polygon([(x-30,y-32),(x+30,y-32),(x+26,y+16),(x,y+34),(x-26,y+16)],outline=c,width=5); d.regular_polygon((x,y,15),n_sides=5,fill=c)
 elif kind=='cup':
  d.rounded_rectangle((x-20,y-32,x+20,y+12),radius=10,fill=c); d.arc((x-39,y-32,x+39,y+14),0,180,fill=c,width=6); d.line((x,y+8,x,y+28),fill=c,width=8); d.line((x-23,y+30,x+23,y+30),fill=c,width=6)
 elif kind=='target':
  for k in [31,20,9]: d.ellipse((x-k,y-k,x+k,y+k),outline=c,width=5)
  d.line((x,y,x+42,y-42),fill=(243,248,252),width=7)
 elif kind=='screen':
  d.rounded_rectangle((x-42,y-28,x+42,y+25),radius=5,outline=c,width=5); d.polygon([(x-9,y-13),(x+16,y),(x-9,y+13)],fill=c); d.line((x,y+29,x,y+37),fill=c,width=5)
for x1,y1,x2,y2,t,sub,c,k in tiles:
 x1+=6;x2-=6
 d.rounded_rectangle((x1+3,y1+6,x2+3,y2+6),radius=22,fill=(4,9,19))
 d.rounded_rectangle((x1,y1,x2,y2),radius=21,fill=(10,24,43),outline=c+(255,),width=3)
 d.rounded_rectangle((x1+10,y1+10,x2-10,y1+16),radius=3,fill=c)
 x=(x1+x2)//2
 if k=='small': d.text((x,(y1+y2)//2+2),t,font=font(28),anchor='mm',fill=(242,248,255))
 else:
  mark(k,x,y1+62,c)
  d.text((x,y1+142),t,font=font(29),anchor='mm',fill=(242,248,255))
  if sub: d.text((x,y1+181),sub,font=font(18),anchor='mm',fill=(179,206,221))
im=im.convert('RGB')
im.save(ASSET/'home_bg.jpg',quality=95,subsampling=0)
im.filter(ImageFilter.GaussianBlur(29)).save(ASSET/'home_bg_blur.jpg',quality=87)

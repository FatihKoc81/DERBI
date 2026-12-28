#!/usr/bin/env python3
from pathlib import Path
import json, sys
from PIL import Image, ImageChops

d = Path(sys.argv[1])
g = json.loads((d/"geometry.json").read_text())
before = Image.open(d/"baseline.png").convert("RGB")
after = Image.open(d/"clean.png").convert("RGB")
other = Image.open(d/"selected_other.png").convert("RGB")
assert before.size == after.size == other.size
w,h = after.size
sx,sy = w/g["logical_w"], h/g["logical_h"]

def artbox(x0,y0,x1,y1):
    l = round((g["x"]+g["w"]*x0/1870)*sx)
    t = round((g["y"]+g["h"]*y0/841)*sy)
    r = round((g["x"]+g["w"]*x1/1870)*sx)
    b = round((g["y"]+g["h"]*y1/841)*sy)
    return max(0,l),max(0,t),min(w,r),min(h,b)

def bright(im,box):
    return sum(1 for r,g,b in im.crop(box).getdata() if max(r,g,b)>95)

# In the rendered screenshot, the old brightly edged chips/icons must disappear.
right=artbox(1107,15,1798,79)
old=bright(before,right); new=bright(after,right)
assert old>200 and new<max(25,old*0.035), (old,new)
print("RENDER PASS: right header bright frame/icon pixels",old,"->",new)
# Top and bottom edges of the left frame, outside the live crest/name.
left_top=artbox(145,15,505,27)
left_bottom=artbox(145,84,495,97)
old=sum(bright(before,b) for b in (left_top,left_bottom))
new=sum(bright(after,b) for b in (left_top,left_bottom))
assert old>120 and new<max(20,old*0.06), (old,new)
print("RENDER PASS: left frame edges removed",old,"->",new)
# Source art outside the top band (players, DERBİ logo, nine mode buttons) must not change.
below=artbox(0,112,1870,841)
diff=ImageChops.difference(before.crop(below),after.crop(below))
n=sum(px!=(0,0,0) for px in diff.getdata())
total=diff.width*diff.height
assert n < max(2,total*0.002), (n,total)
print("RENDER PASS: non-header art preserved",total-n,"of",total,"pixels exactly")
# A different selected team visibly redraws only top-left team info: no static image substitute.
team=artbox(145,20,560,95)
a=after.crop(team); b=other.crop(team)
changed=sum(px!=(0,0,0) for px in ImageChops.difference(a,b).getdata())
assert changed>100,changed
rightchange=ImageChops.difference(after.crop(right),other.crop(right))
assert rightchange.getbbox() is None, "team redraw affected top-right empty header"
print("RENDER PASS: live team crest/name changes",changed,"pixels, right header unchanged")
print("DERBI HOME PIXEL VALIDATION OK",w,h)

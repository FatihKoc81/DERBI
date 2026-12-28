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
# Team badge/name must be entirely absent, independent of which team is selected.
team=artbox(145,20,560,95)
a=after.crop(team); b=other.crop(team)
assert ImageChops.difference(a,b).getbbox() is None, "selected team changes empty home header"
assert bright(after,artbox(155,24,450,87)) < 25, "new empty header contains bright team icon/text"
print("RENDER PASS: team name and crest are absent regardless of selected club")
# Compare against exact Test88 screenshot; only upper left badge/name and visible
# build number at bottom right may change. The rest must remain identical.
prior=Image.open(Path(sys.argv[2])/d.name/"clean.png").convert("RGB")
assert prior.size == after.size
diff=ImageChops.difference(prior,after)
old_team=prior.crop(team)
assert ImageChops.difference(old_team,a).getbbox() is not None, "prior team header was not removed"
from PIL import ImageDraw
ImageDraw.Draw(diff).rectangle(team,fill=(0,0,0))
ImageDraw.Draw(diff).rectangle((w-220,h-100,w,h),fill=(0,0,0))
n=sum(px!=(0,0,0) for px in diff.getdata())
assert n < 50,(n,w,h)
print("RENDER PASS: exact Test88 outside removed badge/name and build number unchanged",w*h-n,"pixels")
print("DERBI HOME PIXEL VALIDATION OK",w,h)

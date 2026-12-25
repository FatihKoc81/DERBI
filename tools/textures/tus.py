"""Dokunmatik tuş figürleri: _ikon_uret.gd çıktısını (SHOT_DIR) 3×3 atlas yapar. Kırmızı figür = soluk ikinci oyuncu."""
import sys,os,numpy as np
from PIL import Image
g=sys.argv[1]; o=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../native/assets/ui/tus.png')
AD=['sut','pas','ara','kosu','orta','kayma','degis','baski','kafa']; at=Image.new('RGBA',(768,768))
for i,a in enumerate(AD):
    v=np.asarray(Image.open(f'{g}/{a}.png').convert('RGBA')).astype(float)/255; s=v[...,0]>v[...,1]+.1; k=v[...,0]
    al=v[...,3]*np.where(s,.5,1.); c=np.where(v[...,3]>0,.45+.55*k,1.)
    im=np.stack([c*al]*3+[al],-1); im=Image.fromarray((im*255).astype(np.uint8)).resize((256,256),Image.LANCZOS); b=np.asarray(im).astype(float); A=np.maximum(b[...,3:],1); b[...,:3]=np.where(b[...,3:]>0,np.clip(b[...,:3]/A*255,0,255),255)
    at.paste(Image.fromarray(b.astype(np.uint8)),((i%3)*256,(i//3)*256))
at.save(o,optimize=True); print(os.path.getsize(o))

"""Hızlı kil önizleme (yazılım çizici, numpy): ön ve 3/4 görünüş."""
import sys; from bas import *
from PIL import Image
def render(P,yaw,W=360,H=440):
    N=normals(P); c,s=np.cos(yaw),np.sin(yaw); R=np.array([[c,0,s],[0,1,0],[-s,0,c]]); Q=(P-[0,1.66,.05])@R.T; n=N@R.T
    k=1500; cam=1.1; zc=cam-Q[:,2]; X=W/2+Q[:,0]*k*cam/zc; Y=H/2-Q[:,1]*k*cam/zc
    L=np.array([.5,.55,.68]); L/=np.linalg.norm(L); sh=.18+.62*np.clip(n@L,0,1)+.22*np.clip(n@np.array([-.7,.1,.7]),0,1)+.12*np.clip(n[:,1],0,1)
    col=np.where(PT==14,1.1,1.0)*sh; keep=~np.isin(PT[T[:,0]],(13,15)); buf=np.full((H,W),1e9); im=np.full((H,W),.25)
    for t in T[keep]:
        x=X[t];y=Y[t]; x0,x1=int(max(x.min(),0)),int(min(x.max()+1,W-1)); y0,y1=int(max(y.min(),0)),int(min(y.max()+1,H-1))
        if x1<x0 or y1<y0: continue
        d=(x[1]-x[0])*(y[2]-y[0])-(x[2]-x[0])*(y[1]-y[0])
        if d>=0 and 0: continue
        if abs(d)<1e-9: continue
        gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); u=((gx-x[0])*(y[2]-y[0])-(x[2]-x[0])*(gy-y[0]))/d; v=((x[1]-x[0])*(gy-y[0])-(gx-x[0])*(y[1]-y[0]))/d
        ins=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)
        if not ins.any(): continue
        zz=zc[t[0]]*(1-u-v)+zc[t[1]]*u+zc[t[2]]*v; b=buf[y0:y1+1,x0:x1+1]; o=ins&(zz<b); b[o]=zz[o]; im[y0:y1+1,x0:x1+1][o]=(col[t[0]]*(1-u-v)+col[t[1]]*u+col[t[2]]*v)[o]
    return im
if __name__=='__main__':
    from multiprocessing import Pool
    hh=list(heads()); jobs=[(P,a) for P in hh for a in (0,.75)]
    with Pool(4) as p: r=p.starmap(render,jobs)
    cols=10; rows=(len(r)+cols-1)//cols; h,w=r[0].shape; c=np.zeros((rows*h,cols*w))
    for i,x in enumerate(r): c[i//cols*h:i//cols*h+h,i%cols*w:i%cols*w+w]=x
    im=Image.fromarray((np.clip(c,0,1)**.8*255).astype(np.uint8)); im=im.resize((im.width*2000//im.width,im.height*2000//im.width),3); im.save('/tmp/kafalar.jpg',quality=92)

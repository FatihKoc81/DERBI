"""Ortak kafa: altı vücut varyantının yüz köşeleri aynı topolojide; ortalamaları 'kanonik' kafadır. Yüz dokusu kanonik konumdan
öne bakan eksen etrafında açılır (proj), böylece her yüzde göz/dudak/kaş aynı doku yerine düşer."""
import sys, os
import numpy as np, dpm
SRC=os.environ.get('MOUT','/tmp/mout')                      # kit.py çıktısı
TEX=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../native/assets/players/tex')
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
M=[dpm.read(f'{SRC}/body_{v}_0.bin') for v in range(6)]
def hs(m):
    p=np.rint(m['C'][:,0]*16); return np.where(np.isin(p,(0,13,14,15))&(m['C'][:,2]>.02))[0],p
S=[hs(m)[0] for m in M]; PT=hs(M[0])[1][S[0]].astype(int)
HP=np.stack([M[v]['R'][S[v],:3] for v in range(6)]).astype(float)
PC=HP.mean(0); UV=M[0]['UV'][S[0]].astype(float); HW=M[0]['C'][S[0],2]
inv=-np.ones(len(M[0]['P']),int); inv[S[0]]=np.arange(len(S[0])); T=inv[M[0]['I']]; T=T[(T>=0).all(1)]
CEN=np.array([0,1.655,0.045])
def proj(P):
    d=P-CEN; d=d/np.maximum(np.linalg.norm(d,axis=-1,keepdims=True),1e-9); t=np.arccos(np.clip(d[...,2],-1,1))/np.pi; r=.5*(1-(1-t)**1.6); q=np.hypot(d[...,0],d[...,1])+1e-9
    return np.stack([.5+r*d[...,0]/q,.5-r*d[...,1]/q],-1)
def weld(P):
    _,i=np.unique(np.round(P,5),axis=0,return_inverse=True); return i.reshape(-1)
GW=weld(PC)
def normals(P,Tr=None,g=None):
    Tr=T if Tr is None else Tr; g=GW if g is None else g; a,b,c=(P[Tr[:,k]] for k in range(3)); n=-np.cross(b-a,c-a)
    N=np.zeros((g.max()+1,3))
    for k in range(3): np.add.at(N,g[Tr[:,k]],n)
    N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12); return N[g]

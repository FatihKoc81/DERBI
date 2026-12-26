"""Gövde ağlarından kafayı ayırır: 6 gövde (kafasız, boynu ortak halkaya bağlı) + len(HEADS) ayrı kafa ağı.
python3 kafa.py <çıkış klasörü>   (MOUT = kit.py çıktısı)"""
import sys,struct; from bas import *; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')); from beden import boyun
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
def compact(m,I):
    u,i=np.unique(I.reshape(-1),return_inverse=True); r={k:v[u] for k,v in m.items() if k!='I'}; r['I']=i.reshape(-1,3); return r
def halka(P,I):
    """ağın açık kenar köşeleri (konuma göre birleşik)"""
    from collections import Counter
    u,i=np.unique(np.round(P,6),axis=0,return_inverse=True); f=i.reshape(-1)[I]; c=Counter(tuple(sorted((int(x),int(y)))) for a,b in ((0,1),(1,2),(2,0)) for x,y in zip(f[:,a],f[:,b])); return u[np.unique([k for k,n in c.items() if n==1])]
HK=halka(PC,T[(PT[T]==0).all(1)]); HK=HK[HK[:,1]<1.56]; RD=np.sqrt(((PC[:,None]-HK[None])**2).sum(-1)).min(1); RW=ss(.0002,.030,RD)[:,None]        # boyun halkası: burada bütün kafalar aynı
for v in range(6):
    m={k:a.copy() for k,a in M[v].items()}; ins=np.zeros(len(m['P']),bool); ins[S[v]]=True
    ih=ins[m['I']].all(1); body=m['I'][~ih]
    # boyun: ortak kafanın halkasına yumuşak geçiş
    low=np.where((PT==0)&(HW<.6)&(PC[:,1]<1.56))[0]; src=HP[v][low]; dl=PC[low]-src
    P=m['R'][:,:3].astype(float); near=np.where((P[:,1]>1.38)&(P[:,1]<1.58)&(np.hypot(P[:,0],P[:,2]-.02)<.15))[0]
    d2=((P[near][:,None]-src[None])**2).sum(-1); j=d2.argmin(1); w=np.exp(-d2.min(1)/.022**2); D=dl[j]*w[:,None]
    m['R'][near,:3]+=D; m['P'][near]+=D
    q=m['P']; d=np.sqrt(((q[near][:,None]-HK[None])**2).sum(-1)); jj=d.argmin(1); ok=d.min(1)<.0012; q[near[ok]]=HK[jj[ok]]        # dikişte aralık kalmasın
    r=compact(m,body); dpm.write(f'{out}/body_{v}_0.bin',r); print('gövde',v,len(r['P']),len(r['I']))
def write2(p,m):
    dpm.write(p,m); b=bytearray(open(p,'rb').read()); b[:4]=b'DPM2'; open(p,'wb').write(bytes(b)+m['UV2'].astype('<f4').tobytes())
keep=T[PT[T[:,0]]!=13]
HN=np.stack([M[v]['N'][S[v]] for v in range(6)]).mean(0); AO=np.stack([M[v]['R'][S[v],3] for v in range(6)]).mean(0)
Bn=M[0]['B'][S[0]]; Wt=M[0]['W'][S[0]]
# ağız içi: dudakların arkasında kalan köşeler (önünde başka yüzey olan) işaretlenir
IN=np.zeros(len(PC)); cand=np.where((PT==0)&(np.abs(PC[:,0])<.027)&(PC[:,1]>1.580)&(PC[:,1]<1.632)&(PC[:,2]>.05))[0]; tr=T[(PT[T]==0).all(1)]; tr=tr[(np.abs(PC[tr][:,:,0]).max(1)<.05)&(PC[tr][:,:,1].min(1)>1.55)&(PC[tr][:,:,1].max(1)<1.66)]; a,b_,c=(PC[tr[:,k]] for k in range(3))
for i in cand:
    q=PC[i]; dd=(b_[:,0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(b_[:,1]-a[:,1]); dd=np.where(np.abs(dd)<1e-12,1e-12,dd); u=((q[0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(q[1]-a[:,1]))/dd; v=((b_[:,0]-a[:,0])*(q[1]-a[:,1])-(q[0]-a[:,0])*(b_[:,1]-a[:,1]))/dd; z=a[:,2]*(1-u-v)+b_[:,2]*u+c[:,2]*v
    IN[i]=((u>-.001)&(v>-.001)&(u+v<1.001)&(z>q[2]+.0022)).any()
print('ağız içi köşe',int(IN.sum()))
def dis(ust,P):
    """diş dizisi: dudak arkasında yay; P: bu kafanın dudak ortası farkı"""
    n=15; x=np.linspace(-.024,.024,n); z=.1495-17*x*x; y0,y1=(1.6032,1.6135) if ust else (1.5985,1.6085); y0=np.where(ust,y0+np.abs(x)*.06,y0); p=np.concatenate([np.stack([x,np.full(n,1.)*y0,z],1),np.stack([x,np.full(n,1.)*y1,z-.0008],1)])
    N=np.stack([38*p[:,0],0*p[:,0],0*p[:,0]+1],1); N/=np.linalg.norm(N,axis=1,keepdims=True); I=[]
    for k in range(n-1): I+=[[k,k+n,k+1],[k+1,k+n,k+n+1]]
    m=2*n; uvd=np.stack([(p[:,0]+.024)/.048,np.repeat([0.,1.],n)],1); B=np.zeros((m,4),int); B[:,0]=5; W=np.zeros((m,4)); W[:,0]=1
    return dict(P=p+P,N=N,UV=uvd,C=np.stack([np.full(m,(12 if ust else 11)/16.),np.zeros(m),np.ones(m),np.zeros(m)],1),B=B,W=W,R=np.concatenate([p,np.ones((m,1))],1),UV2=uvd,I=np.array(I))
def ekle(a,b):
    k=len(a['P']); r={q:np.concatenate([a[q],b[q]]) for q in a if q!='I'}; r['I']=np.concatenate([a['I'],b['I']+k]); return r
def arka(P):
    x=np.linspace(-.031,.031,9); z=.1325-19*x*x; p=np.concatenate([np.stack([x,0*x+y,z],1) for y in (1.6245,1.578)]); m=18; I=[]
    for k in range(8): I+=[[k,k+1,k+9],[k+1,k+10,k+9]]
    N=np.tile([0.,0.,1.],(m,1)); B=np.zeros((m,4),int); B[:,0]=5; W=np.zeros((m,4)); W[:,0]=1; uv=proj(p); I=np.array(I); a=p[I]; s=np.sign(np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0])[:,2].mean()); D=T[(PT[T]==0).all(1)]; q=PC[D]; f=np.sign((np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])*(q.mean(1)-[0,1.68,.04])).sum(1).sum())
    if s!=f: I=I[:,::-1]
    return dict(P=p+P,N=N,UV=uv,C=np.stack([np.zeros(m),np.zeros(m),np.ones(m),np.ones(m)],1),B=B,W=W,R=np.concatenate([p*[1,1,0]+[0,0,.05],np.ones((m,1))],1),UV2=uv,I=I)
mid=np.where((PT==0)&(np.abs(PC[:,0])<.004)&(np.abs(PC[:,1]-1.6106)<.004)&(PC[:,2]>.15))[0]
uva=proj(PC); uv=np.where((PT==0)[:,None],uva,UV)
for k,P in enumerate(heads()):
    P=PC+(P-PC)*np.where(PT[:,None]==0,RW,1.)
    P=P+boyun(PC)*(PT==0)[:,None]; n=normals(P); w=ss(.02,.30,HW)[:,None]; w=np.where((PT==0)[:,None],w,1); n=n*w+HN*(1-w); n/=np.linalg.norm(n,axis=1,keepdims=True)
    lash=PT==15; n[lash]=HN[lash]
    C=np.stack([PT/16.,0*HW,HW,IN],1); m=dict(P=P,N=n,UV=uv,C=C,B=Bn,W=Wt,R=np.concatenate([PC,AO[:,None]],1),UV2=UV,I=keep)
    r=compact(m,keep); dm=(P[mid]-PC[mid]).mean(0); r=ekle(ekle(ekle(r,dis(True,dm)),dis(False,dm)),arka(dm)); write2(f'{out}/kafa_{k}.bin',r)
print('kafa',len(HEADS),len(r['P']),len(r['I']))

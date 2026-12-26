from canon import *
sk=PT==0
def G(P,c,s):
    q=0
    ax=np.abs(P[:,0])
    for k,(cc,sc) in enumerate(zip(c,s)):
        if cc is None: continue
        q=q+(((ax if k==0 else P[:,k])-cc)/sc)**2
    return np.exp(-q)
def morph(P,PCx=None,**m):
    """P'yi kanonik konuma (PC) göre biçimlendirir; birimler mm ya da oran."""
    C=PC; ax=np.abs(C[:,0]); sx=np.where(C[:,0]>=0,1.,-1.)*ss(0,.004,ax); y=C[:,1]; z=C[:,2]; D=np.zeros_like(P); mm=.001
    front=ss(.03,.09,z); g=lambda *a:G(C,*a); neck=ss(1.52,1.56,y+ (z-.1)*.25)
    f=lambda k:m.get(k,0)*mm
    j=np.exp(-((y-1.588)/.034)**2)*ss(.02,.052,ax)*ss(-.02,.04,z)*neck
    D[:,0]+=sx*f('jaw')*j
    low=ss(1.602,1.562,y)*ss(.05,.11,z)*ss(1.53,1.556,y+(z-.1)*.1)
    D[:,1]-=f('chin_len')*low; D[:,2]+=f('chin_fwd')*g((0,1.57,None),(.032,.018,1))*ss(.09,.13,z)
    D[:,0]+=sx*f('chin_w')*g((.02,1.57,None),(.014,.018,1))*ss(.09,.13,z)
    c=g((.060,1.658,.095),(.018,.016,.035)); D[:,0]+=sx*f('cheekbone')*c*.75; D[:,2]+=f('cheekbone')*c*.5
    c=g((.046,1.622,None),(.018,.020,1))*front; D[:,0]+=sx*f('cheek')*c*.7; D[:,2]+=f('cheek')*c*.7
    n=np.exp(-(ax/.026)**4)*ss(1.624,1.634,y)*ss(1.692,1.664,y)*ss(.138,.152,z)   # burun bölgesi
    al=g((.014,1.6405,None),(.011,.012,1))*ss(.138,.15,z)
    D[:,0]+=sx*f('nose_w')*al
    D[:,2]+=f('nose_proj')*g((0,1.643,None),(.016,.016,1))*ss(.146,.166,z)
    D[:,1]-=f('nose_len')*g((0,1.640,None),(.020,.015,1))*ss(.146,.158,z)
    D[:,2]+=f('bridge')*g((0,1.672,None),(.0095,.016,1))*front
    D[:,0]+=sx*f('bridge_w')*g((.009,1.667,None),(.007,.02,1))*front
    D[:,2]+=f('hump')*g((0,1.662,None),(.008,.008,1))*front
    b=g((.028,1.701,None),(.030,.011,1))*front; D[:,2]+=f('ridge')*b; D[:,1]-=f('ridge')*b*.4
    D[:,1]+=f('brow_y')*g((.034,1.699,None),(.03,.012,1))*front
    for sd in (1,-1):
        ec=np.array([sd*.0308,1.6806,.137]); r=C-ec; w=np.exp(-((r[:,0]/.024)**2+(r[:,1]/.015)**2)**1.5)*ss(.09,.12,z)*(C[:,0]*sd>0); eyeb=(PT==14)&(C[:,0]*sd>0); w=np.where(eyeb,1,w)
        s=m.get('eye',0)*.01; D+=np.where(eyeb[:,None],r*s*.4,r*np.array([s,s*1.25,0])*w[:,None])
        D[:,0]+=sd*f('eye_dx')*w; t=m.get('eye_tilt',0)*np.pi/180; D[:,1]+=sd*r[:,0]*t*w*(~eyeb)
    lid=g((.031,1.6885,None),(.017,.0045,1))*front*(PT!=14); D[:,1]-=f('hood')*lid; D[:,2]+=f('hood')*.6*lid
    lp=g((0,1.6105,None),(.030,.013,1))*ss(.135,.145,z); dy=y-1.6105
    D[:,1]+=dy*m.get('lips',0)*.01*lp*1.6; D[:,2]+=f('lip_fwd')*g((0,1.6105,None),(.022,.011,1))*ss(.135,.147,z)
    D[:,0]+=sx*f('mouth_w')*g((.026,1.611,None),(.014,.012,1))*ss(.125,.14,z)
    kos=g((.0245,1.6085,None),(.0085,.009,1))*ss(.115,.135,z); D[:,1]+=f('kose')*kos; D[:,0]+=sx*f('kose')*.35*kos       # ağız köşesi
    D[:,2]+=f('muzzle')*g((0,1.612,None),(.034,.024,1))*ss(.12,.145,z)
    fw=m.get('face_w',0)*.01*ss(1.555,1.58,y)*ss(1.73,1.70,y)*ss(-.01,.05,z); D[:,0]+=C[:,0]*fw
    te=g((.066,1.705,.085),(.018,.022,.03)); D[:,0]+=sx*f('temple')*te
    fh=g((0,1.725,None),(.05,.02,1))*ss(.1,.14,z); D[:,2]+=f('forehead')*fh
    ear=ss(.0735,.079,ax)*ss(1.60,1.625,y); D[:,0]+=sx*f('ear_out')*ear; D[:,1]+=(y-1.655)*m.get('ear',0)*.01*ear
    return P+D
theta=np.arccos(np.clip(((PC-CEN)/np.linalg.norm(PC-CEN,axis=1,keepdims=True))[:,2],-1,1))
line=1.612+(1.722-1.612)*ss(.035,.112,PC[:,2])
FM=ss(line+.05,line-.03,PC[:,1])*ss(1.525,1.565,PC[:,1]+(PC[:,2]-.09)*.2)*ss(-.03,.03,PC[:,2]); FM=np.where(np.isin(PT,(13,14,15)),1,FM)
# yaka hizasında bütün kafalar aynı: gövdeyle dikiş
def head(mix,**m):
    P=PC+sum(w*(HP[i]-PC) for i,w in mix.items())*FM[:,None]
    base=dict(jaw=-5.6,cheek=-3.6,eye=10,chin_w=-1.5,chin_len=-3.0,nose_w=-1.6,nose_proj=-1.0,kose=2.6,lip_fwd=-.8,face_w=-1.2)       # MakeHuman kutu çenesi daralır, göz bir tık büyür
    for k,v in m.items(): base[k]=base.get(k,0)+v
    P=morph(P,**base)
    P[GW]*=1; return P
HEADS=[
 # 0-5 açık/buğday
 dict(mix={0:.9},jaw=2,chin_len=1,ridge=1.5,hump=1.2,nose_len=1,lips=-12,brow_y=-1),
 dict(mix={1:1.1},jaw=-3,chin_len=4,cheek=-3,cheekbone=2.5,nose_w=-1.5,nose_proj=1.5,eye_dx=-.8,face_w=-3,lips=-5),
 dict(mix={5:.8},jaw=1,cheek=3,nose_w=1,nose_len=-2,chin_len=-3,eye_dx=1,face_w=3,lips=8,forehead=1.5),
 dict(mix={0:.4,1:.5},jaw=4,chin_w=3,chin_fwd=3,ridge=3,brow_y=-1.5,nose_w=1.5,bridge=1,hump=2.5,nose_len=2.5,eye=-4,lips=-10,cheekbone=1),
 dict(mix={1:.5,5:.4},jaw=-4,chin_len=-1,cheekbone=3,cheek=-2.5,eye=5,lips=14,nose_w=-1,eye_tilt=3,mouth_w=1.5,face_w=-2),
 dict(mix={2:.9},jaw=0,chin_len=2,nose_len=3,nose_proj=3,hump=3,bridge=1.5,ridge=1.5,cheek=-3,lips=4,ear_out=2,ear=8),
 # 6-7 esmer
 dict(mix={2:.6,4:.3},jaw=3,cheek=2,nose_w=2.5,lips=15,lip_fwd=1,ridge=2,brow_y=-1.5,chin_len=-1,face_w=2),
 dict(mix={2:.4,1:.5},jaw=-2,chin_len=5,chin_fwd=1.5,nose_len=2,bridge=1.5,eye_tilt=-3,cheekbone=1,cheek=-2,lips=-2,mouth_w=2,face_w=-3),
 # 8-9 çekik gözlü
 dict(mix={5:1.15},jaw=2,cheekbone=3,cheek=2,hood=2,bridge=-2.5,nose_w=1.5,eye_tilt=5,face_w=3,ridge=-1.5,chin_len=-1),
 dict(mix={5:.9,1:.2},jaw=-4,cheekbone=3.5,cheek=-2,hood=1.5,bridge=-1.5,eye_tilt=4,chin_len=2,lips=6,ridge=-1),
 # 10-14 koyu
 dict(mix={3:.95},jaw=0,nose_w=3.5,lips=28,lip_fwd=2.5,muzzle=2,cheekbone=2,ridge=1,chin_len=0),
 dict(mix={4:1.05},jaw=3,chin_w=2,nose_w=4.5,nose_len=1,lips=20,lip_fwd=2,ridge=2.5,brow_y=-1.5,cheek=2,face_w=3,eye=-3),
 dict(mix={3:.6,4:.3},jaw=-4,chin_len=4,cheekbone=4,cheek=-3.5,nose_w=1,lips=18,lip_fwd=1.5,face_w=-3,eye=4,ear_out=2),
 dict(mix={4:.5,1:.4},jaw=-1,nose_w=2,lips=12,bridge=1,chin_fwd=2,cheekbone=1.5,brow_y=1,mouth_w=1.5),
 dict(mix={3:.8,5:.2},jaw=1,chin_len=-3,cheek=3.5,nose_w=5,nose_len=-1.5,lips=32,lip_fwd=3,muzzle=1.5,eye=4,eye_dx=1.2,face_w=2,forehead=2),
]
def heads():
    for h in HEADS:
        h=dict(h); mix=h.pop('mix'); yield head(mix,**h)

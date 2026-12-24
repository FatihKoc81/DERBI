import struct, numpy as np
def read(p):
    b=open(p,'rb').read(); n,ni=struct.unpack('<II',b[4:12]); o=12; d={}
    for k,c,t in (('P',3,'f4'),('N',3,'f4'),('UV',2,'f4'),('C',4,'f4'),('B',4,'i4'),('W',4,'f4'),('R',4,'f4')):
        s=n*c*4; d[k]=np.frombuffer(b[o:o+s],'<'+t).reshape(n,c).copy(); o+=s
    d['I']=np.frombuffer(b[o:o+ni*4],'<i4').reshape(-1,3).copy(); return d
def write(p,m):
    n=len(m['P'])
    with open(p,'wb') as f:
        f.write(struct.pack('<4sII',b'DPM1',n,m['I'].size))
        for k,t in (('P','f4'),('N','f4'),('UV','f4'),('C','f4'),('B','i4'),('W','f4'),('R','f4'),('I','i4')): f.write(m[k].astype('<'+t).tobytes())

import json,struct,gzip,numpy as np
def load(p):
    b=open(p,'rb').read()
    if b[:2]==b'\x1f\x8b': b=gzip.decompress(b)
    assert struct.unpack('<I',b[:4])[0]==827344973
    n=struct.unpack('<I',b[4:8])[0]; h=json.loads(b[8:8+n]); data=b[8+n:]
    T={'Float32Array':np.float32,'Uint32Array':np.uint32,'Uint16Array':np.uint16,'Int16Array':np.int16,'Uint8Array':np.uint8}
    arr={a['name']:np.frombuffer(data,T[a['type']],a['length'],a['offset']) for a in h['arrays']}
    return h['meta'],arr

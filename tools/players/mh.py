import sys, json, numpy as np
import os
sys.path.insert(0, os.path.dirname(__file__))
from packlib import load
A = os.environ.get('MH_ASSETS', 'ara3d-data/package/assets') + '/'
BM, BA = load(A + 'base.pack')
TM, TA = load(A + 'targets.pack')
CAT = json.load(open(A + 'catalog.json'))
BASE = BA['positions'].reshape(-1, 3).astype(np.float64)
NV = len(BASE)

def target(name):
    s, n, sc = TM['targets'][name]
    idx = np.cumsum(TA["idx"][s:s+n].astype(np.int64))
    out = np.zeros((n, 3))
    for ax, (lo, hi) in enumerate([('xlo','xhi'),('ylo','yhi'),('zlo','zhi')]):
        v = (TA[lo][s:s+n].astype(np.int64) | (TA[hi][s:s+n].astype(np.int64) << 8))
        c = np.cumsum(v) & 65535
        c = np.where(c >= 32768, c - 65536, c)
        out[:, ax] = c * sc
    return idx, out

def apply(pos, name, w):
    if w == 0: return
    idx, d = target(name)
    np.add.at(pos, idx, d * w)

def joints(pos):
    J = {}
    for k, vs in BM['joints'].items():
        J[k] = pos[np.array(vs)].mean(0)
    return J

def bone_ht(J, name):
    return J[name + '____head'], J[name + '____tail']

def body(muscle=0.6, weight=0.45, eth=(1, 0, 0), height=0.5):
    """muscle 0..1 (0.5 avg), weight 0..1 (.5 avg); eth = (caucasian, african, asian)"""
    pos = BASE.copy()
    # muscle/weight bilinear over min/avg/max
    def tri(x):
        if x < 0.5: return {'min': 1 - x * 2, 'average': x * 2}
        return {'average': 2 - x * 2, 'max': x * 2 - 1}
    mw = tri(muscle); ww = tri(weight)
    for m, a in mw.items():
        for wv, b in ww.items():
            apply(pos, f'macrodetails/universal-male-young-{m}muscle-{wv}weight', a * b)
            apply(pos, f'macrodetails/proportions/male-young-{m}muscle-{wv}weight-idealproportions', a * b * 0.8)
            if height > 0.5:
                apply(pos, f'macrodetails/height/male-young-{m}muscle-{wv}weight-maxheight', a * b * (height - 0.5) * 2)
            elif height < 0.5:
                apply(pos, f'macrodetails/height/male-young-{m}muscle-{wv}weight-minheight', a * b * (0.5 - height) * 2)
    for n, w in zip(['caucasian', 'african', 'asian'], eth):
        apply(pos, f'macrodetails/{n}-male-young', w)
    return pos

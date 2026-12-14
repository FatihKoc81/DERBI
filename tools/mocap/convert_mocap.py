"""ara3d paketindeki CMU yürüme/koşu hareket verisini (yalnız veri, kod çalıştırılmaz) DERBİ'nin
18 kemikli iskeletine aktarır ve native/scripts/mocap.gd üretir.
Kullanım: python3 -I convert_mocap.py <ara3d/dist/index.js> <çıktı mocap.gd>"""
import re, sys, base64, numpy as np

src = open(sys.argv[1], encoding="utf-8").read()

def block(name):
    m = re.search(r"\b" + name + r":\{duration:([\d.]+),loop:!0,travel:\[([^\]]*)\],frames:(\d+),bones:\[([^\]]*)\],rot:`([^`]*)`,hips:`([^`]*)`,dir:\{([^}]*)\},bias:\{([^}]*)\}", src)
    dur, travel, frames, bones, rot, hips, dirs, bias = m.groups()
    bones = re.findall(r"`(\w+)`", bones)
    def kv(s):
        return {k: np.array([float(x) for x in v.split(",")]) for k, v in re.findall(r"(\w+):\[([^\]]*)\]", s)}
    r = np.frombuffer(base64.b64decode(rot), dtype="<i2").astype(float).reshape(int(frames), len(bones), 4)
    r /= np.linalg.norm(r, axis=2, keepdims=True)
    return dict(dur=float(dur), frames=int(frames), bones=bones, rot=r, dir=kv(dirs), bias={k: v / np.linalg.norm(v) for k, v in kv(bias).items()})

def qmul(a, b):
    x1, y1, z1, w1 = a; x2, y2, z2, w2 = b
    return np.array([w1*x2 + x1*w2 + y1*z2 - z1*y2, w1*y2 - x1*z2 + y1*w2 + z1*x2, w1*z2 + x1*y2 - y1*x2 + z1*w2, w1*w2 - x1*x2 - y1*y2 - z1*z2])

def qinv(q): return np.array([-q[0], -q[1], -q[2], q[3]])

def qrot(q, v): return qmul(qmul(q, np.array([*v, 0.0])), qinv(q))[:3]

def rot_to(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    c = np.cross(a, b); d = float(np.dot(a, b))
    q = np.array([*c, 1.0 + d])
    if q[3] < 1e-6: q = np.array([1.0, 0, 0, 0])
    return q / np.linalg.norm(q)

def yaw_q(a): return np.array([0, np.sin(a / 2), 0, np.cos(a / 2)])

# oyun kemiği: (kaynak kemik, ebeveyn oyun kemiği, oyundaki dinlenme yönü)
DOWN = np.array([0, -1.0, 0])
MAP = [None, ("Hips", 0, None), ("Spine", 1, None), ("Spine2", 2, None), ("Neck", 3, None), ("Head", 4, None),
       ("LeftArm", 3, DOWN), ("LeftForeArm", 6, DOWN), ("LeftHand", 7, DOWN),
       ("RightArm", 3, DOWN), ("RightForeArm", 9, DOWN), ("RightHand", 10, DOWN),
       ("LeftUpLeg", 1, DOWN), ("LeftLeg", 12, DOWN), ("LeftFoot", 13, None),
       ("RightUpLeg", 1, DOWN), ("RightLeg", 15, DOWN), ("RightFoot", 16, None)]

def convert(a):
    bi = {b: i for i, b in enumerate(a["bones"])}
    F = a["frames"]
    # ortalama yön: kalçanın ileri ekseni +Z'ye
    fw = np.mean([qrot(a["rot"][f, bi["Hips"]], [0, 0, 1.0]) for f in range(F)], axis=0)
    fix = yaw_q(-np.arctan2(fw[0], fw[2]))
    out = np.zeros((F, 18, 4)); out[:, :, 3] = 1
    lead = []
    for f in range(F):
        W = [np.array([0, 0, 0, 1.0])] * 18
        for g in range(1, 18):
            sb, par, o = MAP[g]
            q = qmul(fix, a["rot"][f, bi[sb]])
            q = qmul(q, a["bias"].get(sb, np.array([0, 0, 0, 1.0])))
            if o is not None and sb in a["dir"]:
                q = qmul(q, rot_to(o, a["dir"][sb]))
            W[g] = q / np.linalg.norm(q)
            loc = qmul(qinv(W[par]), W[g])
            out[f, g] = loc if loc[3] >= 0 else -loc
        lead.append(qrot(W[12], DOWN)[2] - qrot(W[15], DOWN)[2])
    # süreklilik (komşu karelerde aynı yarıküre)
    for f in range(1, F):
        for g in range(18):
            if np.dot(out[f, g], out[f - 1, g]) < 0: out[f, g] *= -1
    f0 = int(np.argmax(lead))  # sol uyluk en önde → oyunda ph = π/2
    return out, f0

def fmt(arr): return ",".join("%.4f" % x for x in arr.ravel())

anims = {k: block(k) for k in ("walk", "run")}
lines = ["## CMU hareket yakalama verisinden (mocap.cs.cmu.edu; NSF EIA-0196217) yürüme ve koşu döngüleri.",
         "## tools/mocap/convert_mocap.py üretir; elle düzenleme.",
         "extends RefCounted", ""]
for k, a in anims.items():
    q, f0 = convert(a)
    n = a["frames"] - 1  # son kare ilkinin tekrarı
    lines += ["const %s_FRAMES := %d" % (k.upper(), n), "const %s_LEAD := %d" % (k.upper(), f0),
              "const %s := [%s]" % (k.upper(), fmt(q[:n])), ""]
    print(k, a["frames"], "lead frame", f0, "dur", a["dur"])
lines += ['''## ph: oyunun adım evresi (sol uyluk ph = π/2'de önde). out: 18 yerel dönüş.
static func sample(run: bool, ph: float, out: Array) -> void:
	var data: Array = RUN if run else WALK
	var n: int = RUN_FRAMES if run else WALK_FRAMES
	var lead: int = RUN_LEAD if run else WALK_LEAD
	var x := fposmod((ph - PI * 0.5) / TAU * n + lead, n)
	var i0 := int(x) % n
	var i1 := (i0 + 1) % n
	var f := x - floorf(x)
	for b in 18:
		var o0 := (i0 * 18 + b) * 4
		var o1 := (i1 * 18 + b) * 4
		var q0 := Quaternion(data[o0], data[o0 + 1], data[o0 + 2], data[o0 + 3])
		var q1 := Quaternion(data[o1], data[o1 + 1], data[o1 + 2], data[o1 + 3])
		out[b] = q0.slerp(q1, f)
''']
open(sys.argv[2], "w", encoding="utf-8").write("\n".join(lines))

"""3.31: maç sesleri (tribün döngüleri, gol uğultusu, vuruşlar, düdük). Tamamı sentez; hazır kayıt kullanılmaz.
Eskiden tribün uğultusu oyunda örnek örnek GDScript ile üretiliyordu (saniyede 22050 adım): telefonda her karede işlemci yükü
ve takılmadan sonra daha büyük takılma. python3 tools/audio/make_sfx.py native/assets/audio"""
import sys, wave, numpy as np
OUT = sys.argv[1]; SR = 22050; rng = np.random.default_rng(11)
def save(n, x, peak=.85):
    x = x / np.abs(x).max() * peak
    with wave.open(f'{OUT}/{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def band(n, lo, hi, tilt=0.0):
    f = np.fft.rfftfreq(n, 1 / SR); m = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4) * np.maximum(f, 40) ** tilt
    x = np.fft.irfft(np.fft.rfft(rng.normal(size=n)) * m, n); return x / x.std()
def slow(n, sec, lo=.3, hi=1.0):
    f = np.fft.rfftfreq(n, 1 / SR); x = np.fft.irfft(np.fft.rfft(rng.normal(size=n)) * np.exp(-(f * sec) ** 2), n); x = (x - x.min()) / (x.max() - x.min()); return lo + (hi - lo) * x
VOW = {'a': (750, 1250, 2500), 'o': (480, 860, 2400), 'e': (520, 1750, 2500), 'u': (340, 760, 2300)}
def voice(dur, f0, vow, glide=0.0, vib=.012):
    n = int(dur * SR); t = np.arange(n) / SR; f = f0 * (1 + glide * (t / dur - .5)) * (1 + vib * np.sin(2 * np.pi * rng.uniform(4, 6.5) * t + rng.uniform(0, 6))); ph = 2 * np.pi * np.cumsum(f) / SR; x = np.zeros(n)
    F = [v * rng.uniform(.92, 1.08) for v in VOW[vow]]
    for h in range(1, int(4200 / f0) + 1):
        fr = h * f0; a = sum(g / (1 + ((fr - c) / b) ** 2) for c, g, b in zip(F, (1, .55, .25), (90, 120, 170))); x += a / h ** .35 * np.sin(h * ph + rng.uniform(0, 6))
    return x
def env(n, a, r):
    e = np.ones(n); a = max(1, int(a * SR)); r = max(1, int(r * SR)); e[:a] = np.linspace(0, 1, a) ** 1.5; e[-r:] *= np.linspace(1, 0, r) ** 1.3; return e
def scatter(L, count, dur, pitch, vows, a=.15, r=.3, glide=.1):
    n = int(L * SR); o = np.zeros(n)
    for _ in range(count):
        d = rng.uniform(*dur); v = voice(d, rng.uniform(*pitch), rng.choice(list(vows)), rng.uniform(-glide, glide)); v *= env(len(v), a * d, r * d) * rng.uniform(.25, 1) ** 1.5; i = rng.integers(0, n); idx = (i + np.arange(len(v))) % n; o[idx] += v
    return o / o.std()
def loop_calm(L=11.0):
    n = int(L * SR); x = .9 * band(n, 180, 900) * slow(n, 1.2, .65) + .4 * band(n, 700, 2600) * slow(n, .6, .3) + .9 * scatter(L, 420, (.18, .7), (105, 260), 'aoeu'); return x
def loop_roar(L=9.0):
    n = int(L * SR); x = 1.0 * band(n, 350, 1700) * slow(n, .7, .75) + .55 * band(n, 1400, 4200) * slow(n, .4, .5) + 1.1 * scatter(L, 520, (.6, 1.8), (170, 430), 'aaoe', .2, .4, .16); return x
def loop_chant(L=8.0):
    # özgün kısa tezahürat: 120 bpm, 16 vuruş; davul + alkış + "o-o-o"
    n = int(L * SR); o = np.zeros(n); beat = .5; mel = [(0, 2, 0), (2, 1, 0), (3, 1, 3), (4, 2, 5), (6, 2, 3), (8, 2, 0), (10, 1, 0), (11, 1, 3), (12, 3, -2)]
    for b, d, s in mel:
        for _ in range(26):
            v = voice(d * beat * .92, 196 * 2 ** (s / 12) * rng.choice([.5, 1, 1, 2]) * rng.normal(1, .012), rng.choice(['o', 'o', 'a'])); v *= env(len(v), .06, .12); i = int((b * beat + rng.uniform(0, .05)) * SR); o[(i + np.arange(len(v))) % n] += v * rng.uniform(.4, 1)
    o /= o.std()
    for b in (0, 2, 3, 4, 6, 8, 10, 11, 12, 13, 14):
        t = np.arange(int(.3 * SR)) / SR; k = np.sin(2 * np.pi * (62 * t + 28 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 14) * 5; o[(int(b * beat * SR) + np.arange(len(k))) % n] += k
    for b in (1, 3, 5, 7, 9, 11, 12.5, 13, 13.5):
        for _ in range(40): m = 260; k = rng.normal(size=m) * np.exp(-np.arange(m) / 45) * rng.uniform(.2, .7); o[(int((b * beat + rng.normal(0, .014)) * SR) + np.arange(m)) % n] += k
    return .8 * o + .35 * band(n, 300, 1400) * slow(n, 1, .7)
def goal(L=5.5):
    n = int(L * SR); t = np.arange(n) / SR; e = np.minimum(1, (t / .28) ** 1.4) * np.where(t < 3, 1, np.exp(-(t - 3) * .9)); x = scatter(L, 700, (1.2, 2.6), (190, 480), 'ooa', .12, .5, .22) * 1.2 + band(n, 400, 1900) + .6 * band(n, 1500, 4800); return x * e * env(n, .02, .6)
def ooh(L=2.0):
    n = int(L * SR); o = np.zeros(n)
    for _ in range(260):
        d = rng.uniform(1.0, 1.6); v = voice(d, rng.uniform(150, 360), rng.choice(['o', 'u', 'o']), -rng.uniform(.25, .5)); v *= env(len(v), .16, .7); i = int(rng.uniform(0, .22) * SR); m = min(len(v), n - i); o[i:i + m] += v[:m] * rng.uniform(.3, 1)
    return o / o.std() + .45 * band(n, 300, 1200) * env(n, .2, 1.2)
def kick(L, f, body, slap):
    t = np.arange(int(L * SR)) / SR; return (np.sin(2 * np.pi * (f * t + f * .9 * (1 - np.exp(-t * 45)) / 45)) * np.exp(-t * 30) * body + band(len(t), 900, 5200) * np.exp(-t * 95) * slap + band(len(t), 180, 700) * np.exp(-t * 38) * .3 * body)
def whistle(L, trill=30):
    t = np.arange(int(L * SR)) / SR; x = np.sin(2 * np.pi * 2870 * t + 5.5 * np.sin(2 * np.pi * trill * t)) + .5 * np.sin(2 * np.pi * 3120 * t + 4 * np.sin(2 * np.pi * trill * t + 1)) + .16 * band(len(t), 2200, 5200); return x * (.72 + .28 * np.sin(2 * np.pi * trill * t)) * env(len(t), .015, .05)
save('crowd_calm', loop_calm()); save('crowd_roar', loop_roar()); save('crowd_chant', loop_chant()); save('goal', goal()); save('ooh', ooh())
save('kick', kick(.2, 78, 1, .5)); save('kick2', kick(.24, 64, 1.2, .75)); save('soft', kick(.12, 118, .6, .22), .6); save('bounce', kick(.13, 92, .8, .12), .6)
save('whistle', whistle(.42)); w = np.concatenate([whistle(.3), np.zeros(int(.1 * SR)), whistle(.3), np.zeros(int(.1 * SR)), whistle(.85)]); save('whistle_long', w)
t = np.arange(int(.7 * SR)) / SR; save('post', sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in ((1180, .5, 8), (2260, .3, 11), (3390, .2, 15), (640, .3, 14))) + band(len(t), 800, 4000) * np.exp(-t * 80) * .4)
t = np.arange(int(.42 * SR)) / SR; save('net', band(len(t), 1200, 5200) * np.exp(-t * 11) * (1 - np.exp(-t * 60)) * (.7 + .3 * np.sin(2 * np.pi * 26 * t)), .6)

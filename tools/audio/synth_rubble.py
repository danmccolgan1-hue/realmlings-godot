"""Falling stones in the manner of two recordings Daniel chose (their loudness, tone and timing measured; no sample used, no credit).
Dry clacks: separate sharp hits, about 16 a second, strongest at 1-4 kHz. Rockslide: many small hits on a rumble below 120 Hz.
python3 synth_rubble.py <folder>"""
import sys, subprocess
import numpy as np
from scipy.signal import butter, sosfilt
SR = 44100
r = np.random.default_rng(0)
def T(s): return np.arange(int(s * SR)) / SR
def flt(x, k, f): return sosfilt(butter(2, f, k, fs=SR, output='sos'), x)
def unit(x): return x / np.abs(x).max()
def add(y, at, x, g):
    i = int(at * SR); m = min(len(x), len(y) - i)
    if i >= 0 and m > 0: y[i:i + m] += x[:m] * g
def contact(size):
    """One touch of stone on stone: a burst of noise, and a few quickly dying ringings at no musical distance. size 0 (chip) to 1 (block)."""
    s = .03 + .10 * size; t = T(s); f = 3400 * (1 - size) + 1050 * size; f *= r.uniform(.75, 1.35)
    n = r.standard_normal(len(t))
    y = unit(flt(n, 'band', [f * .55, f * 1.7])) * np.exp(-t / (.0035 + .008 * size)) + .5 * unit(flt(n, 'high', 3500)) * np.exp(-t / .0022)
    for q in range(5):
        g = f * r.uniform(.6, 2.6)
        y += .2 * r.uniform(.3, 1) * np.sin(2 * np.pi * g * t + r.uniform(0, 6.28)) * np.exp(-t / (.004 + .007 * size) * r.uniform(.8, 1.6))
    if size > .55:
        y += (size - .45) * 1.1 * unit(flt(n, 'low', 240)) * np.exp(-t / .028)
    return unit(y) * np.minimum(1, t / .0003)
def stone(y, at, size, g):
    """A stone lands and rattles on: 1 to 4 touches, closer and softer."""
    gap = r.uniform(.022, .06) * (.6 + size)
    for k in range(int(r.integers(1, 5))):
        add(y, at, contact(size * r.uniform(.75, 1.05)), g * .55 ** k * r.uniform(.7, 1.1)); at += gap * .72 ** k
def fall(s, rate, swell, size, spread=9):
    """Stones over s seconds, their number following swell(0..1); mostly small ones, sizes from size=(lo, hi)."""
    y = np.zeros(int((s + .5) * SR)); at = 0.0
    while at < s:
        w = swell(at / s)
        z = size[0] + (size[1] - size[0]) * r.uniform() ** 2.2
        stone(y, at, z, 10 ** (-r.exponential(spread) / 20) * (.35 + .65 * z) * (.3 + .7 * w))
        k = rate * max(.22, w); at += min(r.exponential(1 / k), 2.2 / k)
    return unit(y) + grit(s, swell)[:len(y)]
def grit(s, swell, g=.05):
    """The fine bed between the stones: hundreds of tiny grains, and dust."""
    n = int((s + .5) * SR); y = np.zeros(n); t = np.arange(n) / SR
    w = np.array([max(.12, swell(min(1, x / s))) for x in np.linspace(0, s + .5, 200)]); W = np.interp(t, np.linspace(0, s + .5, 200), w) * np.clip((s + .4 - t) / .4, 0, 1)
    k = r.integers(0, n, int(230 * s)); y[k] = r.standard_normal(len(k)) * r.uniform(.1, 1, len(k)) ** 2
    y = unit(flt(y, 'band', [1200, 7000])); d = unit(flt(r.standard_normal(n), 'band', [700, 5000]))
    return (y * 3 + d * .7) * W * g
def rumble(s, swell, f=95):
    t = T(s + .5); w = np.array([swell(min(1, x / s)) for x in t]); lump = np.interp(t, np.arange(0, s + .6, .045), r.uniform(.25, 1, len(np.arange(0, s + .6, .045))))
    return unit(flt(flt(r.standard_normal(len(t)), 'low', f), 'high', 28) * w * lump)
def slope(a, b=1.6): return lambda x: .35 + .65 * (x / a) if x < a else max(0, 1 - (x - a) / (1 - a)) ** b
def dull(y, f): return flt(y, 'low', f)
def dry(s, rate, size, end=0):
    y = fall(s, rate, lambda x: 1 - .55 * x, size, 8)
    if end: stone(y, s * .82, .9, 1.0); stone(y, s * .86, .7, .7)
    return y
def slide(s, rate, size, low, a=.25):
    w = slope(a); y = unit(fall(s, rate, w, size, 8)); return y + low * rumble(s, w)[:len(y)]
def burst(s, low):
    y = np.zeros(int((s + .5) * SR)); stone(y, 0, 1, 1); stone(y, .03, .8, .7); stone(y, .07, .6, .6)
    w = lambda x: (1 - x) ** 1.7; return unit(y) + .75 * unit(fall(s, 42, w, (.1, .8))) + low * rumble(s, w)
C = {
 "9 dry clacks": lambda: dry(1.5, 9, (.05, .95), 1),
 "10 dry clacks short": lambda: dry(.75, 11, (.1, .9)),
 "11 rockslide": lambda: slide(2.0, 40, (0, .85), .6),
 "12 rockslide short": lambda: slide(1.1, 42, (.05, .9), .5, .18),
 "13 break and tumble": lambda: burst(1.4, .55),
 "14 break and tumble softer": lambda: dull(burst(1.3, .6), 2600),
}
for i, (n, f) in enumerate(C.items()):
    for take in range(3):
        r = np.random.default_rng(1000 * i + take + 5)
        y = flt(unit(f()), 'high', 30); e = int(.3 * SR); y[-e:] *= np.linspace(1, 0, e) ** 1.5
        y = np.tanh(unit(y) * 2.0); y = y * min(.095 / np.sqrt(np.mean(y ** 2)), .85 / np.abs(y).max())
        assert np.isfinite(y).all()
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-i', '-', '-b:a', '192k', f'{sys.argv[1]}/wall {n} {"abc"[take]}.mp3'], input=y.astype(np.float32).tobytes(), check=True)
if len(sys.argv) > 2 and sys.argv[2] == "game":   # the 18 takes as the game's bat_wall_1..18.mp3, all equally loud
    import os, re
    k = 0
    for n in C:
        for take in "abc":
            k += 1; src = f'{sys.argv[1]}/wall {n} {take}.mp3'
            q = lambda f: float(re.findall(r'I:\s+(-[\d.]+) LUFS', subprocess.run(['ffmpeg', '-hide_banner', '-i', f, '-af', 'apad=pad_dur=1,ebur128', '-f', 'null', '-'], capture_output=True, text=True).stderr)[-1])
            pk = float(re.findall(r'max_volume: (-?[\d.]+)', subprocess.run(['ffmpeg', '-hide_banner', '-i', src, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr)[0])
            g = min(-22.0 - q(src), -1.0 - pk); out = f'{sys.argv[1]}/bat_wall_{k}.mp3'
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-map_metadata', '-1', '-af', f'volume={g}dB', '-b:a', '128k', out], check=True)
            print(k, n, take, 'gain %.1f' % g, 'LUFS', q(out))

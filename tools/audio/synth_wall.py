"""0.47.17: a wall being torn down, made from nothing but shaped noise: one dull stone thud and a little rubble.
python3 synth_wall.py <out.mp3>"""
import sys, subprocess
import numpy as np
from scipy.signal import butter, sosfilt
SR = 44100
r = np.random.default_rng(17)
n = int(1.1 * SR); t = np.arange(n) / SR
lp = lambda x, f: sosfilt(butter(2, f, 'low', fs=SR, output='sos'), x)
bp = lambda x, a, b: sosfilt(butter(2, [a, b], 'band', fs=SR, output='sos'), x)
thud = np.sin(2 * np.pi * np.cumsum(62 + 46 * np.exp(-t * 26)) / SR) * np.exp(-t * 11)
body = lp(r.standard_normal(n), 420) * np.exp(-t * 17) * 3.0
rub = np.zeros(n)
for k in range(16):   # pebbles, fewer and softer as they settle
    at = 0.07 + 0.62 * (k / 16) ** 1.3 + r.uniform(0, .03); i = int(at * SR); m = int(r.uniform(.02, .05) * SR); f = r.uniform(380, 1100)
    rub[i:i + m] += bp(r.standard_normal(m), f, f * 1.7) * np.exp(-np.arange(m) / SR * 95) * (1 - k / 18) * .55
y = thud * .9 + body * .5 + lp(rub, 1700); y *= np.minimum(1, t / .004) * np.minimum(1, (1.1 - t) / .2)
y = np.tanh(y / np.abs(y).max() * 1.3); y = y / np.abs(y).max() * .85
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-i', '-', '-b:a', '128k', sys.argv[1]], input=y.astype(np.float32).tobytes(), check=True)

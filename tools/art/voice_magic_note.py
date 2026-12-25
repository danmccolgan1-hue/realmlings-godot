# 0.44.10: a faint magical note under the magic users' voice lines (Daniel's picks):
# Mage a soft sparkle swell, Warlock a bubbling swamp brew, Druid one airy flute note. Run after cut_voice_lines.py.
import subprocess, numpy as np, glob, os, wave
from scipy.signal import butter, lfilter
OUT = "/home/claude/realmlings-godot/assets/audio/voice_lines"
SR = 44100
LEVEL = 0.055   # "barely there": about a quarter of 0.44.9's
def bp(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], 'band'); return lfilter(b, a, x)
def lp(x, hi):
    b, a = butter(2, hi / (SR / 2)); return lfilter(b, a, x)
def swell(t, L):   # in and out over the clip
    return np.sin(np.pi * np.clip(t / L, 0, 1)) ** 1.5
def sparkle(L, rng):
    n = int(L * SR); t = np.arange(n) / SR; out = np.zeros(n)
    for _ in range(int(L * 38)):   # many tiny high glints
        at = rng.uniform(0, L - 0.05); f = rng.uniform(2200, 6500); d = rng.uniform(0.04, 0.16)
        k = int(d * SR); tt = np.arange(k) / SR; s = int(at * SR); e = min(n, s + k)
        out[s:e] += (np.sin(2 * np.pi * f * tt) * np.exp(-tt * 5 / d) * rng.uniform(0.3, 1.0))[:e - s]
    out += bp(rng.standard_normal(n), 5000, 11000) * 0.25   # a breath of air
    return out * swell(t, L)
def brew(L, rng):
    n = int(L * SR); t = np.arange(n) / SR; out = np.zeros(n)
    for _ in range(int(L * 14)):   # bubbles: short rising blips, low and wet
        at = rng.uniform(0, L - 0.08); f0 = rng.uniform(140, 380); d = rng.uniform(0.03, 0.08)
        k = int(d * SR); tt = np.arange(k) / SR; f = f0 * (1 + 2.2 * tt / d)
        ph = 2 * np.pi * np.cumsum(f) / SR; s = int(at * SR); e = min(n, s + k)
        out[s:e] += (np.sin(ph) * np.sin(np.pi * tt / d) * rng.uniform(0.4, 1.0))[:e - s]
    out += 0.35 * np.sin(2 * np.pi * 65 * t) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.9 * t))   # the pot's low murmur
    out += lp(rng.standard_normal(n), 400) * 0.6
    return out * swell(t, L)
def flute(L, rng):
    n = int(L * SR); t = np.arange(n) / SR
    f = 587.3 * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t / 0.4))   # D, a soft vibrato
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)
    breath = bp(rng.standard_normal(n), 450, 1800) * 0.35
    env = np.minimum(1, t / 0.18) * np.minimum(1, np.maximum(0, (L - t) / 0.35))
    return (tone + breath) * env
KINDS = {"mage": sparkle, "warlock": brew, "druid": flute}
def load(f):
    raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', f, '-ac', '1', '-ar', str(SR), '-f', 's16le', '-'], capture_output=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768
for set_name, make in KINDS.items():
    for i, f in enumerate(sorted(glob.glob(f"{OUT}/{set_name}_*_*.mp3"))):
        v = load(f)
        L = len(v) / SR + 0.25
        nt = make(L, np.random.default_rng(i + 1)); nt /= np.abs(nt).max()
        mix = np.zeros(len(nt)); mix[:len(v)] += v; mix += nt * LEVEL * np.abs(v).max()
        mix[-int(0.12 * SR):] *= np.linspace(1, 0, int(0.12 * SR))
        mix *= min(1.0, 0.89 / np.abs(mix).max())
        tmp = "/tmp/vo_m.wav"
        w = wave.open(tmp, 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype(np.int16).tobytes()); w.close()
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp, '-codec:a', 'libmp3lame', '-b:a', '128k', f], check=True)

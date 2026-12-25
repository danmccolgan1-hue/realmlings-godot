# 0.44.9: a magical note under the magic users' voice lines (Mage bright, Warlock low and dark, Druid airy)
import subprocess, numpy as np, glob, os, wave
OUT = "/home/claude/realmlings-godot/assets/audio/voice_lines"
SR = 44100
KEYS = {"mage": [880.0, 1318.5, 1760.0, 2637.0], "warlock": [220.0, 261.6, 329.6, 415.3], "druid": [659.3, 987.8, 1318.5, 1975.5]}
def bell(f, dur, rng):
    t = np.arange(int(dur * SR)) / SR
    s = np.zeros_like(t)
    for h, a in [(1, 1.0), (2.01, 0.35), (3.0, 0.15), (4.2, 0.08)]:
        s += a * np.sin(2 * np.pi * f * h * t + rng.uniform(0, 6.28))
    return s * np.exp(-t * 2.6) * np.minimum(1, t / 0.01)
def note(set_name, length, seed):
    rng = np.random.default_rng(seed)
    L = int((length + 0.6) * SR); out = np.zeros(L)
    fs = KEYS[set_name]
    for i, f in enumerate(fs):   # a rising sparkle of four notes
        at = int((0.02 + i * 0.07) * SR); b = bell(f * rng.uniform(0.995, 1.005), 1.4, rng)
        e = min(L, at + len(b)); out[at:e] += b[:e - at] * (0.9 - i * 0.12)
    t = np.arange(L) / SR   # a soft shimmer under the voice
    out += 0.25 * np.sin(2 * np.pi * fs[0] * 2 * t) * np.sin(2 * np.pi * 5.5 * t) * np.exp(-t * 1.6)
    for d, g in [(0.11, 0.35), (0.23, 0.2), (0.37, 0.1)]:   # a little hall
        k = int(d * SR); out[k:] += out[:-k] * g
    return out / np.abs(out).max()
def load(f):
    raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', f, '-ac', '1', '-ar', str(SR), '-f', 's16le', '-'], capture_output=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768
for set_name in KEYS:
    for i, f in enumerate(sorted(glob.glob(f"{OUT}/{set_name}_*_*.mp3"))):
        v = load(f)
        n = note(set_name, len(v) / SR, i)
        mix = np.zeros(max(len(v), len(n))); mix[:len(v)] += v; mix[:len(n)] += n * 0.22 * np.abs(v).max()
        mix[-int(0.15 * SR):] *= np.linspace(1, 0, int(0.15 * SR))
        mix *= min(1.0, 0.89 / np.abs(mix).max())
        tmp = "/tmp/vo/m.wav"
        w = wave.open(tmp, 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype(np.int16).tobytes()); w.close()
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp, '-codec:a', 'libmp3lame', '-b:a', '128k', f], check=True)
        print(os.path.basename(f))

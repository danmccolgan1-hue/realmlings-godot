# Reads an Audacity .aup3 project (SQLite) straight to a .wav: each wavetrack's sample blocks in the order the
# project lists them (float32, 44.1 kHz), one channel per track. Clip offsets and trims are not applied.
# usage: python3 aup3_to_wav.py in.aup3 out.wav
import sqlite3, sys, re, struct, wave
import numpy as np
src, dst = sys.argv[1], sys.argv[2]
c = sqlite3.connect(f"file:{src}?mode=ro", uri=True)
blk = {i: np.frombuffer(b, "<f4") for i, b in c.execute("select blockid, samples from sampleblocks")}
doc = c.execute("select doc from project").fetchone()[0]
chans = []
for t in doc.split(b"\x01\x18\x00")[1:]:
    ids = [struct.unpack("<q", m.group(1))[0] for m in re.finditer(rb"\x075\x00(.{8})", t, re.S)]
    chans.append(np.concatenate([blk[i] for i in ids]))
n = min(len(x) for x in chans)
x = np.stack([x[:n] for x in chans], 1)
w = wave.open(dst, "wb"); w.setnchannels(x.shape[1]); w.setsampwidth(2); w.setframerate(44100)
w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()); w.close()

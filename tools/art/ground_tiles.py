# Ground textures: made seamless (four half-shifted copies blended toward the edges, then snapped back to the
# texture's own colours, so it stays pixel art) and saved for the game.
import glob, re, json
import numpy as np
from PIL import Image
B = '/home/claude/fx_in/b1'; G = '/home/claude/realmlings-godot/assets/art/ground/common'
F = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(B + '/*.png')}
T = {'grassland': 12, 'forest': 11, 'desert': 10, 'swamp': 13, 'mountain': 5, 'shallows': 6, 'sea': 7, 'road': 8}
def seamless(a):
    h, w, _ = a.shape
    wx = 1 - np.abs(np.arange(w) - (w - 1) / 2) / ((w - 1) / 2)      # 1 in the middle, 0 at the edges
    wy = 1 - np.abs(np.arange(h) - (h - 1) / 2) / ((h - 1) / 2)
    wx = np.clip(wx * 1.6, 0, 1)[None, :, None]; wy = np.clip(wy * 1.6, 0, 1)[:, None, None]
    rx = np.roll(a, w // 2, 1); ry = np.roll(a, h // 2, 0); rxy = np.roll(rx, h // 2, 0)
    return a * wx * wy + rx * (1 - wx) * wy + ry * wx * (1 - wy) + rxy * (1 - wx) * (1 - wy)
def snap(b, pal):
    d = ((b[:, :, None, :] - pal[None, None, :, :]) ** 2).sum(-1)
    return pal[d.argmin(-1)]
man = {"note": "Ground textures (pixel art, seamless): tile_px world units per texture pixel.", "images": {}}
for name, n in T.items():
    a = np.array(Image.open(F[n]).convert('RGB')).astype(float)
    pal = np.unique(a.reshape(-1, 3), axis=0)
    seam = (np.abs(a[:, 0] - a[:, -1]).mean() + np.abs(a[0] - a[-1]).mean()) / 2
    inner = np.abs(a[:, 1:] - a[:, :-1]).mean()
    out = snap(seamless(a), pal) if seam > inner * 1.15 else a
    Image.fromarray(out.astype(np.uint8)).save(f'{G}/{name}.png')
    man['images'][name + '.png'] = {'w': 64, 'h': 64, 'ax': 0, 'ay': 0, 'scale': 0.5, 'pixel': True, 'fixed': bool(seam > inner * 1.15)}
    print(name, round(seam, 1), round(inner, 1), 'fixed' if seam > inner * 1.15 else '')
json.dump(man, open(f'{G}/manifest.json', 'w'), indent=2)

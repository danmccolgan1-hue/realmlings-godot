# Prepare the last batch for the game: walls, ground, marks, effects, Death Mountain.
import glob, re, json, sys
import numpy as np
from PIL import Image, ImageDraw
B = '/home/claude/last_in/b1'; A = '/home/claude/realmlings-godot/assets/art'
F = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(B + '/*.png')}
def img(n): return Image.open(F[n]).convert('RGBA')
def crop(im):
    return im.crop(im.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox())
def up(im, k): return im.resize((im.width * k, im.height * k), Image.NEAREST)
def white_clear(im, thr=235):
    a = np.array(im); m = (a[:, :, :3] >= thr).all(-1); a[m, 3] = 0; return Image.fromarray(a)
def save_man(d, m): json.dump(m, open(f'{A}/{d}/manifest.json', 'w'), indent=2)
import os

# ---- walls: pieces repeated along borders (front: level borders; diag: slanted, mirrored for the other slant) ----
d = 'walls/common'; os.makedirs(f'{A}/{d}', exist_ok=True); man = {"note": "Wall pieces (pixel art): ay = the foot of the piece.", "images": {}}
def wall(name, im, world_w):
    im = crop(im); k = 4
    man['images'][name + '.png'] = {'w': im.width * k, 'h': im.height * k, 'ax': im.width * k / 2, 'ay': (im.height - 1) * k,
                                    'scale': round(im.width * k / world_w, 4), 'pixel': True}
    up(im, k).save(f'{A}/{d}/{name}.png')
spk = img(40); px = spk.load()
for y in range(spk.height):
    for x in range(spk.width):
        r, g, b, a = px[x, y]
        if a > 40 and b > r + 40 and b > g + 20: px[x, y] = (0, 0, 0, 0)        # the stray blue pixels
stone_d = img(52)
cr = crop(img(43)).copy(); dr = ImageDraw.Draw(cr)                                  # cracked: a merlon knocked off and a crack
bb = cr.getchannel('A').getbbox(); w, h = cr.size
for y in range(0, 5):
    for x in range(w // 2, w):
        cr.putpixel((x, y), (0, 0, 0, 0))
pts = [(w * 0.55, 5), (w * 0.48, 9), (w * 0.58, 13), (w * 0.5, 18)]
dr.line(pts, fill=(29, 26, 34, 255), width=1)
for name, im, ww in (('stone_front', img(43), 22), ('stone_diag', stone_d, 22), ('stone_cracked', cr, 22), ('tower', img(51), 22),
                     ('pal_front', img(45), 18), ('pal_diag', img(48), 18), ('spiked_front', spk, 22), ('spiked_diag', img(50), 22),
                     ('gate_stone_front', img(44), 50), ('gate_stone_diag', img(49), 50), ('gate_wood', img(47), 42), ('rubble', img(46), 22)):
    wall(name, im, ww)
save_man(d, man)

# ---- ground: forest (the calmer one), river, beach, paved road, lava ----
sys.path.insert(0, '/home/claude/realmlings-godot/tools/art')
src = open('/home/claude/realmlings-godot/tools/art/ground_tiles.py').read()
exec(src[src.index('def seamless'):src.index('man = {')])          # seamless(), snap()
d = 'ground/common'; man = json.load(open(f'{A}/{d}/manifest.json'))
def unframe(im):
    a = np.array(im.convert('RGB')).astype(int); wh = (a >= 240).all(-1)
    t = 0
    while wh[t].mean() > 0.5: t += 1
    b = a.shape[0]
    while wh[b - 1].mean() > 0.5: b -= 1
    l = 0
    while wh[:, l].mean() > 0.5: l += 1
    r = a.shape[1]
    while wh[:, r - 1].mean() > 0.5: r -= 1
    return a[t:b, l:r].astype(float)
for name, n in (('forest', 5), ('river', 36), ('beach', 37), ('road_paved', 38), ('lava', 39)):
    a = unframe(img(n)) if n in (36, 37, 38) else np.array(img(n).convert('RGB')).astype(float)
    pal = np.unique(a.reshape(-1, 3), axis=0)
    out = snap(seamless(a), pal)
    Image.fromarray(out.astype(np.uint8)).save(f'{A}/{d}/{name}.png')
    man['images'][name + '.png'] = {'w': out.shape[1], 'h': out.shape[0], 'ax': 0, 'ay': 0, 'scale': 0.5, 'pixel': True}
json.dump(man, open(f'{A}/{d}/manifest.json', 'w'), indent=2)

# ---- marks ----
d = 'marks/common'; os.makedirs(f'{A}/{d}', exist_ok=True); man = {"note": "Map markers (pixel art).", "images": {}}
hat = img(21); a = np.array(hat); dark = (a[:, :, :3].sum(-1) < 300); a[dark, 3] = 0; a[~dark, :3] = 255; hat = Image.fromarray(a)
for name, im, world in (('battle', crop(img(29)), 34), ('ring_small', crop(img(26)), 0), ('ring_big', crop(img(23)), 0), ('lair', crop(img(22)), 26),
                        ('banner', crop(img(28)), 0), ('hatch', hat, 0), ('plaque', crop(img(25)), 0)):
    k = 1 if name == 'hatch' else 4
    man['images'][name + '.png'] = {'w': im.width * k, 'h': im.height * k, 'ax': im.width * k / 2, 'ay': im.height * k / 2,
                                    'scale': round(max(im.size) * k / world, 4) if world else k, 'pixel': True}
    up(im, k).save(f'{A}/{d}/{name}.png')
save_man(d, man)

# ---- effects (added to the batch-9 strips) ----
d = 'fx/common'; man = json.load(open(f'{A}/{d}/manifest.json'))
def strip(name, im, frames, world, fps=10):
    fw, fh = im.width // frames, im.height; k = 4
    up(im, k).save(f'{A}/{d}/{name}.png')
    man['images'][name + '.png'] = {'w': im.width * k, 'h': im.height * k, 'ax': fw * k / 2, 'ay': fh * k / 2,
        'scale': round(max(fw, fh) * k / world, 4), 'frames': frames, 'fw': fw * k, 'fh': fh * k, 'fps': fps, 'pixel': True}
strip('cast_circle', img(17), 4, 60)
strip('shockwave', img(16), 6, 120)
strip('quake_crack', img(18), 1, 200)
strip('stasis', img(14), 4, 90)
strip('mend', img(15), 4, 14)
strip('flame_wall', img(13), 6, 34)
strip('falling_star', img(9), 6, 80)
strip('time_warp', img(11), 6, 120)
strip('ripple', white_clear(img(34)), 4, 18)
gl = white_clear(img(33))
strip('glint', gl.crop((0, 0, 32, gl.height)), 4, 8)
strip('firefly', gl.crop((32, 0, 64, gl.height)), 4, 8)
json.dump(man, open(f'{A}/{d}/manifest.json', 'w'), indent=2)

# ---- Death Mountain ----
d = 'landmarks/common'; man = json.load(open(f'{A}/{d}/manifest.json'))
for name, n, world in (('death_mountain', 20, 330), ('death_peak', 19, 120)):
    im = crop(img(n)); k = 3
    up(im, k).save(f'{A}/{d}/{name}.png')
    man['images'][name + '.png'] = {'w': im.width * k, 'h': im.height * k, 'ax': im.width * k / 2, 'ay': (im.height - 6) * k,
                                    'scale': round(im.width * k / world, 4), 'pixel': True}
json.dump(man, open(f'{A}/{d}/manifest.json', 'w'), indent=2)
print('ok')

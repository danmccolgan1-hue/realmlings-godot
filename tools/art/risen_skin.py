# 0.44.2: the Risen Dead's skin: Realmlings green, Swamplings blackish brown ("rz_" copies of the body / hand sheets)
import sys, glob, os, colorsys
from PIL import Image
GREEN = lambda v: colorsys.hsv_to_rgb(0.21, 0.6, v * 0.42)   # a dark green, almost brown (Daniel)
BROWN = lambda v: colorsys.hsv_to_rgb(0.07, 0.45, v * 0.42)
def is_realm_skin(h, s, v): return 0.015 <= h <= 0.08 and 0.25 <= s <= 0.72 and v >= 0.80
def is_swamp_skin(h, s, v): return 0.13 <= h <= 0.21 and 0.3 <= s <= 0.65 and 0.2 <= v <= 0.62
def rec(src, test, to):
    im = Image.open(src).convert('RGBA'); px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            h, s, v = colorsys.rgb_to_hsv(r/255, g/255, b/255)
            if test((r, g, b), h, s, v):
                c = to(v)
                px[x, y] = (int(c[0]*255), int(c[1]*255), int(c[2]*255), a)
    return im
def palette(f):   # an Ogre's skin: the colors of its hand, less the ink
    im = Image.open(f).convert('RGBA')
    return {p[:3] for p in im.getdata() if p[3] > 0 and max(p[:3]) > 40}
root = sys.argv[1]
def save(f, im):
    out = os.path.join(os.path.dirname(f), 'rz_' + os.path.basename(f)); im.save(out); print(out)
for unit in ['realm_soldier', 'rider']:
    for f in sorted(glob.glob(f'{root}/{unit}/body_*.png') + glob.glob(f'{root}/{unit}/hand_*.png')):
        save(f, rec(f, lambda c, h, s, v: is_realm_skin(h, s, v), GREEN))
for f in sorted(glob.glob(f'{root}/swamp_soldier/body_*.png')):
    save(f, rec(f, lambda c, h, s, v: is_swamp_skin(h, s, v), BROWN))
for skin in ['ogre', 'bloodknuckle', 'leviathan']:
    pal = palette(f'{root}/ogre/hand_{skin}_right.png') | palette(f'{root}/ogre/hand_{skin}_left_open.png')
    for f in sorted(glob.glob(f'{root}/ogre/body_{skin}_*.png') + glob.glob(f'{root}/ogre/hand_{skin}_*.png')):
        save(f, rec(f, lambda c, h, s, v: c in pal, BROWN))

# Daniel: a risen Rider's horse is forest green too. A sheet's horse is where the five horses' sheets of the same
# armor differ (the rider is the same on each); there the coat goes forest green by its brightness, the ink stays.
HORSES = ['arabian', 'friesian', 'mongolian', 'percheron', 'rouncey']
for arm in ['chain', 'leather', 'plate']:
    ims = {h: Image.open(f'{root}/rider/body_{h}_{arm}.png').convert('RGBA') for h in HORSES}
    W, H = ims[HORSES[0]].size
    pxs = {h: ims[h].load() for h in HORSES}
    for h in HORSES:
        out_path = f'{root}/rider/rz_body_{h}_{arm}.png'
        out = Image.open(out_path).convert('RGBA'); po = out.load()
        for y in range(H):
            for x in range(W):
                p = pxs[h][x, y]
                if p[3] == 0: continue
                if all(pxs[o][x, y] == p for o in HORSES): continue   # the rider (and what every horse shares)
                hh, s, v = colorsys.rgb_to_hsv(p[0]/255, p[1]/255, p[2]/255)
                if v < 0.13: continue   # ink
                lum = (0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]) / 255
                c = GREEN(0.3 + lum * 0.75)
                po[x, y] = (int(c[0]*255), int(c[1]*255), int(c[2]*255), p[3])
        out.save(out_path); print(out_path)

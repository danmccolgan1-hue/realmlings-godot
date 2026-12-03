"""Build the nation flags' parts from the pixel-art sources in tools/art/flags_src (48×34 each):
cloth.png paints the nation colour in shades of green, emblem_<name>.png paint the emblem colour in shades of
magenta; every other colour stays as drawn. Writes, like tools/make_flags.py did, assets/art/flags/nations/
cloth_<hex>.png (one per nation colour) and emblem_<name>_k.png / _w.png (the emblem with its colour part black
and white, for Art.flag_texture: fill = k + (w - k) * colour), all 192×136: the cloth at 4×, the emblem at 3×
in the middle. The most common key shade becomes exactly the colour; darker shades darken it, lighter whiten it.

Usage: python3 tools/art/make_pixel_flags.py [repo root]
"""
import glob, json, os, sys
from collections import Counter
from PIL import Image

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
SRC = os.path.join(ROOT, 'tools', 'art', 'flags_src')
OUT = os.path.join(ROOT, 'assets', 'art', 'flags', 'nations')
W, H = 192, 136


def is_key(p, key):
    r, g, b, a = p
    if a == 0:
        return False
    if key == 'm':
        return min(r, b) - g > 40 and abs(r - b) < 110
    return g - max(r, b) > 40 and abs(r - b) < 90


def split(im, key):
    def hl(p):
        r, g, b, a = p
        return (max(r, b), g) if key == 'm' else (g, max(r, b))
    px = [im.getpixel((x, y)) for y in range(im.height) for x in range(im.width)]
    keys = [p for p in px if is_key(p, key)]
    k = Image.new('RGBA', im.size)
    w = Image.new('RGBA', im.size)
    H0, L0 = Counter([hl(p) for p in keys]).most_common(1)[0][0] if keys else (255, 0)
    for y in range(im.height):
        for x in range(im.width):
            p = im.getpixel((x, y))
            if is_key(p, key):
                hi, lo = hl(p)
                s = min(1.0, hi / max(1, H0))
                t = min(0.3, max(0.0, (lo - L0) / max(1, 255 - L0)))   # (0.19.7: highlights only lighten a little; full white read as specks)
                kv, wv = round(255 * t), round(255 * (s * (1 - t) + t))
                k.putpixel((x, y), (kv, kv, kv, p[3]))
                w.putpixel((x, y), (wv, wv, wv, p[3]))
            else:
                k.putpixel((x, y), p)
                w.putpixel((x, y), p)
    return k, w


def tint(k, w, col):
    C = [int(col[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    out = Image.new('RGBA', k.size)
    for y in range(k.height):
        for x in range(k.width):
            a, b = k.getpixel((x, y)), w.getpixel((x, y))
            out.putpixel((x, y), tuple(round(a[i] + (b[i] - a[i]) * C[i]) for i in range(3)) + (a[3],))
    return out


def main():
    ck, cw = split(Image.open(os.path.join(SRC, 'cloth.png')).convert('RGBA'), 'g')
    for f in glob.glob(os.path.join(OUT, 'cloth_*.png')):   # the nation colours the game already has a cloth for
        hexc = os.path.basename(f)[6:12]
        tint(ck, cw, '#' + hexc).resize((W, H), Image.NEAREST).save(f)
    for f in sorted(glob.glob(os.path.join(SRC, 'emblem_*.png'))):
        name = os.path.basename(f)[7:-4]
        k, w = split(Image.open(f).convert('RGBA'), 'm')
        for im, sfx in ((k, 'k'), (w, 'w')):
            big = Image.new('RGBA', (W, H))
            big.alpha_composite(im.resize((im.width * 3, im.height * 3), Image.NEAREST), ((W - im.width * 3) // 2, (H - im.height * 3) // 2))
            big.save(os.path.join(OUT, 'emblem_%s_%s.png' % (name, sfx)))
        print('emblem', name)


main()

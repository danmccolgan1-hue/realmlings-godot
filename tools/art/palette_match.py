# Snap every opaque pixel of an animation sheet to the nearest colour of the unit's reference palette (Lab distance).
import sys, colorsys
from PIL import Image
def lab(c):
    def f(u):
        u /= 255; return ((u + 0.055) / 1.055) ** 2.4 if u > 0.04045 else u / 12.92
    r, g, b = f(c[0]), f(c[1]), f(c[2])
    x = (0.4124*r + 0.3576*g + 0.1805*b) / 0.9505; y = 0.2126*r + 0.7152*g + 0.0722*b; z = (0.0193*r + 0.1192*g + 0.9505*b) / 1.089
    g_ = lambda t: t ** (1/3) if t > 0.008856 else 7.787*t + 16/116
    return (116*g_(y) - 16, 500*(g_(x) - g_(y)), 200*(g_(y) - g_(z)))
def palette(im):
    cols = {}
    for c in im.getdata():
        if c[3] > 128: cols[c[:3]] = cols.get(c[:3], 0) + 1
    return [c for c, n in cols.items() if n >= 2]
def snap(im, pal):
    pl = [(c, lab(c)) for c in pal]; cache = {}; out = im.copy(); px = out.load(); changed = 0
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128: px[x, y] = (0, 0, 0, 0); continue
            k = (r, g, b)
            if k not in cache:
                L = lab(k); cache[k] = min(pl, key=lambda p: sum((u - v) ** 2 for u, v in zip(L, p[1])))[0]
            if cache[k] != k: changed += 1
            px[x, y] = cache[k] + (255,)
    return out, changed, len(cache)
if __name__ == '__main__':
    ref = Image.open(sys.argv[1]).convert('RGBA'); pal = palette(ref)
    for p in sys.argv[2:]:
        im = Image.open(p).convert('RGBA'); out, ch, n = snap(im, pal)
        o = p.rsplit('/', 1)[-1].replace('.png', '_fixed.png'); out.save('/home/claude/out/' + o)
        print(p, 'ref colours', len(pal), 'sheet colours', n, 'pixels changed', ch)

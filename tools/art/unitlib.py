# Shared pieces for the Units v2 art: frames, halving, palette snap, stabilising, finding fists, placing weapons.
# (Grew out of weapon_walks.py, the test that settled the weapon poses with Daniel on 2026-12-03.)
import math, colorsys
from PIL import Image

OUTLINE = (29, 26, 34)


# ---------------- frames ----------------
def frames(sheet, cols, rows):
    cw, ch = sheet.width // cols, sheet.height // rows
    return [sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)) for r in range(rows) for c in range(cols)]


def lab(c):
    def f(u):
        u /= 255; return ((u + 0.055) / 1.055) ** 2.4 if u > 0.04045 else u / 12.92
    r, g, b = f(c[0]), f(c[1]), f(c[2])
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505; y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089
    g_ = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    return (116 * g_(y) - 16, 500 * (g_(x) - g_(y)), 200 * (g_(y) - g_(z)))


def palette(ims, min_count=2):
    cnt = {}
    for im in ims:
        for c in im.getdata():
            if c[3] > 128: cnt[c[:3]] = cnt.get(c[:3], 0) + 1
    return [c for c, n in cnt.items() if n >= min_count]


class Snapper:
    def __init__(self, pal):
        self.pl = [(c, lab(c)) for c in pal]; self.cache = {}

    def __call__(self, im):
        out = im.copy(); px = out.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a < 128: px[x, y] = (0, 0, 0, 0); continue
                k = (r, g, b)
                if k not in self.cache:
                    L = lab(k); self.cache[k] = min(self.pl, key=lambda p: sum((u - v) ** 2 for u, v in zip(L, p[1])))[0]
                px[x, y] = self.cache[k] + (255,)
        return out


def halve(im):
    """Half size: averaged, alpha cut at 110 (keeps thin outlines), colours snapped later."""
    h = im.resize((im.width // 2, im.height // 2), Image.BOX)
    px = h.load()
    for y in range(h.height):
        for x in range(h.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 110 else (0, 0, 0, 0)
    return h


def solid(im):
    """Full size, alpha cut at 110 like halve (no half-see-through pixels)."""
    out = im.copy(); px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 110 else (0, 0, 0, 0)
    return out


def drop_specks(im, keep_min=12):
    """Remove small loose bits (stray pixels, flying dust far from the figure): connected pieces under keep_min pixels."""
    px = im.load(); W, H = im.size; seen = set(); out = im.copy(); po = out.load()
    for y0 in range(H):
        for x0 in range(W):
            if (x0, y0) in seen or px[x0, y0][3] < 128: continue
            comp = []; st = [(x0, y0)]; seen.add((x0, y0))
            while st:
                x, y = st.pop(); comp.append((x, y))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < W and 0 <= yy < H and (xx, yy) not in seen and px[xx, yy][3] >= 128:
                        seen.add((xx, yy)); st.append((xx, yy))
            if len(comp) < keep_min:
                for x, y in comp: po[x, y] = (0, 0, 0, 0)
    return out


def keep_largest(im, near=3):
    """Only the main figure (largest connected piece) and pieces within `near` pixels of it."""
    px = im.load(); W, H = im.size; seen = {}; comps = []
    for y0 in range(H):
        for x0 in range(W):
            if (x0, y0) in seen or px[x0, y0][3] < 128: continue
            comp = []; st = [(x0, y0)]; seen[(x0, y0)] = len(comps)
            while st:
                x, y = st.pop(); comp.append((x, y))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        xx, yy = x + dx, y + dy
                        if 0 <= xx < W and 0 <= yy < H and (xx, yy) not in seen and px[xx, yy][3] >= 128:
                            seen[(xx, yy)] = len(comps); st.append((xx, yy))
            comps.append(comp)
    if not comps: return im
    big = max(comps, key=len); bs = set(big)
    out = Image.new('RGBA', im.size, (0, 0, 0, 0)); po = out.load()
    for comp in comps:
        if comp is big or any((x + dx, y + dy) in bs for x, y in comp[:200] for dx in range(-near, near + 1) for dy in range(-near, near + 1)):
            for x, y in comp: po[x, y] = px[x, y]
    return out


def body_info(f):
    """(upper-body centre x, lowest opaque y) of a frame."""
    px = f.load(); b = f.getbbox(); top, bot = b[1], b[3]; lim = top + int((bot - top) * 0.55)
    xs = [x for y in range(top, lim) for x in range(f.width) if px[x, y][3] > 128]
    return sum(xs) / len(xs), bot


# ---------------- tunic recolours ----------------
def leather(c):
    h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
    return 0.0 <= h <= 0.13 and s >= 0.30 and 0.12 <= v <= 0.75, (h, s, v)


def tunic(im, mode):
    """'light': the brown leather/cloth turned a pale tan (archers, crossbowmen, slingers); 'dark': nearly black-brown (the Thug)."""
    out = im.copy(); px = out.load()
    if mode in ('ogre_red', 'ogre_blue'):   # (2026-12-04: the Bloodknuckle Ogre's skin red, the Leviathan's blue, like their pictures)
        hue = 0.0 if mode == 'ogre_red' else 0.53
        for y in range(im.height):
            for x in range(im.width):
                c = px[x, y]
                if not goblin_skin(c): continue
                h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
                r, g, b = colorsys.hsv_to_rgb(hue, min(1.0, s * (1.15 if mode == 'ogre_red' else 0.8)), v * (0.95 if mode == 'ogre_red' else 1.0))
                px[x, y] = (int(r * 255), int(g * 255), int(b * 255), c[3])
        return out
    if mode == 'light_green':          # (Woodlings wear white and green: their green cloth gets lighter)
        for y in range(im.height):
            for x in range(im.width):
                c = px[x, y]
                if c[3] < 128: continue
                h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
                if 0.22 <= h <= 0.48 and s >= 0.25 and v >= 0.12:
                    r, g, b = colorsys.hsv_to_rgb(h - 0.03, s * 0.75, min(1.0, v * 1.55 + 0.1))
                    px[x, y] = (int(r * 255), int(g * 255), int(b * 255), c[3])
        return out
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] < 128: continue
            ok, (h, s, v) = leather(c)
            if not ok: continue
            if mode == 'light':
                r, g, b = colorsys.hsv_to_rgb(0.09, s * 0.55, min(1.0, v * 1.45 + 0.12))
            else:
                r, g, b = colorsys.hsv_to_rgb(h, min(1.0, s * 0.8), v * 0.5)
            px[x, y] = (int(r * 255), int(g * 255), int(b * 255), c[3])
    return out


# ---------------- armor colours (2026-12-04) ----------------
# A soldier's vest takes his armor's colour (look 1: chain / wyvernscale / mithril, 2: plate / dragonbone / ornate);
# only the vest's pixels change, found in the torso band of each frame.
ARMOR_BAND = {'realm_soldier': (0.38, 0.75), 'swamp_soldier': (0.20, 0.80), 'wood_soldier': (0.28, 0.62)}
ARMOR_COL = {   # (hue, saturation, value x, value +) per look
    'realm_soldier': {1: (0.60, 0.50, 1.10, 0.10), 2: (0.60, 0.06, 1.20, 0.14)},     # blue chain, grey plate
    'swamp_soldier': {1: (0.38, 0.65, 1.05, 0.08), 2: (0.12, 0.10, 1.25, 0.30)},     # green wyvernscale, white dragonbone
    'wood_soldier': {1: (0.30, 0.36, 1.00, 0.0), 2: (0.95, 0.30, 1.00, 0.0)},        # pale green mithril, pale pink ornate
}


def _vest(body):
    if body == 'wood_soldier':                 # the white top
        return lambda h, s, v: s <= 0.18 and v >= 0.55
    if body == 'realm_soldier':                # the leather vest (darker than the sleeves and skin)
        return lambda h, s, v: 0.0 <= h <= 0.13 and s >= 0.35 and 0.12 <= v <= 0.56
    return lambda h, s, v: 0.03 <= h <= 0.13 and s >= 0.30 and 0.12 <= v <= 0.75     # (not the red eyes)


def _light(c):
    h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
    return c[3] > 128 and v > 0.62 and 0.02 <= h <= 0.16 and s > 0.2


def armor(im, body, look):
    """im with the vest in the colour of armor `look` (im itself for leather or a body without armor colours)."""
    if not look or body not in ARMOR_COL:
        return im
    out = im.copy(); px = out.load(); bb = out.getchannel('A').getbbox()
    if bb is None:
        return out
    H = bb[3] - bb[1]; b0, b1 = ARMOR_BAND[body]; test = _vest(body); hh, ss, vm, va = ARMOR_COL[body][look]
    for y in range(bb[1] + int(H * b0), bb[1] + int(H * b1)):
        for x in range(out.width):
            c = px[x, y]
            if c[3] < 128:
                continue
            h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
            if not test(h, s, v):
                continue
            if body == 'realm_soldier' and any(0 <= x + dx < out.width and 0 <= y + dy < out.height and _light(px[x + dx, y + dy])
                                               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                continue      # (the outline of his face and sleeves)
            r, g, b = colorsys.hsv_to_rgb(hh, ss, min(1.0, v * vm + va))
            px[x, y] = (int(r * 255), int(g * 255), int(b * 255), c[3])
    return out


# ---------------- fists ----------------
def human_skin(c):
    r, g, b, a = c
    return a > 128 and r > 180 and r - g >= 55 and g > 110 and b < 170


def goblin_skin(c):
    r, g, b, a = c
    return a > 128 and g >= r - 6 and g > b + 18 and g > 45


def elf_skin(c):            # dusky purple
    r, g, b, a = c
    return a > 128 and b > g + 12 and r > g + 4 and 60 < b < 230 and r < 200


def metal(c):               # steel gauntlets
    r, g, b, a = c
    mx, mn = max(r, g, b), min(r, g, b)
    return a > 128 and mx > 120 and mx - mn < 40


SKIN = {'human': human_skin, 'goblin': goblin_skin, 'elf': elf_skin, 'metal': metal}


def fist(fr, side, skin, arm_end, band=(0.42, 0.78)):
    W, H = fr.size; px = fr.load()
    bb = fr.getbbox(); top, bot = bb[1], bb[3]; hgt = bot - top
    cx = (bb[0] + bb[2]) / 2
    pts = [(x, y) for y in range(int(top + hgt * band[0]), int(top + hgt * band[1])) for x in range(W)
           if skin(px[x, y]) and ((x < cx) if side == 'left' else (x > cx))]
    if not pts: return None
    if arm_end:
        out = min(p[0] for p in pts) if side == 'left' else max(p[0] for p in pts)
        arm = [p for p in pts if abs(p[0] - out) <= 7]
        low = max(p[1] for p in arm)
        blob = [p for p in arm if p[1] >= low - 4]
    else:
        pts.sort(key=lambda p: p[0] if side == 'left' else -p[0])
        ref = pts[0]; blob = [p for p in pts if abs(p[0] - ref[0]) <= 4 and abs(p[1] - ref[1]) <= 5]
    return (sum(p[0] for p in blob) / len(blob), sum(p[1] for p in blob) / len(blob)), blob


def fists(seq, side, skin, arm_end, band=(0.42, 0.78)):
    got = [fist(f, side, skin, arm_end, band) for f in seq]
    n = len(got)
    ok = [g for g in got if g and len(g[1]) >= 4]
    if not ok:
        return None
    mx = sorted(g[0][0] for g in ok)[len(ok) // 2]; my = sorted(g[0][1] for g in ok)[len(ok) // 2]
    got = [g if g and len(g[1]) >= 4 and abs(g[0][0] - mx) <= 7 and abs(g[0][1] - my) <= 7 else None for g in got]
    for i in range(n):
        if got[i] is None:
            a = next((got[(i - k) % n] for k in range(1, n) if got[(i - k) % n]), None)
            b = next((got[(i + k) % n] for k in range(1, n) if got[(i + k) % n]), None)
            if a is None: a = b
            if b is None: b = a
            got[i] = (((a[0][0] + b[0][0]) / 2, (a[0][1] + b[0][1]) / 2), [])
    # smooth the path (1-2-1, looping)
    out = []
    for i in range(n):
        a, b, c = got[i - 1][0], got[i][0], got[(i + 1) % n][0]
        out.append((((a[0] + 2 * b[0] + c[0]) / 4, (a[1] + 2 * b[1] + c[1]) / 4), got[i][1]))
    return out


# ---------------- weapons ----------------
def rot(im, deg):
    """Rotate pixel art with few artefacts: 8x nearest, rotate, majority colour per 8x8 block."""
    if deg == 0: return im
    k = 8
    big = im.resize((im.width * k, im.height * k), Image.NEAREST).rotate(deg, resample=Image.NEAREST, expand=True)
    W, H = big.width // k, big.height // k
    out = Image.new('RGBA', (W, H)); po = out.load(); pb = big.load()
    for y in range(H):
        for x in range(W):
            cnt = {}
            for yy in range(y * k + 2, y * k + 6):
                for xx in range(x * k + 2, x * k + 6):
                    c = pb[xx, yy]; cnt[c] = cnt.get(c, 0) + 1
            c = max(cnt.items(), key=lambda t: t[1])[0]
            po[x, y] = c if c[3] > 128 else (0, 0, 0, 0)
    return out


# weapon: grip as a fraction of (width, height) of the picture (drawn pointing up)
GRIP = {'sword': (0.5, 0.86), 'spear': (0.5, 0.62), 'club': (0.5, 0.86), 'axe': (0.45, 0.84),
        'bow': (0.55, 0.5), 'crossbow': (0.3, 0.62), 'sling': (0.5, 0.06)}
# approved poses (angle counter-clockwise, mirror = flip the picture, behind = under the body, swing = extra degrees when the hand is back)
POSE = {
    'dr': {'sword': dict(angle=-95), 'club': dict(angle=-90), 'axe': dict(angle=-95), 'spear': dict(angle=-30),
           'bow': dict(angle=0), 'crossbow': dict(angle=0), 'sling': dict(angle=0)},
    'ur': {'sword': dict(angle=-25, mirror=True, swing=12), 'club': dict(angle=-30, mirror=True, swing=12),
           'axe': dict(angle=-25, mirror=False, swing=12), 'spear': dict(angle=-30, mirror=True),
           'bow': dict(angle=0, mirror=True), 'crossbow': dict(angle=0, mirror=False, behind=True), 'sling': dict(angle=0, mirror=True)},
}


def left_pose(row, wname):
    p = dict(POSE[row][wname]); p['angle'] = -p['angle']; p['mirror'] = not p.get('mirror', False)
    p['behind'] = True; p.pop('swing', None); return p


def place(fr, wimg, wname, got, back=0.0, pose=None, scale=1, res=1):
    """fr with the weapon in the fist at `got` ((x, y), fingers). Returns (image, (dx, dy)) — the frame grew by dx, dy."""
    (gx, gy), blob = got
    fx, fy = GRIP[wname]
    w = wimg.crop(wimg.getbbox())
    if scale != 1:
        w = w.resize((w.width * scale, w.height * scale), Image.NEAREST)
    if pose.get('mirror'):
        w = w.transpose(Image.FLIP_LEFT_RIGHT); fx = 1 - fx
    tilt = pose['angle'] + pose.get('swing', 0) * back
    if pose.get('swing'):
        gx -= 3 * res * back; gy += 2 * res * back
    if tilt:
        gxw, gyw = fx * w.width, fy * w.height
        R = int(math.hypot(max(gxw, w.width - gxw), max(gyw, w.height - gyw))) + 2
        pad = Image.new('RGBA', (2 * R, 2 * R), (0, 0, 0, 0)); pad.alpha_composite(w, (int(R - gxw), int(R - gyw)))
        w = rot(pad, tilt)
        bb = w.getbbox(); cxp, cyp = w.width / 2, w.height / 2; w = w.crop(bb); fx = (cxp - bb[0]) / w.width; fy = (cyp - bb[1]) / w.height
    ox, oy = int(round(gx - fx * w.width)), int(round(gy - fy * w.height))
    L, T, R_, B = min(0, ox), min(0, oy), max(fr.width, ox + w.width), max(fr.height, oy + w.height)
    can = Image.new('RGBA', (R_ - L, B - T), (0, 0, 0, 0))
    if pose.get('behind'):
        can.alpha_composite(w, (ox - L, oy - T)); can.alpha_composite(fr, (-L, -T))
        return can, (-L, -T)
    can.alpha_composite(fr, (-L, -T)); can.alpha_composite(w, (ox - L, oy - T))
    pf = fr.load(); pc = can.load()
    for x, y in blob:
        pc[x - L, y - T] = pf[x, y]
    return can, (-L, -T)


def shadow(can, ax, ay, rx):
    from PIL import ImageDraw
    ry = max(2, round(rx * 0.35))
    sh = Image.new('RGBA', can.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((ax - rx, ay - ry + 1, ax + rx, ay + ry), fill=(20, 16, 28, 70))
    out = Image.new('RGBA', can.size, (0, 0, 0, 0)); out.alpha_composite(sh); out.alpha_composite(can)
    return out


SCHOOL = {'arcane': (176, 108, 255), 'death': (120, 230, 140), 'life': (255, 226, 122), 'pyro': (255, 122, 42), 'elemental': (106, 208, 255)}


def cast_glow(im, col):
    from PIL import ImageFilter
    a = im.getchannel('A').point(lambda v: 255 if v > 40 else 0).filter(ImageFilter.MaxFilter(5))
    glow = Image.new('RGBA', im.size, col + (0,)); glow.putalpha(a.point(lambda v: 150 if v else 0))
    out = Image.new('RGBA', im.size); out.alpha_composite(glow); out.alpha_composite(im)
    return out

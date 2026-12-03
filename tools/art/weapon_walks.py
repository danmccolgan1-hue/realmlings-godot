# Test: the Realmling soldier's two walks (down-right, up-right) with each weapon placed in his right fist.
# Frames are halved to game size; the fist is found per frame (skin pixels at the end of the arm) and the
# weapon is drawn there, then the fist is redrawn over the handle so it looks held.
import glob, re, sys, math
from PIL import Image, ImageDraw
sys.argv = ['x']
exec(open('/home/claude/scripts/palette_match.py').read().split("if __name__")[0])   # lab, palette, snap

T = '/mnt/user-data/uploads/Realmlings/Realmlings pixel art/Test/'
F = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(T + '*.png')}
img = lambda i: Image.open(F[i]).convert('RGBA')


def frames(sheet, cols, rows):
    cw, ch = sheet.width // cols, sheet.height // rows
    return [sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)) for r in range(rows) for c in range(cols)]


def halve(im, pal):
    h = im.resize((im.width // 2, im.height // 2), Image.BOX)
    px = h.load()
    for y in range(h.height):
        for x in range(h.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 110 else (0, 0, 0, 0)
    return snap(h, pal)[0]


def is_skin(c):
    r, g, b, a = c
    return a > 128 and r > 180 and r - g >= 55 and g > 110 and b < 170


def fist(fr, side):
    """Centre of the skin blob on one side of the lower body (the right hand): returns (x, y) or None."""
    W, H = fr.size; px = fr.load()
    bb = fr.getbbox(); top, bot = bb[1], bb[3]; hgt = bot - top
    cx = (bb[0] + bb[2]) / 2
    pts = [(x, y) for y in range(int(top + hgt * 0.42), int(top + hgt * 0.78)) for x in range(W)
           if is_skin(px[x, y]) and ((x < cx) if side == 'left' else (x > cx))]
    if not pts: return None
    # the blob furthest out on that side
    pts.sort(key=lambda p: p[0] if side == 'left' else -p[0])
    ref = pts[0]; blob = [p for p in pts if abs(p[0] - ref[0]) <= 4 and abs(p[1] - ref[1]) <= 5]
    return (sum(p[0] for p in blob) / len(blob), sum(p[1] for p in blob) / len(blob)), blob


def rot(im, deg):
    """Rotate pixel art with few artefacts: 8x nearest, rotate, then majority colour per 8x8 block."""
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


# weapon: file index, grip point as a fraction of (width, height), tilt in degrees (positive = top leans away from the body)
W8 = {'sword': (4, (0.5, 0.86)), 'spear': (5, (0.5, 0.62)), 'club': (2, (0.5, 0.86)), 'axe': (6, (0.45, 0.84)),
      'bow': (3, (0.55, 0.5)), 'crossbow': (1, (0.3, 0.62)), 'sling': (0, (0.5, 0.06))}
# angle in degrees, counter-clockwise positive (as drawn: pointing up); mirror = flip the picture; behind = under the body;
# swing = extra degrees (counter-clockwise) when his hand is fully back
POSE = {
    'left': {   # walking down-right (toward the viewer)
        'sword': dict(angle=-95), 'club': dict(angle=-90), 'axe': dict(angle=-95), 'spear': dict(angle=-30),
        'bow': dict(angle=0), 'crossbow': dict(angle=0), 'sling': dict(angle=0)},
    'right': {  # walking up-right (away)
        'sword': dict(angle=-25, mirror=True, swing=12), 'club': dict(angle=-30, mirror=True, swing=12),
        'axe': dict(angle=-25, mirror=False, swing=12), 'spear': dict(angle=-30, mirror=True),
        'bow': dict(angle=0, mirror=True), 'crossbow': dict(angle=0, mirror=False, behind=True), 'sling': dict(angle=0, mirror=True)},
}


def fists(seq, side):
    got = [fist(f, side) for f in seq]
    n = len(got)
    for i in range(n):
        if got[i] is None:                       # hidden hand: halfway between the nearest frames that show it
            a = next(got[(i - k) % n] for k in range(1, n) if got[(i - k) % n])
            b = next(got[(i + k) % n] for k in range(1, n) if got[(i + k) % n])
            got[i] = (((a[0][0] + b[0][0]) / 2, (a[0][1] + b[0][1]) / 2), [])
    return got


def place(frame, wname, side, got, back=0.0):
    fr = frame.copy()
    (gx, gy), blob = got
    wi, (fx, fy) = W8[wname]
    pose = POSE[side][wname]
    w = img(wi); w = w.crop(w.getbbox())
    if pose.get('mirror'):
        w = w.transpose(Image.FLIP_LEFT_RIGHT); fx = 1 - fx
    tilt = pose['angle'] + pose.get('swing', 0) * back
    if pose.get('swing'):            # hand back: the weapon follows a little further back (down and to the left)
        gx -= 3 * back; gy += 2 * back
    # tilt: lean the top outward (away from the body)
    if tilt:
        # rotate around the grip: pad so the grip is the centre, rotate, then grip = centre
        gxw, gyw = fx * w.width, fy * w.height
        R = int(math.hypot(max(gxw, w.width - gxw), max(gyw, w.height - gyw))) + 2
        pad = Image.new('RGBA', (2 * R, 2 * R), (0, 0, 0, 0)); pad.alpha_composite(w, (int(R - gxw), int(R - gyw)))
        w = rot(pad, tilt); fx, fy = 0.5, 0.5
        bb = w.getbbox(); cxp, cyp = w.width / 2, w.height / 2; w = w.crop(bb); fx = (cxp - bb[0]) / w.width; fy = (cyp - bb[1]) / w.height
    ox, oy = int(round(gx - fx * w.width)), int(round(gy - fy * w.height))
    # grow the canvas if the weapon sticks out
    L, T_, Rr, B = min(0, ox), min(0, oy), max(fr.width, ox + w.width), max(fr.height, oy + w.height)
    can = Image.new('RGBA', (Rr - L, B - T_), (0, 0, 0, 0))
    if pose.get('behind'):
        can.alpha_composite(w, (ox - L, oy - T_)); can.alpha_composite(fr, (-L, -T_))
        return can, (-L, -T_)
    can.alpha_composite(fr, (-L, -T_)); can.alpha_composite(w, (ox - L, oy - T_))
    # his fingers back on top of the handle (skin pixels only, so nothing else of the weapon is cut)
    pf = fr.load(); pc = can.load()
    for x, y in blob:
        pc[x - L, y - T_] = pf[x, y]
    return can, (-L, -T_)


def walk(sheet_i, mirror):
    fs = frames(img(sheet_i), 4, 2)
    pal = palette(img(13))
    out = []
    for f in fs:
        if mirror: f = f.transpose(Image.FLIP_LEFT_RIGHT)
        out.append(halve(f, pal))
    return out


DR = walk(10, False)            # down-right, as drawn
UR = walk(8, True)              # drawn facing up-left: mirrored to up-right
FDR, FUR = fists(DR, 'left'), fists(UR, 'right')
_xs = [g[0][0] for g in FUR]
BACK_UR = [(max(_xs) - x) / (max(_xs) - min(_xs)) for x in _xs]     # 1 = his right hand fully back (walking away)
BACK_DR = [0.0] * len(FDR)

if __name__ == '__main__':
    names = ['none', 'sword', 'spear', 'club', 'axe', 'bow', 'crossbow', 'sling']
    Z = 3; CW, CH = 70, 96; BG = (118, 150, 96, 255)
    gif = []
    for t in range(8):
        can = Image.new('RGBA', (CW * Z * len(names), CH * Z * 2 + 22), BG); d = ImageDraw.Draw(can)
        for i, wn in enumerate(names):
            d.text((i * CW * Z + 6, 4), wn if wn != 'none' else 'no weapon', fill=(255, 255, 255, 255))
            for row, (seq, side, fl, bk) in enumerate(((DR, 'left', FDR, BACK_DR), (UR, 'right', FUR, BACK_UR))):
                f = seq[t]
                if wn != 'none':
                    f, (ox, oy) = place(f, wn, side, fl[t], bk[t])
                else:
                    ox = oy = 0
                cell = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
                cell.alpha_composite(f, ((CW - seq[t].width) // 2 - ox, CH - 6 - seq[t].height - oy + 0))
                can.alpha_composite(cell.resize((CW * Z, CH * Z), Image.NEAREST), (i * CW * Z, 22 + row * CH * Z))
        gif.append(can.convert('RGB'))
    gif[0].save('/home/claude/out/soldier_weapons.gif', save_all=True, append_images=gif[1:], duration=110, loop=0)
    gif[0].save('/home/claude/out/sw0.png'); gif[3].save('/home/claude/out/sw3.png')
    print([tuple(round(v) for v in g[0]) for g in FDR]); print([tuple(round(v) for v in g[0]) for g in FUR])

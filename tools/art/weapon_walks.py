# Test: the Realmling soldier's two walks (down-right, up-right) with each weapon placed in his right fist.
# Frames are halved to game size; the fist is found per frame (skin pixels at the end of the arm) and the
# weapon is drawn there, then the fist is redrawn over the handle so it looks held.
import glob, re, sys, math
UNIT_ARG = sys.argv[1] if len(sys.argv) > 1 else 'realm'
from PIL import Image, ImageDraw
sys.argv = ['x']
exec(open('/home/claude/scripts/palette_match.py').read().split("if __name__")[0])   # lab, palette, snap

T = '/mnt/user-data/uploads/Realmlings/Realmlings pixel art/Test/'
F = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(T + 'A_leather*.png')}      # Realmling + weapons
FS = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(T + 'Keep_the*.png')}      # Swampling
img = lambda i: Image.open(F[i]).convert('RGBA')
simg = lambda i: Image.open(FS[i]).convert('RGBA')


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


def human_skin(c):
    r, g, b, a = c
    return a > 128 and r > 180 and r - g >= 55 and g > 110 and b < 170


def goblin_skin(c):
    r, g, b, a = c
    return a > 128 and g >= r - 6 and g > b + 18 and g > 45


is_skin = human_skin
ARM_END = False      # goblins: the whole arm is skin, so the fist is the lowest end of the arm


def fist(fr, side):
    """Centre of the skin blob on one side of the lower body (the right hand): returns (x, y) or None."""
    W, H = fr.size; px = fr.load()
    bb = fr.getbbox(); top, bot = bb[1], bb[3]; hgt = bot - top
    cx = (bb[0] + bb[2]) / 2
    pts = [(x, y) for y in range(int(top + hgt * 0.42), int(top + hgt * 0.78)) for x in range(W)
           if is_skin(px[x, y]) and ((x < cx) if side == 'left' else (x > cx))]
    if not pts: return None
    if ARM_END:
        out = min(p[0] for p in pts) if side == 'left' else max(p[0] for p in pts)
        arm = [p for p in pts if abs(p[0] - out) <= 7]
        low = max(p[1] for p in arm)
        blob = [p for p in arm if p[1] >= low - 4]
        return (sum(p[0] for p in blob) / len(blob), sum(p[1] for p in blob) / len(blob)), blob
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
    # a find far from where that hand usually is (a leg, a scrap of arm) counts as hidden
    ok = [g for g in got if g and len(g[1]) >= 4]
    if ok:
        mx = sorted(g[0][0] for g in ok)[len(ok) // 2]; my = sorted(g[0][1] for g in ok)[len(ok) // 2]
        got = [g if g and len(g[1]) >= 4 and abs(g[0][0] - mx) <= 7 and abs(g[0][1] - my) <= 7 else None for g in got]
    for i in range(n):
        if got[i] is None:                       # hidden hand: halfway between the nearest frames that show it
            a = next(got[(i - k) % n] for k in range(1, n) if got[(i - k) % n])
            b = next(got[(i + k) % n] for k in range(1, n) if got[(i + k) % n])
            got[i] = (((a[0][0] + b[0][0]) / 2, (a[0][1] + b[0][1]) / 2), [])
    return got


def place(frame, wname, side, got, back=0.0, pose=None):
    fr = frame.copy()
    (gx, gy), blob = got
    wi, (fx, fy) = W8[wname]
    pose = pose or POSE[side][wname]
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


def no_teeth(f):
    """Goblin frames: white teeth come and go between frames; paint them as the dark mouth around them."""
    px = f.load(); top = f.getbbox()[1]; H = f.height
    for y in range(top, top + (H - top) // 2):
        for x in range(f.width):
            r, g, b, a = px[x, y]
            if a > 128 and min(r, g, b) > 185:
                nb = [px[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                      if 0 <= x + dx < f.width and 0 <= y + dy < H and px[x + dx, y + dy][3] > 128 and min(px[x + dx, y + dy][:3]) <= 185]
                if nb: px[x, y] = min(nb, key=lambda c: sum(c[:3]))
    return f


def walk(sheet_i, mirror, src=None, pal_img=None, teeth=False):
    fs = frames((src or img)(sheet_i), 4, 2)
    pal = palette(pal_img if pal_img is not None else img(13))
    out = []
    for f in fs:
        if mirror: f = f.transpose(Image.FLIP_LEFT_RIGHT)
        h = halve(f, pal)
        out.append(no_teeth(h) if teeth else h)
    return out


UNIT = UNIT_ARG
if UNIT == 'swamp':
    is_skin = goblin_skin; ARM_END = True
    DR = walk(3, False, simg, simg(2), teeth=True)       # down-right walk on still 2
    UR = walk(1, False, simg, simg(2))       # up-right walk on still 0 (already facing up-right)
else:
    DR = walk(10, False)            # down-right, as drawn
    UR = walk(8, True)              # drawn facing up-left: mirrored to up-right
FDR, FUR = fists(DR, 'left'), fists(UR, 'right')
_xs = [g[0][0] for g in FUR]
BACK_UR = [(max(_xs) - x) / (max(_xs) - min(_xs)) for x in _xs]     # 1 = his right hand fully back (walking away)
BACK_DR = [0.0] * len(FDR)

OUTNAME = 'soldier_weapons' if UNIT == 'realm' else 'swamp_soldier_weapons'
OTHER = {'left': 'right', 'right': 'left'}
FDR2, FUR2 = fists(DR, 'right'), fists(UR, 'left')       # the left fist (far side in both directions)


def left_pose(side, wname):
    p = dict(POSE[side][wname]); p['angle'] = -p['angle']; p['mirror'] = not p.get('mirror', False)
    p['behind'] = True; p.pop('swing', None); return p


def dual(frame, wname, side, got_r, got_l, back):
    f, (ox, oy) = place(frame, wname, side, got_r, back)
    (lx, ly), lb = got_l
    f2, (ox2, oy2) = place(f, wname, OTHER[side], ((lx + ox, ly + oy), [(x + ox, y + oy) for x, y in lb]), 0.0, left_pose(side, wname))
    return f2, (ox + ox2, oy + oy2)
if __name__ == '__main__':
    names = ['none', 'sword', 'spear', 'club', 'axe', 'bow', 'crossbow', 'sling'] + (['2 axes', '2 clubs'] if UNIT == 'swamp' else [])
    Z = 3; CW, CH = 70, 96; BG = (118, 150, 96, 255)
    gif = []
    for t in range(8):
        can = Image.new('RGBA', (CW * Z * len(names), CH * Z * 2 + 22), BG); d = ImageDraw.Draw(can)
        for i, wn in enumerate(names):
            d.text((i * CW * Z + 6, 4), wn if wn != 'none' else 'no weapon', fill=(255, 255, 255, 255))
            for row, (seq, side, fl, bk, fl2) in enumerate(((DR, 'left', FDR, BACK_DR, FDR2), (UR, 'right', FUR, BACK_UR, FUR2))):
                f = seq[t]
                if wn.startswith('2 '):
                    f, (ox, oy) = dual(f, wn[2:-1], side, fl[t], fl2[t], bk[t])
                elif wn != 'none':
                    f, (ox, oy) = place(f, wn, side, fl[t], bk[t])
                else:
                    ox = oy = 0
                cell = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
                cell.alpha_composite(f, ((CW - seq[t].width) // 2 - ox, CH - 6 - seq[t].height - oy + 0))
                can.alpha_composite(cell.resize((CW * Z, CH * Z), Image.NEAREST), (i * CW * Z, 22 + row * CH * Z))
        gif.append(can.convert('RGB'))
    gif[0].save(f'/home/claude/out/{OUTNAME}.gif', save_all=True, append_images=gif[1:], duration=110, loop=0)
    gif[0].save(f'/home/claude/out/{OUTNAME}_0.png'); gif[3].save(f'/home/claude/out/{OUTNAME}_3.png')
    print([tuple(round(v) for v in g[0]) for g in FDR]); print([tuple(round(v) for v in g[0]) for g in FUR])

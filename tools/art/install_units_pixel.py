# Install the unit batch: 5-view strips -> 8 directions (mirrored), monsters (side view, mirrored), mage casting
# glows, and the map redos (Realmling houses, capitals, Supply Cache, Woodling foundry, Sealed Gates).
import json, os, glob, math, re, colorsys
from PIL import Image, ImageDraw, ImageFilter
G = '/home/claude/realmlings-godot/assets/art'
B = '/home/claude/units_in/b1'
src = open('/home/claude/realmlings-godot/tools/art/install_map_pixel.py').read()
exec(src[:src.index('# ---------------- scenery')])          # bbox, up, load_man, save_man, fit, write, drop, old, halve
exec(src[src.index('def rise'):src.index('for race in (\'realm\', \'swamp\', \'wood\'):\n    d = f\'buildings')])
exec(src[src.index('def recolor'):src.index('for race in (\'realm\', \'swamp\', \'wood\'):\n    d = f\'houses')])
F = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(B + '/*.png')}
def img(n): return Image.open(F[n]).convert('RGBA')

# ---------------- map redos ----------------
for race, n in (('realm', 62), ('swamp', 63), ('wood', 61)):
    d = f'settlements/{race}'; man = load_man(d)
    oi, oe = old(d, 'capital.png')
    im, e = fit(img(n), oi, oe, 'w'); write(d, 'capital.png', im, e, man); save_man(d, man)
for race, key, n in (('swamp', 'bank_v0', 65), ('wood', 'forge_lv3', 64)):
    d = f'buildings/{race}'; man = load_man(d)
    oi, oe = old(d, key + '.png')
    im, e = fit(img(n), oi, oe, 'w', {k: oe[k] for k in ('type', 'variant') if k in oe})
    write(d, key + '.png', im, e, man)
    for pct in (25, 50, 75):
        r_im, r_e = rise(im, e, pct / 100); write(d, f'{key}_rise{pct}.png', r_im, r_e, man)
    save_man(d, man)
d = 'houses/realm'; man = load_man(d)
for v, n in ((5, 67), (2, 68), (1, 69), (4, 70), (0, 71), (3, 72)):
    oi, oe = old(d, f'house_v{v}.png')
    new = img(n)
    im, e = fit(new, oi, oe, 'geo', {'variant': v, 'roof': None}); k = im.width // new.width
    write(d, f'house_v{v}.png', im, e, man)
    for nm in sorted(x for x in man['images'] if x.startswith(f'house_v{v}_')):
        col = nm[len(f'house_v{v}_') + 1:-4]
        write(d, nm, up(recolor(new, col), k), dict(e, roof=col), man)
save_man(d, man)
for h in glob.glob(f'{G}/icons/*/tech_sealed.png'):
    cur = Image.open(h); up(img(66), cur.width // 32).save(h); written.append(h)

# ---------------- units ----------------
def split5(strip, n_views=5):
    """The strip's figures, split at empty columns (weapons that float loose join the nearest figure)."""
    a = strip.getchannel('A').point(lambda v: 255 if v > 40 else 0)
    cols = [any(a.getpixel((x, y)) for y in range(strip.height)) for x in range(strip.width)]
    runs, x = [], 0
    while x < strip.width:
        if cols[x]:
            s = x
            while x < strip.width and cols[x]: x += 1
            runs.append([s, x])
        else: x += 1
    while len(runs) > n_views:                   # join the narrowest piece to its nearer neighbour
        i = min(range(len(runs)), key=lambda i: runs[i][1] - runs[i][0])
        j = i - 1 if i == len(runs) - 1 or (i > 0 and runs[i][0] - runs[i-1][1] < runs[i+1][0] - runs[i][1]) else i + 1
        a_, b_ = sorted((i, j)); runs[a_] = [runs[a_][0], runs[b_][1]]; del runs[b_]
    if len(runs) < n_views - 1:                 # figures touching: equal cells
        w = strip.width / n_views; runs = [[int(i*w), int((i+1)*w)] for i in range(n_views)]
    out = []
    for s, e in runs:
        c = strip.crop((s, 0, e, strip.height)); bb = bbox(c)
        out.append(c.crop((bb[0], bb[1], bb[2], bb[3])))
    return out

def clean_baseline(im):
    px = im.load(); bb = bbox(im); y = bb[3] - 1
    for x in range(im.width):
        if px[x, y][3] > 40 and px[x, y - 1][3] <= 40: px[x, y] = (0, 0, 0, 0)
    return im

def feet(fig):
    """x of the feet's centre: the middle of the opaque pixels in the bottom tenth."""
    px = fig.load(); h = fig.height; xs = []
    for y in range(int(h * 0.9), h):
        xs += [x for x in range(fig.width) if px[x, y][3] > 40]
    return (min(xs) + max(xs)) / 2 if xs else fig.width / 2

def with_shadow(fig, fx, rx):
    """The figure on a canvas with a flat pixel shadow under its feet; returns (image, ax, ay)."""
    ry = max(2, round(rx * 0.35)); pad = ry + 1
    W = max(fig.width, int(fx + rx + 2) + 1) + int(max(0, rx - fx + 2)); ox = int(max(0, rx - fx + 2))
    can = Image.new('RGBA', (W, fig.height + pad), (0, 0, 0, 0))
    sh = Image.new('RGBA', can.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((ox + fx - rx, fig.height - ry, ox + fx + rx, fig.height + ry - 1), fill=(20, 16, 28, 70))
    can.alpha_composite(sh); can.alpha_composite(fig, (ox, 0))
    return can, ox + fx, fig.height - 1

SCHOOL = {'arcane': (176, 108, 255), 'death': (120, 230, 140), 'life': (255, 226, 122), 'pyro': (255, 122, 42), 'elemental': (106, 208, 255)}
def cast_glow(im, col):
    a = im.getchannel('A').point(lambda v: 255 if v > 40 else 0).filter(ImageFilter.MaxFilter(5))
    glow = Image.new('RGBA', im.size, col + (0,)); glow.putalpha(a.point(lambda v: 150 if v else 0))
    out = Image.new('RGBA', im.size); out.alpha_composite(glow); out.alpha_composite(im)
    return out

DIRS = {'d0': (0, False), 'd7': (1, False), 'd6': (2, False), 'd5': (4, False), 'd4': (4, False),   # (d3, d5: the back view; most strips' 'away' view faced front)
        'd1': (1, True), 'd2': (2, True), 'd3': (4, False)}

def unit(race, name, strip, casts=(), drop_run=False, recolor_fn=None, line=False, four=False):
    d = f'units/{race}'; man = load_man(d)
    if line: clean_baseline(strip)
    figs = split5(strip, 4 if four else 5)
    if four: figs = figs[:3] + [figs[3], figs[3]]          # (no three-quarters-away view: the back view)
    assert len(figs) == 5, (race, name, len(figs))
    oi, oe = old(d, f'{name}_d0.png')
    ob = oi.getchannel('A').point(lambda v: 255 if v > 150 else 0).getbbox()   # (without the old shadow)
    px = figs[0].height / ((ob[3] - ob[1]) / oe['scale'])     # new pixels per world unit
    k = max(1, min(6, math.ceil(3.0 / px)))
    rx = max(4, round(figs[0].width * 0.34))
    for f_ in glob.glob(f'{G}/{d}/{name}_run_*.png') if drop_run else []:
        pass
    if drop_run: drop(d, f'{name}_run_*.png', man)
    for dname, (vi, mir) in DIRS.items():
        fig = figs[vi].transpose(Image.FLIP_LEFT_RIGHT) if mir else figs[vi]
        can, ax, ay = with_shadow(fig, feet(fig), rx)
        e0 = man['images'].get(f'{name}_{dname}.png', {})
        e = {k2: e0[k2] for k2 in ('id', 'dir', 'th') if k2 in e0}
        e.update({'w': can.width * k, 'h': can.height * k, 'ax': ax * k + k / 2, 'ay': ay * k + k / 2, 'scale': round(px * k, 4), 'pixel': True})
        write(d, f'{name}_{dname}.png', up(can, k), e, man)
        for sc in casts:
            cn = f'{name}_cast_{sc}_{dname}.png'
            g = cast_glow(can, SCHOOL[sc])
            write(d, cn, up(g, k), dict(e, **{k2: man['images'].get(cn, {}).get(k2) for k2 in ('id', 'dir', 'th') if k2 in man['images'].get(cn, {})}), man)
    save_man(d, man)

mason_w = Image.open('/home/claude/units_in/fix/wood_mason.png').convert('RGBA')
U = [('realm', 'd_sword', img(58), {}), ('realm', 'd_spear', img(56), {}), ('realm', 'd_club', img(59), {}),
     ('realm', 'd_rider', img(57), {}), ('realm', 'rng_realm', img(60), {}), ('realm', 'mage_a', img(55), {'casts': ('arcane', 'death', 'life')}),
     ('realm', 'mason_a', img(53), {}), ('realm', 'pioneer_b', img(54), {}),
     ('swamp', 'd_sw_axe', img(41), {}), ('swamp', 'd_sw_club', img(40), {}), ('swamp', 'd_sw_spear', img(39), {}),
     ('swamp', 'd_sw_ogre', img(37), {'drop_run': True}), ('swamp', 'mage_a', img(48), {'casts': ('arcane', 'death', 'pyro')}),
     ('swamp', 'rng_swamp', img(44), {}), ('swamp', 'mason_a', img(43), {}), ('swamp', 'pioneer_b', img(42), {'drop_run': True}),
     ('swamp', 'thug_a', img(15), {}), ('swamp', 'd_sw_axe_dw', img(18), {}), ('swamp', 'd_sw_club_dw', img(14), {}),
     ('wood', 'd_wd_champ', img(20), {}), ('wood', 'd_wd_sword', img(27), {'four': True}), ('wood', 'd_wd_spear', img(31), {'line': True}),
     ('wood', 'd_wd_club', img(28), {}), ('wood', 'mage_a', img(29), {'casts': ('arcane', 'elemental', 'life')}),
     ('wood', 'rng_wood', img(26), {'line': True}), ('wood', 'mason_a', mason_w, {}), ('wood', 'pioneer_b', img(24), {}),
     ('wood', 'wd_elem', img(16), {})]
for race, name, strip, kw in U:
    unit(race, name, strip, **kw)

# ---------------- monsters: one side view facing right; d6 as drawn, d2 mirrored ----------------
def hue_shift(im, to_h, sat_mul=1.0):
    out = im.copy(); px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 40: continue
            h, s, v = colorsys.rgb_to_hsv(r/255, g/255, b/255)
            if s > 0.25 and (h < 0.08 or h > 0.9):        # the dragon's reds
                nr, ng, nb = colorsys.hsv_to_rgb(to_h, min(1, s * sat_mul), v); px[x, y] = (int(nr*255), int(ng*255), int(nb*255), a)
    return out
red = img(3)
M = [('monster_b_sherman', img(0)), ('monster_b_inferno', img(1)), ('monster_b_ursa', img(2)), ('monster_b_reddragon', red),
     ('monster_b_bluedragon', hue_shift(red, 0.6)), ('monster_b_golddragon', hue_shift(red, 0.12, 1.1)),
     ('monster_b_scarabs', img(4)), ('monster_b_serpent', img(5)), ('monster_b_skeletonking', img(6)), ('monster_m_ent', img(7)),
     ('monster_m_bogwalker', img(8)), ('monster_m_jackal', img(9).transpose(Image.FLIP_LEFT_RIGHT)), ('monster_m_knuckledragger', img(10)),
     ('monster_m_ursacub', img(11)), ('monster_m_dunestalker', img(12)), ('monster_m_zombie', img(13))]
elem = split5(img(16))[2]                                  # the Grand Elemental's profile, for the summoned one
M.append(('monster_wd_elem', elem))
d = 'units/common'; man = load_man(d)
for name, im0 in M:
    bb = bbox(im0); fig = im0.crop(bb)
    oi, oe = old(d, f'{name}_d2.png')
    ob = oi.getchannel('A').point(lambda v: 255 if v > 150 else 0).getbbox()
    px = math.sqrt((fig.width / ((ob[2]-ob[0]) / oe['scale'])) * (fig.height / ((ob[3]-ob[1]) / oe['scale'])))
    k = max(1, min(6, math.ceil(3.0 / px)))
    for dname, mir in (('d6', False), ('d2', True)):
        f2 = fig.transpose(Image.FLIP_LEFT_RIGHT) if mir else fig
        can, ax, ay = with_shadow(f2, feet(f2), max(6, round(f2.width * 0.3)))
        e0 = man['images'].get(f'{name}_{dname}.png', {})
        e = {k2: e0[k2] for k2 in e0 if k2 not in ('w', 'h', 'ax', 'ay', 'scale')}
        e.update({'w': can.width * k, 'h': can.height * k, 'ax': ax * k + k / 2, 'ay': ay * k + k / 2, 'scale': round(px * k, 4), 'pixel': True})
        write(d, f'{name}_{dname}.png', up(can, k), e, man)
save_man(d, man)
print('written', len(written), 'removed', len(removed))

# Install the map pixel art (named/) into the game: scenery, landmarks, buildings (+ construction stages),
# towns (one picture per stage and race), houses (+ roof / leaf colours) and the open-issue icons.
# Each picture keeps the world size and placement of the art it replaces: its drawn area is matched to the old
# picture's drawn area, and the old anchor is carried over relative to it. Pictures are enlarged by a whole
# number (nearest) so the game's smooth filtering keeps the pixels crisp.
import json, os, glob, math, colorsys, shutil, sys
from PIL import Image
G = '/home/claude/realmlings-godot/assets/art'
N = '/home/claude/map_in/named'
removed, written = [], []

def bbox(im):
    return im.getchannel('A').point(lambda a: 255 if a > 40 else 0).getbbox()

def halve(im):
    """2x2 blocks to one pixel, keeping dark outline pixels (so 1-px lines survive)."""
    w, h = im.width // 2, im.height // 2
    src = im.load(); out = Image.new('RGBA', (w, h)); dst = out.load()
    for y in range(h):
        for x in range(w):
            px = [src[2*x+i, 2*y+j] for j in (0, 1) for i in (0, 1)]
            op = [p for p in px if p[3] > 40]
            if len(op) < 2: dst[x, y] = (0, 0, 0, 0); continue
            dark = [p for p in op if sum(p[:3]) < 120]
            dst[x, y] = dark[0] if dark else max(set(op), key=op.count)
    return out

def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST) if k > 1 else im

def load_man(d):
    p = f'{G}/{d}/manifest.json'
    return json.load(open(p)) if os.path.exists(p) else {"images": {}}

def save_man(d, m):
    json.dump(m, open(f'{G}/{d}/manifest.json', 'w'), indent=2)

def fit(new, old_img, old_e, mode='geo', extra=None):
    """New manifest entry for `new` (native pixels) so it covers the old drawn area. Returns (image, entry)."""
    ob = bbox(old_img); nb = bbox(new)
    ow, oh = (ob[2]-ob[0]) / old_e['scale'], (ob[3]-ob[1]) / old_e['scale']   # world size of the old drawing
    nw, nh = nb[2]-nb[0], nb[3]-nb[1]
    if mode == 'w': px = nw / ow
    elif mode == 'h': px = nh / oh
    else: px = math.sqrt((nw / ow) * (nh / oh))      # new pixels per world unit
    k = max(1, min(6, math.ceil(3.0 / px)))           # enlarge so the scale is at least 3 px per world unit
    # the old anchor, relative to the old drawing (x: from the centre, y: from the bottom), in world units
    rx = (old_e['ax'] - (ob[0]+ob[2]) / 2) / old_e['scale']
    ry = (ob[3] - old_e['ay']) / old_e['scale']
    ax = ((nb[0]+nb[2]) / 2 + rx * px) * k
    ay = (nb[3] - ry * px) * k
    e = {"w": new.width * k, "h": new.height * k, "ax": round(ax, 2), "ay": round(ay, 2), "scale": round(px * k, 4), "pixel": True}
    if extra: e.update(extra)
    return up(new, k), e

def write(d, name, im, e, man):
    im.save(f'{G}/{d}/{name}'); man['images'][name] = e; written.append(f'{d}/{name}')

def drop(d, pattern, man):
    for f in glob.glob(f'{G}/{d}/{pattern}'):
        n = os.path.basename(f)
        os.remove(f); removed.append(f'{d}/{n}')
        if os.path.exists(f + '.import'): os.remove(f + '.import')
        man['images'].pop(n, None)

def old(d, name):
    return Image.open(f'{G}/{d}/{name}').convert('RGBA'), load_man(d)['images'][name]

# ---------------- scenery ----------------
d = 'map/common'; man = load_man(d)
TALL = {'tree0','tree1','tree2','pine0','pine1','palm0','palm1','cypress0','cypress1','mangrove','pillar','cactus','reeds','goldgrass','shroom'}
for f in sorted(glob.glob(f'{N}/map/*.png')):
    key = os.path.basename(f)[:-4]
    if key in ('crossing0', 'crossing2', 'dig', 'dig_star', 'treasure', 'cart', 'chest'): continue
    new = Image.open(f).convert('RGBA')
    oi, oe = old(d, key + '.png')
    im, e = fit(new, oi, oe, 'h' if key in TALL else 'geo')
    write(d, key + '.png', im, e, man)
    if key + '_L.png' in man['images']:      # the big version: the same picture, twice the size in the world
        e2 = dict(e); e2['scale'] = round(e['scale'] / 2, 4)
        write(d, key + '_L.png', im, e2, man)
# river crossings: one ford, turned to the 8 directions (crossing0 runs up and down, crossing4 across)
ford = Image.open(f'{N}/map/crossing2.png').convert('RGBA')
for k in range(8):
    rot = ford.rotate((4 - k) * 22.5, resample=Image.NEAREST, expand=True)
    oi, oe = old(d, f'crossing{k}.png')
    im, e = fit(rot, oi, oe, 'geo')
    e['ax'], e['ay'] = im.width / 2, im.height / 2     # stepping stones sit on the river's centre
    write(d, f'crossing{k}.png', im, e, man)
save_man(d, man)

# ---------------- landmarks (and the dig marks, cart, chest, treasure) ----------------
d = 'landmarks/common'; man = load_man(d)
for src in glob.glob(f'{N}/landmarks/*.png') + [f'{N}/map/{k}.png' for k in ('dig', 'dig_star', 'treasure', 'cart', 'chest')]:
    key = os.path.basename(src)
    oi, oe = old(d, key)
    im, e = fit(Image.open(src).convert('RGBA'), oi, oe, 'geo')
    write(d, key, im, e, man)
save_man(d, man)

# ---------------- buildings ----------------
def rise(im, e, f):
    """The building `f` of the way up: its ground plot whole, the building cut off above f of its height."""
    b = bbox(im); h = b[3] - b[1]
    plot = int(h * 0.3)                         # the bottom 30%: the plot and the walls' feet
    cut = int(b[3] - plot - (h - plot) * f)
    out = im.copy(); px = out.load()
    for y in range(b[1], max(b[1], cut)):
        for x in range(out.width):
            px[x, y] = (0, 0, 0, 0)
    return out, dict(e, rise=f)

for race in ('realm', 'swamp', 'wood'):
    d = f'buildings/{race}'; man = load_man(d)
    for f in sorted(glob.glob(f'{N}/buildings/{race}/*.png')):
        key = os.path.basename(f)[:-4]                 # bank, forge_lv1, ...
        if race == 'swamp' and key == 'bank':
            pass                                       # (generic vault until the Supply Cache redo arrives)
        if race == 'wood' and key == 'forge_lv3':
            pass
        olds = [n for n in man['images'] if n == key + '.png' or (n.startswith(key + '_v') and n[len(key)+2:len(key)+3].isdigit() and n.endswith('.png') and '_a' not in n and '_rise' not in n)]
        assert len(olds) == 1, (race, key, olds)
        base = olds[0][:-4]
        oi, oe = old(d, base + '.png')
        new = Image.open(f).convert('RGBA')
        if new.width >= 256: new = halve(new)
        drop(d, base + '_a[0-9][0-9].png', man)       # the old smoke-and-flag frames
        im, e = fit(new, oi, oe, 'w', {k: oe[k] for k in ('type', 'variant') if k in oe})
        write(d, base + '.png', im, e, man)
        for pct in (25, 50, 75):
            r_im, r_e = rise(im, e, pct / 100)
            write(d, f'{base}_rise{pct}.png', r_im, r_e, man)
    save_man(d, man)

# ---------------- towns: one picture per stage and race ----------------
for race in ('realm', 'swamp', 'wood'):
    d = f'settlements/{race}'; man = load_man(d)
    for stage in ('outpost', 'fort', 'capital'):
        oi, oe = old(d, f'{stage}_grassland_v0_base.png')
        im, e = fit(Image.open(f'{N}/towns/{race}/{stage}.png').convert('RGBA'), oi, oe, 'w')
        write(d, f'{stage}.png', im, e, man)
    drop(d, '*_v[0-9]*.png', man)
    save_man(d, man)

# ---------------- houses (+ roof colours: the main colour; Woodling leaves: the accent colour) ----------------
def recolor(im, hex_, region=0.62):
    """The picture's main saturated colour in its top part (roof, thatch or leaves) turned to hex_, shading kept."""
    b = bbox(im); top = b[1] + int((b[3]-b[1]) * region)
    px = im.load(); hist = {}
    for y in range(b[1], top):
        for x in range(b[0], b[2]):
            r, g, bl, a = px[x, y]
            if a < 128: continue
            h, s, v = colorsys.rgb_to_hsv(r/255, g/255, bl/255)
            if s > 0.3 and v > 0.25: hist[round(h * 36) % 36] = hist.get(round(h * 36) % 36, 0) + 1
    if not hist: return im.copy()
    peak = max(hist, key=hist.get) / 36
    th, ts, tv = colorsys.rgb_to_hsv(*[int(hex_[i:i+2], 16) / 255 for i in (0, 2, 4)])
    vals = []
    sel = []
    for y in range(b[1], top):
        for x in range(b[0], b[2]):
            r, g, bl, a = px[x, y]
            if a < 128: continue
            h, s, v = colorsys.rgb_to_hsv(r/255, g/255, bl/255)
            if s > 0.22 and min(abs(h - peak), 1 - abs(h - peak)) < 0.07:
                sel.append((x, y, v)); vals.append(v)
    out = im.copy(); po = out.load(); mv = sum(vals) / len(vals)
    for x, y, v in sel:
        nv = max(0.0, min(1.0, tv * v / mv))
        r, g, bl = colorsys.hsv_to_rgb(th, max(ts, 0.15) if ts > 0.05 else ts, nv)
        po[x, y] = (int(r*255), int(g*255), int(bl*255), px[x, y][3])
    return out

for race in ('realm', 'swamp', 'wood'):
    d = f'houses/{race}'; man = load_man(d)
    for v in range(6):
        oi, oe = old(d, f'house_v{v}.png')
        new = Image.open(f'{N}/houses/{race}/house_v{v}.png').convert('RGBA')
        variants = sorted(n for n in man['images'] if n.startswith(f'house_v{v}_'))
        im, e = fit(new, oi, oe, 'geo', {'variant': v, 'roof': None})
        k = im.width // new.width
        write(d, f'house_v{v}.png', im, e, man)
        for n in variants:
            col = n[len(f'house_v{v}_') + 1:-4]
            write(d, n, up(recolor(new, col), k), dict(e, roof=col), man)
    save_man(d, man)

# ---------------- open-issue icons (shown at 2x, like the others) ----------------
I = f'{G}/icons'
def icon(name, im):
    hits = glob.glob(f'{I}/*/{name}')
    assert hits, name
    for h in hits:
        cur = Image.open(h); k = cur.width // im.width
        up(im, k).save(h); written.append(os.path.relpath(h, G))
for n in ('res_food', 'tech_stasis', 'tech_townportal', 'tech_clearthoughts', 'tech_mindread', 'tech_dualwield',
          'tech_crypticwand', 'tech_mythicstave', 'tech_grandstave'):
    icon(n + '.png', Image.open(f'{N}/issues/{n}.png').convert('RGBA'))
strip = Image.open(f'{N}/issues/gear_armor_mithril_strip.png').convert('RGBA')
for i in range(5):
    icon(f'gear_armor_mithril{i+1}.png', strip.crop((i*32, 0, i*32+32, 32)))
sk = Image.open(f'{N}/issues/tech_skull_polished_flawless.png').convert('RGBA')
icon('tech_skull_polished.png', sk.crop((0, 0, 32, 32)))
icon('tech_skull_flawless.png', sk.crop((32, 0, 64, 32)))
print('written', len(written), 'removed', len(removed))

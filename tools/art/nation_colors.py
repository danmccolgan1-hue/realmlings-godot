"""0.42.3: Daniel's nation-colour layers on the units' walks.

Daniel painted a second layer in his Pixelorama files in `Realmlings pixel art\\Unit animations\\<body>\\walk
toward.png.pxo` / `walk away.png.pxo` (pure magenta; its layer opacity only helped him see the art under it: every painted pixel is recoloured
in full): the parts of each body that should
wear the owner's colour (Realmling helmets and the Mage's hat, the Champion's cape, Woodling hair and leggings,
Ogre and Swampling eyes, the Woodling Mage's staff crystals).

  python3 tools/art/nation_colors.py <Unit animations folder> [<Weapon animation layers folder>]

writes, for every sheet that uses a painted body, a sheet of the same layout beside it:
  assets/art/walk/<unit>/nc_<body>.png        (the hand-drawn walks, WalkArt)
  assets/art/units/<race>/<name>_anim_nc.png  (the older sheets: Mages, Thugs, anything without a walk plan)
Each pixel is grey (the art's own shading under the mask: its brightest tenth is white), opaque; the game draws it over the body, modulated by the nation's colour, so the colour keeps the art's shading.

Placement: a walk sheet's frame is the strip's frame moved by an offset found by matching pixels (exact for the
Realm and Swamp soldiers, Ogre, Woodling, Champion; their other armours use the same offset, kept where the armour
is drawn). The Rider's walk is a newer, bigger drawing: his strip's helmet is scaled onto it and then kept only on
the helmet's steel pixels. The Mages' cast row uses Daniel's `cast.png.pxo` (else it follows the standing frame's painted part); the Ogre walking
away has none painted, so none there.
"""
import json, os, re, sys, zipfile
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
G = os.path.join(HERE, '..', '..', 'assets', 'art')
WALK = os.path.join(G, 'walk')
ROWS = {'toward': 'dr', 'away': 'ur'}
# units whose armour is drawn over the nation colour (0.42.4, Daniel: the Woodling Mithril keeps its colour)
ARMOR_ON_TOP = {'wood_soldier'}
# armour sheets Daniel painted on their own (0.42.5), in `Weapon animation layers\\<unit>\\<file>`: these replace
# the mask carried over from the plain body
OWN_LAYER = {('realm_soldier', 'body_chain'): 'realm_soldier/body mail - walk {row}.png.pxo'}
# the walk unit drawn from each painted body
WALK_OF = {'realm_soldier': 'realm_soldier', 'rider': 'rider', 'swamp_soldier': 'swamp_soldier', 'ogre': 'ogre',
           'wood_soldier': 'wood_soldier', 'champion': 'champion'}


def read_pxo(path):
    """(base RGBA array, colour-layer opacity array 0..1) of a one-frame Pixelorama file (pxo v8: a zip)."""
    z = zipfile.ZipFile(path)
    d = json.loads(z.read('data.json'))
    W, H = d['size_x'], d['size_y']
    layers = []
    for li, l in enumerate(d['layers']):
        c = d['frames'][0]['cels'][li]
        w, h = map(int, re.findall(r'-?\d+', c['image_size'].split('(')[1]))
        ox, oy = map(int, re.findall(r'-?\d+', c['offset']))
        im = Image.new('RGBA', (W, H))
        raw = z.read(f'image_data/frames/1/layer_{li + 1}')
        if w * h and len(raw) == w * h * 4:
            im.paste(Image.frombytes('RGBA', (w, h), raw), (ox, oy))
        op = 1.0   # (Daniel: the layer's opacity only helped him see; every painted pixel is fully recoloured)
        layers.append((np.array(im), op))
    base = layers[0][0]
    m = np.zeros((H, W), np.float32)
    for a, op in layers[1:]:
        m = np.maximum(m, (a[:, :, 3] > 0) * op)
    m *= base[:, :, 3] > 0
    return base, m


def frames(arr, n=8):
    w = arr.shape[1] // n
    return [arr[:, i * w:(i + 1) * w] for i in range(n)]


def shade_sheet(sheet, mask):
    """The colour sheet for `sheet` (RGBA array) given its mask (opacity array): grey shading, alpha = opacity."""
    rgb = sheet[:, :, :3].astype(np.float32)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    on = (mask > 0) & (sheet[:, :, 3] > 0)
    out = np.zeros(sheet.shape, np.uint8)
    if not on.any():
        return out
    ref = max(1.0, float(np.percentile(lum[on], 90)))
    s = np.clip(lum / ref, 0.25, 1.0) * 255
    for i in range(3):
        out[:, :, i] = np.where(on, s, 0)
    out[:, :, 3] = np.where(on, np.round(mask * sheet[:, :, 3]), 0).astype(np.uint8)
    return out


# --- matching a strip frame to a sheet cell ---

def _score(S, C, dx, dy):
    h, w = S.shape[:2]
    H, Wd = C.shape[:2]
    x0, y0, x1, y1 = max(0, dx), max(0, dy), min(Wd, dx + w), min(H, dy + h)
    if x1 <= x0 or y1 <= y0:
        return 0
    s, c = S[y0 - dy:y1 - dy, x0 - dx:x1 - dx], C[y0:y1, x0:x1]
    both = (s[:, :, 3] > 0) & (c[:, :, 3] > 200)
    return int((both & (np.abs(s[:, :, :3].astype(int) - c[:, :, :3].astype(int)).max(2) <= 6)).sum())


def _iou(S, C, dx, dy):
    h, w = S.shape[:2]
    H, Wd = C.shape[:2]
    a = np.zeros((H, Wd), bool)
    x0, y0, x1, y1 = max(0, dx), max(0, dy), min(Wd, dx + w), min(H, dy + h)
    if x1 <= x0 or y1 <= y0:
        return 0
    a[y0:y1, x0:x1] = S[y0 - dy:y1 - dy, x0 - dx:x1 - dx, 3] > 100
    b = C[:, :, 3] > 200
    return (a & b).sum() / max(1, (a | b).sum())


def align(S, C, fn=_score, r=(8, 14)):
    ys, xs = np.nonzero(S[:, :, 3] > 100)
    yc, xc = np.nonzero(C[:, :, 3] > 200)
    dy0, dx0 = int(yc.max() - ys.max()), int(round(xc.mean() - xs.mean()))
    best = (-1, 0, 0)
    for dy in range(dy0 - r[0], dy0 + r[0] + 1):
        for dx in range(dx0 - r[1], dx0 + r[1] + 1):
            v = fn(S, C, dx, dy)
            if v > best[0]:
                best = (v, dx, dy)
    return best[1], best[2]


def place(m, dx, dy, H, W):
    out = np.zeros((H, W), np.float32)
    h, w = m.shape
    x0, y0, x1, y1 = max(0, dx), max(0, dy), min(W, dx + w), min(H, dy + h)
    if x1 > x0 and y1 > y0:
        out[y0:y1, x0:x1] = m[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
    return out


def walk_masks(body, strips):
    """{sheet name: mask over the whole walk sheet} for the walk unit of `body`."""
    u = WALK_OF[body]
    man = json.load(open(os.path.join(WALK, 'manifest.json')))[u]
    fw, fh, pad = man['fw'], man['fh'], man.get('pad', 2)
    bodies = [s for s in man['sheets'] if s.startswith('body')]
    ref = bodies[0]   # (leather, staghide, plain Ogre, spiritweave, ornate, Rouncey leather: the strips' own look)
    refsh = np.array(Image.open(os.path.join(WALK, u, ref + '.png')).convert('RGBA'))
    offs = {}
    for row, (base, mask) in strips.items():
        if row not in ROWS:
            continue
        ri = 0 if row == 'toward' else 1
        for fi, (S, M) in enumerate(zip(frames(base), frames(mask))):
            C = refsh[ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw]
            if body == 'rider':
                k = (np.ptp(np.nonzero(C[:, :, 3] > 200)[0]) + 1) / (np.ptp(np.nonzero(S[:, :, 3] > 100)[0]) + 1)
                S2 = np.array(Image.fromarray(S).resize((round(S.shape[1] * k), round(S.shape[0] * k)), Image.NEAREST))
                M2 = np.array(Image.fromarray((M * 255).astype(np.uint8)).resize(S2.shape[1::-1], Image.NEAREST)) / 255.0
                dx, dy = align(S2, C, _iou, (12, 16))
                offs[(ri, fi)] = (M2, dx, dy)
            else:
                dx, dy = align(S, C)
                offs[(ri, fi)] = (M, dx, dy)
    out = {}
    if body == 'rider':   # (leather first: its helmet is the only steel there; chain and plate reuse its mask)
        bodies = sorted(bodies, key=lambda b: not b.endswith('_leather'))
    for b in bodies:
        sh = np.array(Image.open(os.path.join(WALK, u, b + '.png')).convert('RGBA'))
        if body == 'rider' and not b.endswith('_leather'):
            lb = b.rsplit('_', 1)[0] + '_leather'
            out[b] = (sh, out[lb][1] * (sh[:, :, 3] > 0))
            continue
        full = np.zeros(sh.shape[:2], np.float32)
        for (ri, fi), (M, dx, dy) in offs.items():
            if ('toward' if ri == 0 else 'away') not in man['sheets'][b]:
                continue
            cm = place(M, dx, dy, fh, fw)
            C = sh[ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw]
            if body == 'rider':   # (the helmet's steel only: grey-blue, not the dark visor)
                c = C[:, :, :3].astype(int)
                steel = (c.max(2) - c.min(2) < 60) & (c[:, :, 2] >= c[:, :, 0] - 4) & (c.max(2) > 70)
                grown = np.array(Image.fromarray((cm > 0).astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(7))) > 0
                cm = np.where(grown & steel & (C[:, :, 3] > 200), cm.max() if cm.max() > 0 else 0, 0)
            cm = cm * (C[:, :, 3] > 0)
            if u in ARMOR_ON_TOP and b != ref:   # (the armour stays its own colour: only pixels the plain body has)
                R = refsh[ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw]
                cm = cm * (np.abs(C.astype(int) - R.astype(int)).max(2) <= 6)
            full[ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw] = cm
        out[b] = (sh, full)
    return u, out


def follow(B0, M0, cells):
    """Masks for frames not painted (a Mage casting): the standing frame's painted part found again in each frame
    (moved to where its pixels match best), kept on pixels of the painted part's own colours."""
    on = M0 > 0
    pal = {tuple(c) for c in B0[on][:, :3].tolist()}
    ys, xs = np.nonzero(on)
    tpl = B0[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    tm = on[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    op = float(M0[on].max())
    out = []
    for C in cells:
        h, w = tm.shape
        best = (-1, 0, 0)
        for dy in range(-14, 15):
            for dx in range(-14, 15):
                y, x = ys.min() + dy, xs.min() + dx
                if y < 0 or x < 0 or y + h > C.shape[0] or x + w > C.shape[1]:
                    continue
                c = C[y:y + h, x:x + w]
                v = int((tm & (c[:, :, 3] > 200) & (np.abs(c[:, :, :3].astype(int) - tpl[:, :, :3].astype(int)).max(2) <= 6)).sum())
                if v > best[0]:
                    best = (v, dy, dx)
        reg = np.zeros(C.shape[:2], np.uint8)
        y, x = ys.min() + best[1], xs.min() + best[2]
        reg[y:y + h, x:x + w] = tm * 255
        reg = np.array(Image.fromarray(reg).filter(ImageFilter.MaxFilter(5))) > 0
        inpal = np.array([[tuple(p[:3]) in pal for p in r] for r in C.tolist()])
        out.append(np.where(reg & inpal & (C[:, :, 3] > 200), op, 0).astype(np.float32))
    return out


def unit_masks(body, strips):
    """{(race, sheet file): (sheet, mask)} for the older sheets (assets/art/units) drawn from `body`."""
    import unit_edits as E
    out = {}
    for race, name, tun in E.KINDS_OF.get(body, []):
        e = E.man(race)['images'].get(f'{name}_anim.png')
        if e is None:
            continue
        sh = np.array(Image.open(os.path.join(G, 'units', race, f'{name}_anim.png')).convert('RGBA'))
        k, fw, fh, pad = int(e['k']), int(e['fw']), int(e['fh']), int(e['pad'])
        full = np.zeros(sh.shape[:2], np.float32)
        for ri, rn in enumerate(e['rows']):
            row = {'dr': 'toward', 'ur': 'away', 'cast': 'cast'}.get(rn)
            if row not in strips:
                if rn == 'cast' and 'toward' in strips:   # (the Mages' cast row, from the standing frame)
                    cast = [sh[ri * (fh + pad):ri * (fh + pad) + fh, i * (fw + pad):i * (fw + pad) + fw][::k, ::k]
                            for i in range(int(e['frames']))]
                    ms = follow(frames(strips['toward'][0])[0], frames(strips['toward'][1])[0], cast)
                else:
                    continue
            else:
                ms = frames(strips[row][1], int(e['frames']))
            for fi, M in enumerate(ms):
                big = np.kron(M, np.ones((k, k), np.float32))[:fh, :fw]
                y, x = ri * (fh + pad), fi * (fw + pad)
                full[y:y + big.shape[0], x:x + big.shape[1]] = big
        full *= sh[:, :, 3] > 200   # (not the see-through shadow)
        out[(race, name)] = (sh, full)
    return out


# 0.42.6: walk bodies Daniel repainted in `Weapon animation layers\\<unit>\\body - walk <row>.png.pxo` (game size, one
# row of 8 frames, named layers: 'body' plus his nation-colour layers). Per row: the file and, per sheet, the layer
# to use ('*': every sheet; on an armoured sheet only where the armour leaves the plain body showing, so the colour is
# under the armour). Every pixel on a colour layer counts (not only magenta: his Ogre toward layer is shaded).
WALK_LAYERS = {
    'swamp_soldier': {
        'toward': ('swamp_soldier/body - walk toward.png.pxo', {'body_staghide': 'Nation Color Staghide',
                   'body_wyvern': 'Nation Color Wyvern', 'body_dragonbone': 'Nation Color Bone'}),
        'away': ('swamp_soldier/body - walk away.png.pxo', {'*': 'Nation color'})},
    'ogre': {
        'toward': ('ogre/body - walk toward.png.pxo', {'*': 'Nation Color'}),
        'away': ('ogre/body - walk away.png.pxo', {'*': 'Nation Color'})},
}


def read_layers(path):
    """{layer name: RGBA array} of a one-frame Pixelorama file, every layer (shown or not)."""
    z = zipfile.ZipFile(path)
    d = json.loads(z.read('data.json'))
    W, H = d['size_x'], d['size_y']
    out = {}
    for li, l in enumerate(d['layers']):
        c = d['frames'][0]['cels'][li]
        w, h = map(int, re.findall(r'-?\d+', c['image_size'].split('(')[1]))
        ox, oy = map(int, re.findall(r'-?\d+', c['offset'].split('(')[1]))
        im = np.zeros((H, W, 4), np.uint8)
        raw = z.read(f'image_data/frames/1/layer_{li + 1}')
        if w * h and len(raw) == w * h * 4:
            a = np.frombuffer(raw, np.uint8).reshape(h, w, 4)
            x0, y0, x1, y1 = max(0, ox), max(0, oy), min(W, ox + w), min(H, oy + h)
            im[y0:y1, x0:x1] = a[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
        out[l['name']] = im
    return out


def _segments(a, gap=12):
    cols = (a[:, :, 3] > 100).any(0)
    runs, x = [], 0
    while x < len(cols):
        if cols[x]:
            s0 = x
            while x < len(cols) and cols[x]:
                x += 1
            if runs and s0 - runs[-1][1] < gap:
                runs[-1] = (runs[-1][0], x)
            else:
                runs.append((s0, x))
        else:
            x += 1
    return runs


def walk_layer_masks(layers_folder):
    """{(unit, sheet): (sheet, mask)} for WALK_LAYERS (replacing what the older strips gave those sheets)."""
    man = json.load(open(os.path.join(WALK, 'manifest.json')))
    out = {}
    for u, rows in WALK_LAYERS.items():
        d = man[u]
        fw, fh, pad = d['fw'], d['fh'], d.get('pad', 2)
        bodies = [b for b in d['sheets'] if b.startswith('body')]
        sheets = {b: np.array(Image.open(os.path.join(WALK, u, b + '.png')).convert('RGBA')) for b in bodies}
        masks = {b: np.zeros(sheets[b].shape[:2], np.float32) for b in bodies}
        got = False
        for row, (f, use) in rows.items():
            p = os.path.join(layers_folder, f)
            if not os.path.exists(p):
                continue
            got = True
            L = read_layers(p)
            body = L['body']
            ri = 0 if row == 'toward' else 1
            plain = bodies[0]
            for fi, (s0, e0) in enumerate(_segments(body)[:int(d.get('frames', 8))]):
                x0, x1 = max(0, s0 - 20), min(body.shape[1], e0 + 20)
                C0 = sheets[plain][ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw]
                dx, dy = align(body[:, x0:x1], C0)
                for b in bodies:
                    name = use.get(b, use.get('*'))
                    if name is None or name not in L:
                        continue
                    m = (L[name][:, x0:x1, 3] > 0).astype(np.float32)
                    cm = place(m, dx, dy, fh, fw)
                    C = sheets[b][ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw]
                    cm *= C[:, :, 3] > 0
                    if '*' in use and not b.endswith('_staghide'):   # (under the armour: where the plain body shows)
                        R = sheets[b.rsplit('_', 1)[0] + '_staghide'][ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw]
                        cm *= np.abs(C.astype(int) - R.astype(int)).max(2) <= 6
                    masks[b][ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw] = cm
        if got:
            for b in bodies:
                out[(u, b)] = (sheets[b], masks[b])
    return out


def own_layers(layers_folder):
    """{(unit, sheet): (sheet, mask)} for OWN_LAYER sheets found in Daniel's Weapon animation layers folder."""
    out = {}
    man = json.load(open(os.path.join(WALK, 'manifest.json')))
    for (u, b), pat in OWN_LAYER.items():
        d = man[u]
        fw, fh, pad = d['fw'], d['fh'], d.get('pad', 2)
        sh = np.array(Image.open(os.path.join(WALK, u, b + '.png')).convert('RGBA'))
        full = np.zeros(sh.shape[:2], np.float32)
        hit = False
        for ri, row in enumerate(['toward', 'away']):
            p = os.path.join(layers_folder, pat.format(row=row))
            if not os.path.exists(p):
                continue
            base, m = read_pxo(p)
            hit = True
            for fi, (S, M) in enumerate(zip(frames(base), frames(m))):
                C = sh[ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw]
                dx, dy = align(S, C)
                full[ri * (fh + pad):ri * (fh + pad) + fh, fi * (fw + pad):fi * (fw + pad) + fw] = place(M, dx, dy, fh, fw) * (C[:, :, 3] > 0)
        if hit:
            out[(u, b)] = (sh, full)
    return out


def main(folder, layers_folder=None):
    done = []
    for body in sorted(os.listdir(folder)):
        strips = {}
        for row in list(ROWS) + ['cast']:   # (0.42.5: Daniel painted the Mages' cast rows too)
            p = os.path.join(folder, body, f'walk {row}.png.pxo' if row != 'cast' else 'cast.png.pxo')
            if os.path.exists(p):
                base, m = read_pxo(p)
                if m.any():
                    strips[row] = (base, m)
        if not strips:
            continue
        if body in WALK_OF:
            u, sheets = walk_masks(body, strips)
            for b, (sh, m) in sheets.items():
                Image.fromarray(shade_sheet(sh, m)).save(os.path.join(WALK, u, f'nc_{b}.png'))
                done.append(f'walk/{u}/nc_{b}.png')
        for (race, name), (sh, m) in unit_masks(body, strips).items():
            Image.fromarray(shade_sheet(sh, m)).save(os.path.join(G, 'units', race, f'{name}_anim_nc.png'))
            done.append(f'units/{race}/{name}_anim_nc.png')
    if layers_folder:
        for (u, b), (sh, m) in walk_layer_masks(layers_folder).items():
            Image.fromarray(shade_sheet(sh, m)).save(os.path.join(WALK, u, f'nc_{b}.png'))
            done.append(f'walk/{u}/nc_{b}.png (repainted walk)')
        for (u, b), (sh, m) in own_layers(layers_folder).items():
            Image.fromarray(shade_sheet(sh, m)).save(os.path.join(WALK, u, f'nc_{b}.png'))
            done.append(f'walk/{u}/nc_{b}.png (its own layer)')
    print(len(done), 'colour sheets')
    for d in done:
        print(' ', d)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)

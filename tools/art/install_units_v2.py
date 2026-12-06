# Units v2 (2026-12-03): Daniel's Retro Diffusion sheets -> game sprite sheets + the usual 8 facing pictures.
# Stage 1 (prep): each body's rows cut into frames, mirrored where drawn facing left, glitches fixed, halved to game
# size, colours snapped to the body's own palette, feet on one line and the upper body centred.
# Stage 2 (kinds): each unit kind = a body + its weapon(s) (placed in the fist per frame) + tunic recolour.
# Stage 3 (write): one sheet per kind (rows: walk down-right, walk up-right, [hammer | cast]), d0..d7 stills, casts.
import glob, re, sys, os, json, math
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import unitlib as U

UA = '/home/claude/ua'                                                     # selected-images-2026-12-03T23-09-55.zip
TEST = '/mnt/user-data/uploads/Realmlings/Realmlings pixel art/Test'       # the Realmling soldier test
G = '/home/claude/realmlings-godot/assets/art'
ZF = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(UA + '/*.png')}
TF = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(TEST + '/A_leather*.png')}
zimg = lambda i: Image.open(ZF[i]).convert('RGBA')
timg = lambda i: Image.open(TF[i]).convert('RGBA')
WEAPON = {'sling': 139, 'crossbow': 140, 'club': 141, 'bow': 142, 'sword': 143, 'spear': 144, 'axe': 145}

# row spec: (source, sheet number, options). options: mirror, keep (frame order), replace {frame: frame}, clean (frames to
# strip of loose bits), teeth (paint out flickering teeth)
BODIES = {
    'realm_soldier': dict(skin='human', arm_end=False, rows={'dr': ('t', 10, {}), 'ur': ('t', 8, {'mirror': True})}),
    'swamp_soldier': dict(skin='goblin', arm_end=True, rows={'dr': ('z', 130, {'teeth': True}), 'ur': ('z', 128, {})}),
    'wood_soldier': dict(skin='elf', arm_end=True, rows={'dr': ('z', 119, {}), 'ur': ('z', 121, {'keep': [0, 1, 2, 3, 0, 1, 2, 3]})}),
    'realm_mason': dict(rows={'dr': ('z', 112, {}), 'ur': ('z', 108, {}), 'hammer': ('z', 104, {'mirror': True})}),
    'swamp_mason': dict(rows={'dr': ('z', 99, {}), 'ur': ('z', 95, {}), 'hammer': ('z', 97, {})}),
    'wood_mason': dict(mirror_rows=['dr'], rows={'dr': ('z', 88, {'mirror': True}), 'ur': ('z', 90, {'keep': [0, 1, 2, 3, 0, 1, 2, 3]}),
                             'hammer': ('z', 86, {'mirror': True, 'clean': [5, 6, 7]})}),
    'realm_mage': dict(rows={'dr': ('z', 81, {}), 'ur': ('z', 79, {'staff_from': {6: 5, 7: 5}}), 'cast': ('z', 77, {})}),
    'swamp_mage': dict(rows={'dr': ('z', 72, {}), 'ur': ('z', 68, {}), 'cast': ('z', 70, {})}),
    'wood_mage': dict(rows={'dr': ('z', 63, {}), 'ur': ('z', 59, {}), 'cast': ('z', 61, {})}),
    'realm_pioneer': dict(rows={'dr': ('z', 53, {}), 'ur': ('z', 51, {})}),
    'swamp_pioneer': dict(rows={'dr': ('z', 46, {}), 'ur': ('z', 44, {})}),
    'wood_pioneer': dict(rows={'dr': ('z', 38, {}), 'ur': ('z', 36, {})}),
    'rider': dict(skin='human', arm_end=False, band=(0.15, 0.55), rows={'dr': ('z', 31, {}), 'ur': ('z', 29, {'mirror': True})}),
    'ogre': dict(skin='goblin', arm_end=True, dr_angle=-140, rows={'dr': ('z', 22, {}), 'ur': ('z', 18, {})}),
    'champion': dict(skin='metal', arm_end=True, ur_hand='left', dr_angle=-140, mirror_rows=['ur'], rows={'dr': ('z', 13, {}), 'ur': ('z', 11, {})}),   # (2026-12-06: its walk away faces left: the game flips it)
    'elemental': dict(glide=True, rows={'dr': ('z', 6, {}), 'ur': ('z', 4, {})}),
}


def no_teeth(f):
    px = f.load(); top = f.getbbox()[1]; H = f.height
    for y in range(top, top + (H - top) // 2):
        for x in range(f.width):
            r, g, b, a = px[x, y]
            if a > 128 and min(r, g, b) > 185:
                nb = [px[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                      if 0 <= x + dx < f.width and 0 <= y + dy < H and px[x + dx, y + dy][3] > 128 and min(px[x + dx, y + dy][:3]) <= 185]
                if nb: px[x, y] = min(nb, key=lambda c: sum(c[:3]))
    return f


def staff_pixels(f):
    """Brown wood pixels in the outer quarter of the frame (a staff held at the side)."""
    px = f.load(); b = f.getbbox(); n = 0
    for y in range(b[1], b[3]):
        for x in list(range(b[0], b[0] + (b[2] - b[0]) // 4)) + list(range(b[2] - (b[2] - b[0]) // 4, b[2])):
            r, g, bb, a = px[x, y]
            if a > 128 and r > g > bb and r - bb > 40 and r < 200: n += 1
    return n


def prep_row(spec):
    src, idx, opt = spec
    sheet = timg(idx) if src == 't' else zimg(idx)
    fr = U.frames(sheet, 4, 2)
    if opt.get('mirror'):
        fr = [f.transpose(Image.FLIP_LEFT_RIGHT) for f in fr]
    if opt.get('keep'):
        fr = [fr[i] for i in opt['keep']]
    for i in opt.get('clean', []):
        fr[i] = U.keep_largest(fr[i], near=4)
    return fr


# 2026-12-04: the sheets are kept at their full size (RES = 2: the art model's frames are real detail, not doubled
# pixels). The fists are still found on a half-size copy (the hand finders' distances are tuned to it) and placed
# on the full frames at twice the scale.
RES = 2


def prep_body(name):
    """(full rows, half rows): {row: [[frame, upper-body centre x, ground y]]}; the full frames are what is drawn."""
    cfg = BODIES[name]
    raw = {row: prep_row(spec) for row, spec in cfg['rows'].items()}
    snap = U.Snapper(U.palette([f for fr in raw.values() for f in fr], 3))
    rows, halves = {}, {}
    for row, fr in raw.items():
        out, hout = [], []
        for f in fr:
            h = snap(U.halve(f))
            full = snap(U.solid(f)) if RES == 2 else h
            if cfg['rows'][row][2].get('teeth'):
                h = no_teeth(h); full = no_teeth(full)
            h = U.drop_specks(h, 3)
            if RES == 2:
                full = U.drop_specks(full, 12)
            cx, gy = U.body_info(h)
            hout.append([h, cx, gy])
            if RES == 2:
                cxf, gyf = U.body_info(full)
                out.append([full, cxf, gyf])
        for dst, src in cfg['rows'][row][2].get('staff_from', {}).items():
            hout[dst][0] = with_staff(hout[dst], hout[src])
            if RES == 2:
                out[dst][0] = with_staff(out[dst], out[src])
        halves[row] = hout
        rows[row] = out if RES == 2 else hout
    return rows, halves


def robe(c):
    r, g, b, a = c
    return a > 128 and b > r + 20 and b > g


def with_staff(dst, src):
    """dst's frame with the staff (everything left of the robe, row by row) copied in from src, lined up on the body."""
    (fd, cxd, gyd), (fs, cxs, gys) = dst, src
    out = fd.copy(); ps = fs.load(); po = out.load()
    dx, dy = int(round(cxd - cxs)), gyd - gys
    for y in range(fs.height):
        xs = [x for x in range(fs.width) if robe(ps[x, y])]
        if not xs: continue
        for x in range(0, min(xs) - 1):
            if ps[x, y][3] > 128 and 0 <= x + dx < out.width and 0 <= y + dy < out.height:
                po[x + dx, y + dy] = ps[x, y]
    return out


# ---------------- stage 2: unit kinds ----------------
# (race, file base, id, body, weapons (main hand, then off hand), tunic, weapon scale, sibling for the old world size)
R, S, W = 'realm', 'swamp', 'wood'
KINDS = [
    (R, 'd_sword', 'd-sword', 'realm_soldier', ['sword'], None, 1, None),
    (R, 'd_spear', 'd-spear', 'realm_soldier', ['spear'], None, 1, None),
    (R, 'd_club', 'd-club', 'realm_soldier', ['club'], None, 1, None),
    (R, 'd_axe', 'd-axe', 'realm_soldier', ['axe'], None, 1, 'd_sword'),
    (R, 'rng_realm', 'rng-realm', 'realm_soldier', ['crossbow'], 'light', 1, None),
    (R, 'd_rider', 'd-rider', 'rider', ['spear'], None, 1, None),
    (R, 'mage_a', 'mage:A', 'realm_mage', [], None, 1, None),
    (R, 'mason_a', 'mason:A', 'realm_mason', [], None, 1, None),
    (R, 'pioneer_b', 'pioneer:B', 'realm_pioneer', [], None, 1, None),
    (R, 'thug_a', 'thug:A', 'swamp_soldier', [], 'dark', 1, None),
    (S, 'd_sw_axe', 'd-sw-axe', 'swamp_soldier', ['axe'], None, 1, None),
    (S, 'd_sw_club', 'd-sw-club', 'swamp_soldier', ['club'], None, 1, None),
    (S, 'd_sw_spear', 'd-sw-spear', 'swamp_soldier', ['spear'], None, 1, None),
    (S, 'd_sw_sword', 'd-sw-sword', 'swamp_soldier', ['sword'], None, 1, 'd_sw_axe'),
    (S, 'd_sw_axe_dw', 'd-sw-axe-dw', 'swamp_soldier', ['axe', 'axe'], None, 1, None),
    (S, 'd_sw_club_dw', 'd-sw-club-dw', 'swamp_soldier', ['club', 'club'], None, 1, None),
    (S, 'd_sw_spear_dw', 'd-sw-spear-dw', 'swamp_soldier', ['spear', 'spear'], None, 1, None),
    (S, 'd_sw_sword_dw', 'd-sw-sword-dw', 'swamp_soldier', ['sword', 'sword'], None, 1, 'd_sw_axe_dw'),
    (S, 'rng_swamp', 'rng-swamp', 'swamp_soldier', ['sling'], 'light', 1, None),   # (2026-12-04: the Slinger, with a sling)
    (S, 'thug_a', 'thug:A', 'swamp_soldier', [], 'dark', 1, None),
    (S, 'd_sw_ogre', 'd-sw-ogre', 'ogre', ['club'], None, 2, None),
    (S, 'd_sw_ogre_friesian', 'd-sw-ogre-friesian', 'ogre', ['club'], 'ogre_red', 2, 'd_sw_ogre'),       # Bloodknuckle Ogre: red, like its picture
    (S, 'd_sw_ogre_percheron', 'd-sw-ogre-percheron', 'ogre', ['club'], 'ogre_blue', 2, 'd_sw_ogre'),     # Leviathan Ogre: blue
    (S, 'mage_a', 'mage:A', 'swamp_mage', [], None, 1, None),
    (S, 'mason_a', 'mason:A', 'swamp_mason', [], None, 1, None),
    (S, 'pioneer_b', 'pioneer:B', 'swamp_pioneer', [], None, 1, None),
    (W, 'd_wd_sword', 'd-wd-sword', 'wood_soldier', ['sword'], None, 1, None),
    (W, 'd_wd_spear', 'd-wd-spear', 'wood_soldier', ['spear'], None, 1, None),
    (W, 'd_wd_club', 'd-wd-club', 'wood_soldier', ['club'], None, 1, None),
    (W, 'd_wd_axe', 'd-wd-axe', 'wood_soldier', ['axe'], None, 1, 'd_wd_sword'),
    (W, 'rng_wood', 'rng-wood', 'wood_soldier', ['bow'], 'light_green', 1, None),
    (W, 'd_wd_champ', 'd-wd-champ', 'champion', ['sword'], None, 2, None),
    (W, 'mage_a', 'mage:A', 'wood_mage', [], None, 1, None),
    (W, 'mason_a', 'mason:A', 'wood_mason', [], None, 1, None),
    (W, 'pioneer_b', 'pioneer:B', 'wood_pioneer', [], None, 1, None),
    (W, 'wd_elem', 'wd-elem', 'elemental', [], None, 1, None),
]
_bodies = {}


def body(name):
    if name not in _bodies:
        _bodies[name] = prep_body(name)
    return _bodies[name][0]


def body_half(name):
    body(name)
    return _bodies[name][1]


def make_kind(bname, weapons, tun, wscale, look=0):
    """{row: [(image, cx, gy)]} for a kind: the body's frames (recoloured, the vest in its armor's colour), weapons placed in the fists."""
    cfg = BODIES[bname]; rows = body(bname); halves = body_half(bname); out = {}
    for row, fr in rows.items():
        fr = [[U.armor(U.tunic(f, tun) if tun else f, bname, look), cx, gy] for f, cx, gy in fr]
        if weapons and row in ('dr', 'ur'):
            skin = U.SKIN[cfg['skin']]; band = cfg.get('band', (0.42, 0.78))
            main = 'left' if row == 'dr' else cfg.get('ur_hand', 'right')
            off = 'right' if main == 'left' else 'left'
            seq = [f[0] for f in halves[row]]          # (the hands are found at half size)
            up_ = lambda g: (((g[0][0] + 0.5) * RES - 0.5, (g[0][1] + 0.5) * RES - 0.5),
                             [(x * RES + i, y * RES + j) for x, y in g[1] for i in range(RES) for j in range(RES)])
            fm = [up_(g) for g in U.fists(seq, main, skin, cfg['arm_end'], band)]
            fo = [up_(g) for g in U.fists(seq, off, skin, cfg['arm_end'], band)] if len(weapons) > 1 else None
            xs = [g[0][0] for g in fm]
            span = max(xs) - min(xs) or 1
            back = [((max(xs) - x) / span) if main == 'right' else 0.0 for x in xs]      # 1 = the hand fully back (walking away)
            new = []
            for t, (f, cx, gy) in enumerate(fr):
                pose = dict(U.POSE[row][weapons[0]])
                if row == 'dr' and cfg.get('dr_angle') is not None:     # big weapons hang down-forward
                    pose['angle'] = cfg['dr_angle']
                if row == 'ur' and main == 'left':     # (a hand on the near side walking away: lean it the other way)
                    pose['angle'] = -pose['angle']; pose['mirror'] = not pose.get('mirror', False)
                img, (dx, dy) = U.place(f, Image.open(ZF[WEAPON[weapons[0]]]).convert('RGBA'), weapons[0], fm[t], back[t], pose, wscale * RES, RES)
                if fo:
                    (lx, ly), lb = fo[t]
                    img, (dx2, dy2) = U.place(img, Image.open(ZF[WEAPON[weapons[1]]]).convert('RGBA'), weapons[1],
                                              ((lx + dx, ly + dy), [(x + dx, y + dy) for x, y in lb]), 0.0, U.left_pose(row, weapons[1]), wscale * RES, RES)
                    dx += dx2; dy += dy2
                new.append([img, cx + dx, gy + dy])
            fr = new
        out[row] = fr
    return out


# 2026-12-04: the weapons are drawn by the game (from assets/art/weapons/, which Daniel edits): the sheets hold the
# bare body, and the manifest says where each fist is in every frame (tools/art/weapons_seed.py made the folder).
OLD_TO_NEW = {'sword': 'shortsword', 'axe': 'handaxe', 'club': 'club', 'spear': 'spear', 'bow': 'bow', 'crossbow': 'crossbow', 'sling': 'sling'}


def kind_fists(bname):
    """{row: (main side, [((x, y), fingers)], [((x, y), fingers)] off hand, [back])} in the body frames' pixels, or None."""
    cfg = BODIES[bname]
    if 'skin' not in cfg:
        return None
    halves = body_half(bname); skin = U.SKIN[cfg['skin']]; band = cfg.get('band', (0.42, 0.78)); out = {}
    up_ = lambda g: (((g[0][0] + 0.5) * RES - 0.5, (g[0][1] + 0.5) * RES - 0.5),
                     [(x * RES + i, y * RES + j) for x, y in g[1] for i in range(RES) for j in range(RES)])
    for row in ('dr', 'ur'):
        seq = [f[0] for f in halves[row]]
        main = 'left' if row == 'dr' else cfg.get('ur_hand', 'right')
        off = 'right' if main == 'left' else 'left'
        fm = [up_(g) for g in U.fists(seq, main, skin, cfg['arm_end'], band)]
        try:
            fo = [up_(g) for g in U.fists(seq, off, skin, cfg['arm_end'], band)]
        except Exception:
            fo = None
        xs = [g[0][0] for g in fm]
        span = max(xs) - min(xs) or 1
        back = [((max(xs) - x) / span) if main == 'right' else 0.0 for x in xs]
        out[row] = (main, fm, fo, back)
    return out


# ---------------- stage 3: write ----------------
def load_man(d):
    return json.load(open(f'{G}/{d}/manifest.json'))


def save_man(d, m):
    json.dump(m, open(f'{G}/{d}/manifest.json', 'w'), indent=1)


def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST) if k > 1 else im


_old_h = {}


def old_world_height(d, name):
    """Height on the map (world units) of the kind's old art, read from git (the files here get overwritten)."""
    import subprocess, io
    key = f'{d}/{name}'
    if key not in _old_h:
        rev = os.environ.get('UNITS_OLD_REV', '97defea')        # the last commit before Units v2
        man = json.loads(subprocess.check_output(['git', '-C', os.path.dirname(G.rstrip('/')).rsplit('/assets', 1)[0] if False else G[:-len('/assets/art')],
                                                  'show', f'{rev}:assets/art/{d}/manifest.json']))['images']
        im = Image.open(io.BytesIO(subprocess.check_output(['git', '-C', G[:-len('/assets/art')], 'show', f'{rev}:assets/art/{d}/{name}_d0.png']))).convert('RGBA')
        ob = im.getchannel('A').point(lambda v: 255 if v > 150 else 0).getbbox()
        _old_h[key] = (ob[3] - ob[1]) / man[f'{name}_d0.png']['scale']
    return _old_h[key]


# size on the map: soldier bodies (any weapon) share their race's club soldier's height; the Rider and Champion take
# their race's soldier pixel size; the rest keep their own old height (nothing held above the head)
SOLDIER_REF = {'realm': ('realm_soldier', 'd_club'), 'swamp': ('swamp_soldier', 'd_sw_club'), 'wood': ('wood_soldier', 'd_wd_club')}


def px_per_world(race, name, bname, sib):
    sb, sk = SOLDIER_REF[race]
    soldier_px = (lambda f: f.getbbox()[3] - f.getbbox()[1])(body(sb)['dr'][0][0]) / old_world_height(f'units/{race}', sk)
    if bname in (sb, 'rider', 'champion') or (bname == 'swamp_soldier'):
        return soldier_px
    f = body(bname)['dr'][0][0]
    if bname.endswith('_pioneer'):     # (2026-12-04: Wayfinders, Striders and Scouts stand as tall as their race's Mason)
        mb = race + '_mason'
        m = body(mb)['dr'][0][0]
        mason_world = (m.getbbox()[3] - m.getbbox()[1]) / px_per_world(race, 'mason_a', mb, None)
        return (f.getbbox()[3] - f.getbbox()[1]) / mason_world
    return (f.getbbox()[3] - f.getbbox()[1]) / old_world_height(f'units/{race}', sib or name)


ROW_ORDER = ['dr', 'ur', 'hammer', 'cast']
DIR_SRC = {'d0': ('dr', False), 'd7': ('dr', False), 'd6': ('dr', False), 'd5': ('ur', False), 'd4': ('ur', False),
           'd3': ('ur', True), 'd2': ('dr', True), 'd1': ('dr', True)}
written = []


def armored_kind(name, bname):
    """Kinds whose vest shows their armor: the Armory's soldiers and Rangers (not the Thug, Riders, Ogres, Champions)."""
    return bname in U.ARMOR_COL and (name.startswith('d_') or name.startswith('rng_'))


def write_kind(race, name, kid, bname, weapons, tun, wscale, sib, man_cache, look=0):
    """Writes <name>_anim.png and <name>_d0..d7.png; with a look, the armor copies <name>_anim_a1.png, <name>_d0_a1.png ..."""
    sfx = f'_a{look}' if look else ''
    rows = make_kind(bname, [], tun, wscale, look)          # the sheet: the bare body (the game draws the weapons)
    rows_w = make_kind(bname, weapons, tun, wscale, look)    # the stills: with the kind's own weapon (battles, portraits)
    allf = [f for r in rows.values() for f in r]
    L = max(int(math.ceil(f[1])) for f in allf) + 2
    Rr = max(f[0].width - int(f[1]) for f in allf) + 2
    T = max(f[2] for f in allf) + 1
    B = max(max(0, f[0].height - f[2]) for f in allf) + 4
    fw, fh = L + Rr, T + B
    ax, ay = L, T
    stand = body(bname)['dr'][0][0]
    sb = stand.getbbox()
    rx = max(4, round((sb[2] - sb[0]) * 0.34))
    # world size: the same height on the map as the old art of this kind (or its sibling)
    d = f'units/{race}'
    px_per_w = px_per_world(race, name, bname, sib)
    k = max(1, min(6, math.ceil(3.0 / px_per_w)))
    scale = round(px_per_w * k, 4)

    def cell(f, cx, gy, mirror=False):
        c = Image.new('RGBA', (fw, fh), (0, 0, 0, 0)); c.alpha_composite(f, (int(round(ax - cx)), ay - gy))
        c = U.shadow(c, ax, ay, rx)
        return c.transpose(Image.FLIP_LEFT_RIGHT) if mirror else c

    names = [r for r in ROW_ORDER if r in rows]
    pad = 2
    sheet = Image.new('RGBA', ((fw + pad) * 8, (fh + pad) * len(names)), (0, 0, 0, 0))
    hands = Image.new('RGBA', sheet.size, (0, 0, 0, 0))
    hold = {}
    fists = kind_fists(bname) if weapons or bname in U.ARMOR_COL or bname in ('ogre', 'champion', 'rider') else None
    for ri, rn in enumerate(names):
        for i, (f, cx, gy) in enumerate(rows[rn]):
            sheet.alpha_composite(cell(f, cx, gy), (i * (fw + pad), ri * (fh + pad)))
            if fists and rn in fists:
                main, fm, fo, back = fists[rn]
                ox, oy = int(round(ax - cx)), ay - gy
                h = hold.setdefault(rn, {'main': main, 'm': [], 'o': []})
                (mx, my), blob = fm[i]
                h['m'].append([round(((mx + ox) * k + k / 2), 1), round(((my + oy) * k + k / 2), 1), round(back[i], 3)])
                if fo:
                    (lx, ly), _ = fo[i]
                    h['o'].append([round(((lx + ox) * k + k / 2), 1), round(((ly + oy) * k + k / 2), 1)])
                pf = f.load(); hp = hands.load()
                for x, y in blob:     # (the fingers, drawn again over the weapon's handle)
                    X, Y = x + ox + i * (fw + pad), y + oy + ri * (fh + pad)
                    if 0 <= x < f.width and 0 <= y < f.height and 0 <= X < hands.width and 0 <= Y < hands.height and pf[x, y][3] > 128:
                        hp[X, Y] = pf[x, y]
    man = man_cache.setdefault(d, load_man(d))
    ent = {'id': kid, 'anim': True, 'fw': fw * k, 'fh': fh * k, 'pad': pad * k, 'frames': 8, 'rows': names,
           'ax': ax * k + k / 2, 'ay': ay * k + k / 2, 'scale': scale, 'pixel': True, 'k': k}
    if BODIES[bname].get('glide'):
        ent['glide'] = True
    if BODIES[bname].get('mirror_rows'):
        ent['mirror_rows'] = BODIES[bname]['mirror_rows']
    if hold:
        ent.update({'hold': hold, 'wscale': wscale, 'weapons': [OLD_TO_NEW.get(w, w) for w in weapons]})
        if BODIES[bname].get('dr_angle') is not None:
            ent['dr_angle'] = BODIES[bname]['dr_angle']
        if not look:
            up(hands, k).save(f'{G}/{d}/{name}_hands.png'); man['images'][f'{name}_hands.png'] = {'id': kid, 'w': hands.width * k, 'h': hands.height * k, 'ax': 0, 'ay': 0, 'scale': scale}
            written.append(f'{d}/{name}_hands.png')
    up(sheet, k).save(f'{G}/{d}/{name}_anim{sfx}.png'); man['images'][f'{name}_anim{sfx}.png'] = ent; written.append(f'{d}/{name}_anim{sfx}.png')
    rows = rows_w
    allf = [f for r in rows.values() for f in r]   # (the stills' own canvas: the weapon may reach further)
    L = max(int(math.ceil(f[1])) for f in allf) + 2
    Rr = max(f[0].width - int(f[1]) for f in allf) + 2
    T = max(f[2] for f in allf) + 1
    B = max(max(0, f[0].height - f[2]) for f in allf) + 4
    fw, fh = L + Rr, T + B
    ax, ay = L, T
    # the 8 facing stills (first frame of each row; the left ones mirrored)
    casts = [] if look else sorted({n.split('_cast_')[1].rsplit('_', 1)[0] for n in man['images'] if n.startswith(name + '_cast_')})
    for dn, (rn, mir) in DIR_SRC.items():
        f, cx, gy = rows[rn][0]
        c = cell(f, cx, gy, mir)
        e0 = man['images'].get(f'{name}_{dn}.png', {}) if not look else {}
        e = {k2: e0[k2] for k2 in ('id', 'dir', 'th') if k2 in e0}
        e.setdefault('id', kid); e.setdefault('dir', dn); e.setdefault('th', {'d0': 0, 'd1': -0.7854, 'd2': -1.5708, 'd3': -2.3562, 'd4': 3.1416, 'd5': 2.3562, 'd6': 1.5708, 'd7': 0.7854}[dn])
        e.update({'w': fw * k, 'h': fh * k, 'ax': ((fw - ax) if mir else ax) * k + k / 2, 'ay': ay * k + k / 2, 'scale': scale, 'pixel': True})
        up(c, k).save(f'{G}/{d}/{name}_{dn}{sfx}.png'); man['images'][f'{name}_{dn}{sfx}.png'] = e; written.append(f'{d}/{name}_{dn}{sfx}.png')
        for sc in casts:
            cn = f'{name}_cast_{sc}_{dn}.png'
            up(U.cast_glow(c, U.SCHOOL[sc]), k).save(f'{G}/{d}/{cn}')
            man['images'][cn] = dict(e, **{k2: man['images'][cn][k2] for k2 in ('id', 'dir', 'th') if k2 in man['images'][cn]}); written.append(f'{d}/{cn}')
    return rows, (fw, fh, ax, ay, k, scale)


def write_monster_elem(man_cache):
    """The summoned Grand Elemental (a monster: side views d6/d2) from the new one's first frame."""
    f, cx, gy = body('elemental')['dr'][0]
    d = 'units/common'; man = man_cache.setdefault(d, load_man(d))
    oi = Image.open(f'{G}/{d}/monster_wd_elem_d6.png').convert('RGBA'); oe = man['images']['monster_wd_elem_d6.png']
    ob = oi.getchannel('A').point(lambda v: 255 if v > 150 else 0).getbbox()
    fb = f.getbbox(); fig = f.crop(fb)
    px = fig.height / ((ob[3] - ob[1]) / oe['scale']); k = max(1, min(6, math.ceil(3.0 / px)))
    rx = max(6, round(fig.width * 0.3))
    for dn, mir in (('d6', False), ('d2', True)):
        f2 = fig.transpose(Image.FLIP_LEFT_RIGHT) if mir else fig
        can = Image.new('RGBA', (fig.width + 8, fig.height + 6), (0, 0, 0, 0)); can.alpha_composite(f2, (4, 1))
        ax, ay = can.width / 2, fig.height
        can = U.shadow(can, ax, ay, rx)
        e = {k2: v for k2, v in man['images'][f'monster_wd_elem_{dn}.png'].items() if k2 not in ('w', 'h', 'ax', 'ay', 'scale')}
        e.update({'w': can.width * k, 'h': can.height * k, 'ax': ax * k + k / 2, 'ay': ay * k + k / 2, 'scale': round(px * k, 4), 'pixel': True})
        up(can, k).save(f'{G}/{d}/monster_wd_elem_{dn}.png'); man['images'][f'monster_wd_elem_{dn}.png'] = e; written.append(f'{d}/monster_wd_elem_{dn}.png')


if __name__ == '__main__' and len(sys.argv) > 1 and sys.argv[1] == 'install':
    mc = {}
    info = {}
    for kd in KINDS:
        rows, inf = write_kind(*kd, mc)
        info[f'{kd[0]}/{kd[1]}'] = inf
        print(kd[0], kd[1], 'frame', inf[0], 'x', inf[1], 'k', inf[4], 'scale', inf[5])
        if armored_kind(kd[1], kd[3]):
            for lk in (1, 2):
                write_kind(*kd, mc, look=lk)
    write_monster_elem(mc)
    for d, m in mc.items():
        save_man(d, m)
    print('written', len(written))

if __name__ == '__main__' and len(sys.argv) > 1 and sys.argv[1] == 'armor':     # only the armor copies
    mc = {}
    for kd in KINDS:
        if armored_kind(kd[1], kd[3]):
            for lk in (1, 2):
                write_kind(*kd, mc, look=lk)
    for d, m in mc.items():
        save_man(d, m)
    print('written', len(written))

if __name__ == '__main__' and len(sys.argv) > 1 and sys.argv[1] == 'preview':
    from PIL import ImageDraw
    names = sys.argv[2:] or list(BODIES)
    for name in names:
        rows = prep_body(name)
        # stabilised preview: feet on one line, body centred
        allf = [f for r in rows.values() for f in r]
        L = max(int(f[1]) for f in allf) + 2; R = max(f[0].width - int(f[1]) for f in allf) + 2
        T = max(f[2] for f in allf) + 2
        CW, CH = L + R, T + 4
        Z = 2
        can = Image.new('RGBA', (CW * 8 * Z, CH * len(rows) * Z + 14 * len(rows)), (118, 150, 96, 255)); d = ImageDraw.Draw(can)
        for ri, (row, fr) in enumerate(rows.items()):
            y0 = ri * (CH * Z + 14)
            d.text((2, y0), f'{name} {row}', fill=(255, 255, 0, 255))
            for i, (f, cx, gy) in enumerate(fr):
                c = Image.new('RGBA', (CW, CH), (0, 0, 0, 0)); c.alpha_composite(f, (int(round(L - cx)), T - gy))
                can.alpha_composite(c.resize((CW * Z, CH * Z), Image.NEAREST), (i * CW * Z, y0 + 12))
        can.save(f'/home/claude/out/prep_{name}.png')
        print(name, {r: (fr[0][0].size, round(max(f[2] for f in fr) - min(f[0].getbbox()[1] for f in fr))) for r, fr in rows.items()},
              BODIES[name]['rows'].get('ur', (0, 0, {}))[2].get('_staff_counts', ''))

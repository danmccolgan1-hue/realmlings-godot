"""2026-12-06: Daniel edits the units' animations himself, one folder per body (several units share a body: every
Realmling soldier is the same man with another weapon in his fist and another tunic).

  python3 tools/art/unit_edits.py export <folder>
      Writes <folder>/<body>/<row>.png: one strip per animation row (8 frames side by side, every frame the same size,
      the feet on the same line in every frame), cut from the game's own sheets, plus <folder>/README.txt.
      Rows: "walk toward" (down-right), "walk away" (up-right), "hammer" (Masons), "cast" (Mages). The left-facing
      walks are these mirrored by the game. No shadow and no weapon: the game adds both.

  python3 tools/art/unit_edits.py install <folder> [body ...]
      Reads the strips back (all bodies, or the ones named) and rebuilds every unit that uses each body: its sheet
      (with the tunic recolour and its shadow), the armor-colour copies, the fingers drawn over a weapon's handle and
      where each fist is in every frame (found again on the edited frames). Each sheet keeps its size and anchor, so
      nothing moves on the map. The 8 still pictures (battles, portraits) are left as they are.
"""
import json, os, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import unitlib as U
import install_units_v2 as I

G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art')
ROW_NAME = {'dr': 'walk toward', 'ur': 'walk away', 'hammer': 'hammer', 'cast': 'cast'}

# each body's kinds (from the installer's list): [(race, file name, tunic)]
KINDS_OF = {}
for race, name, kid, bname, weapons, tun, wscale, sib in I.KINDS:
    KINDS_OF.setdefault(bname, []).append((race, name, tun))
# the kind each body is cut from: one with no tunic recolour
SOURCE = {b: next((k for k in ks if k[2] is None), ks[0]) for b, ks in KINDS_OF.items()}


def man(race):
    return json.load(open(os.path.join(G, 'units', race, 'manifest.json')))


def cells(race, name):
    """{row: [cell images at art size]} and the sheet entry, from <name>_anim.png (each cell undone from its k)."""
    e = man(race)['images'][f'{name}_anim.png']
    sh = Image.open(os.path.join(G, 'units', race, f'{name}_anim.png')).convert('RGBA')
    k = int(e['k']); fw, fh, pad = int(e['fw']), int(e['fh']), int(e['pad'])
    out = {}
    for ri, rn in enumerate(e['rows']):
        fr = []
        for i in range(int(e['frames'])):
            c = sh.crop((i * (fw + pad), ri * (fh + pad), i * (fw + pad) + fw, ri * (fh + pad) + fh))
            fr.append(c.resize((fw // k, fh // k), Image.NEAREST))
        out[rn] = fr
    return out, e


def no_shadow(im):
    return U.solid(im)   # (the shadow is see-through; the body is not)


def export(folder):
    os.makedirs(folder, exist_ok=True)
    lines = [__doc__.split('\n\n')[0], '',
             'Each strip: 8 frames side by side, all the same size (given below); edit the pixels in place and keep the',
             'frame size and the feet where they are. When you are done, ask Claude to install your unit animation edits.', '']
    for bname, (race, name, tun) in sorted(SOURCE.items()):
        rows, e = cells(race, name)
        d = os.path.join(folder, bname)
        os.makedirs(d, exist_ok=True)
        w, h = rows[e['rows'][0]][0].size
        for rn, fr in rows.items():
            strip = Image.new('RGBA', (w * len(fr), h), (0, 0, 0, 0))
            for i, c in enumerate(fr):
                strip.alpha_composite(no_shadow(c), (i * w, 0))
            strip.save(os.path.join(d, ROW_NAME[rn] + '.png'))
        users = ', '.join(sorted({f'{r}/{n}' for r, n, t in KINDS_OF[bname]}))
        lines.append(f'{bname}: frames {w} x {h} px; rows {", ".join(ROW_NAME[r] for r in e["rows"])}; used by {users}')
    open(os.path.join(folder, 'README.txt'), 'w').write('\n'.join(lines) + '\n')
    print('exported', len(SOURCE), 'bodies to', folder)


def install(folder, only):
    mc = {}
    done = []
    for bname, kinds in KINDS_OF.items():
        if only and bname not in only:
            continue
        d = os.path.join(folder, bname)
        if not os.path.isdir(d):
            continue
        race0, name0, _ = SOURCE[bname]
        _, e0 = cells(race0, name0)
        k0 = int(e0['k']); w, h = int(e0['fw']) // k0, int(e0['fh']) // k0
        rows = {}
        for rn in e0['rows']:
            strip = Image.open(os.path.join(d, ROW_NAME[rn] + '.png')).convert('RGBA')
            rows[rn] = [U.solid(strip.crop((i * w, 0, (i + 1) * w, h))) for i in range(8)]
        cur, _ = cells(race0, name0)
        if all(list(no_shadow(c).getdata()) == list(f.getdata()) for rn in rows for c, f in zip(cur[rn], rows[rn])):
            continue   # (not edited: its sheets and fists stay exactly as they are)
        cfg = I.BODIES[bname]
        ax = (float(e0['ax']) - k0 / 2) / k0
        ay = (float(e0['ay']) - k0 / 2) / k0
        stand = rows['dr'][0].getbbox()
        rx = max(4, round((stand[2] - stand[0]) * 0.34))
        # where the fists are: found on half-size copies of the edited frames, as the installer does
        fists = {}
        if 'skin' in cfg:
            skin = U.SKIN[cfg['skin']]; band = cfg.get('band', (0.42, 0.78)); res = I.RES
            for rn in ('dr', 'ur'):
                fr = rows[rn]
                snap = U.Snapper(U.palette(fr, 3))
                half = [snap(U.halve(f)) for f in fr]
                up_ = lambda g: (((g[0][0] + 0.5) * res - 0.5, (g[0][1] + 0.5) * res - 0.5),
                                 [(x * res + i, y * res + j) for x, y in g[1] for i in range(res) for j in range(res)])
                main = 'left' if rn == 'dr' else cfg.get('ur_hand', 'right')
                off = 'right' if main == 'left' else 'left'
                got = U.fists(half, main, skin, cfg['arm_end'], band)
                if got is None:
                    continue
                fm = [up_(g) for g in got]
                try:
                    fo = [up_(g) for g in U.fists(half, off, skin, cfg['arm_end'], band)]
                except Exception:
                    fo = None
                xs = [g[0][0] for g in fm]
                span = max(xs) - min(xs) or 1
                fists[rn] = (main, fm, fo, [((max(xs) - x) / span) if main == 'right' else 0.0 for x in xs])
        for race, name, tun in kinds:
            m = mc.setdefault(race, man(race))
            for look in ([0, 1, 2] if f'{name}_anim_a1.png' in m['images'] else [0]):
                sfx = f'_a{look}' if look else ''
                e = m['images'][f'{name}_anim{sfx}.png']
                k = int(e['k']); pad = int(e['pad']) // k
                names = e['rows']
                sheet = Image.new('RGBA', ((w + pad) * 8, (h + pad) * len(names)), (0, 0, 0, 0))
                hands = Image.new('RGBA', sheet.size, (0, 0, 0, 0))
                hold = {}
                for ri, rn in enumerate(names):
                    for i, f in enumerate(rows[rn]):
                        fi = U.armor(U.tunic(f, tun) if tun else f, bname, look)
                        sheet.alpha_composite(U.shadow(fi, ax, ay, rx), (i * (w + pad), ri * (h + pad)))
                        if 'hold' in e and rn in fists:
                            main, fm, fo, back = fists[rn]
                            hd = hold.setdefault(rn, {'main': main, 'm': [], 'o': []})
                            (mx, my), blob = fm[i]
                            hd['m'].append([round(mx * k + k / 2, 1), round(my * k + k / 2, 1), round(back[i], 3)])
                            if fo:
                                hd['o'].append([round(fo[i][0][0] * k + k / 2, 1), round(fo[i][0][1] * k + k / 2, 1)])
                            pf = fi.load(); hp = hands.load()
                            for x, y in blob:
                                X, Y = x + i * (w + pad), y + ri * (h + pad)
                                if 0 <= x < w and 0 <= y < h and pf[x, y][3] > 128:
                                    hp[X, Y] = pf[x, y]
                I.up(sheet, k).save(os.path.join(G, 'units', race, f'{name}_anim{sfx}.png'))
                if hold:
                    e['hold'] = {rn: hold.get(rn, e['hold'].get(rn)) for rn in e['hold']}
                    if not look:
                        I.up(hands, k).save(os.path.join(G, 'units', race, f'{name}_hands.png'))
                done.append(f'{race}/{name}_anim{sfx}.png')
    for race, m in mc.items():
        json.dump(m, open(os.path.join(G, 'units', race, 'manifest.json'), 'w'), indent=1)
    print('installed', len(done), 'sheets:', ', '.join(done))


if __name__ == '__main__':
    if len(sys.argv) >= 3 and sys.argv[1] == 'export':
        export(sys.argv[2])
    elif len(sys.argv) >= 3 and sys.argv[1] == 'install':
        install(sys.argv[2], set(sys.argv[3:]))
    else:
        print(__doc__)

# Villager sheets: per race, rows of colour variants (skin x clothes) by columns of walking frames.
import glob, re, json, colorsys, sys
from PIL import Image, ImageDraw
sys.path.insert(0, '/home/claude/fx_in/tools')
B = '/home/claude/fx_in/b1'; G = '/home/claude/realmlings-godot/assets/art/townsfolk'
F = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(B + '/*.png')}
UP = 4

def frames(strip):
    a = strip.getchannel('A').point(lambda v: 255 if v > 40 else 0)
    cols = [any(a.getpixel((x, y)) for y in range(strip.height)) for x in range(strip.width)]
    runs, x = [], 0
    while x < strip.width:
        if cols[x]:
            s = x
            while x < strip.width and cols[x]: x += 1
            runs.append((s, x))
        else: x += 1
    return [strip.crop((s, 0, e, strip.height)) for s, e in runs]

def hsv(p): return colorsys.rgb_to_hsv(p[0]/255, p[1]/255, p[2]/255)
def rgb(h, s, v): r, g, b = colorsys.hsv_to_rgb(h % 1, max(0, min(1, s)), max(0, min(1, v))); return (int(r*255), int(g*255), int(b*255))

# which pixels are skin / clothes, per race
def part(rc, p):
    h, s, v = hsv(p)
    if rc == 'realm':
        if 0.07 <= h <= 0.13 and 0.3 <= s <= 0.45 and v >= 0.9: return 'skin'
        if 0.08 <= h <= 0.13 and 0.25 <= s <= 0.45 and 0.45 <= v < 0.85: return 'cloth'
    if rc == 'swamp':
        if 0.17 <= h <= 0.32 and s >= 0.2 and v >= 0.2: return 'skin'
        if 0.03 <= h <= 0.1 and s >= 0.3 and 0.25 <= v <= 0.55: return 'cloth'
    if rc == 'wood':
        if 0.7 <= h <= 0.92 and s < 0.22 and v >= 0.38: return 'skin'
        if 0.13 <= h <= 0.2 and s >= 0.3 and v >= 0.28: return 'cloth'
    return None

# variants: skin as (hue shift, sat mul, value mul) or a target colour; clothes as a hue to turn to
SKIN = {'realm': ['#f2cc92', '#e3b07c', '#c98d5e', '#9c6a45', '#f6dcbc'],
        'swamp': [(0, 1, 1), (0.03, 1.05, 1.1), (-0.03, 1.0, 0.88), (0.05, 0.9, 1.0), (-0.015, 1.1, 1.05)],
        'wood':  [(0, 1, 1), (0, 1.1, 0.88), (0.02, 1.2, 1.1), (-0.03, 0.9, 0.95), (0.01, 1.0, 1.15)]}
CLOTH = {'realm': [None, 0.0, 0.6, 0.33, 0.78], 'swamp': [None, 0.0, 0.58, 0.12], 'wood': [None, 0.45, 0.33, 0.78]}

def recolor(fr, rc, si, ci):
    out = fr.copy(); px = out.load()
    sk = SKIN[rc][si]; cl = CLOTH[rc][ci]
    for y in range(fr.height):
        for x in range(fr.width):
            p = px[x, y]
            if p[3] < 40: continue
            w = part(rc, p)
            h, s, v = hsv(p)
            if w == 'skin':
                if isinstance(sk, str):
                    th, ts, tv = hsv(tuple(int(sk[i:i+2], 16) for i in (1, 3, 5)))
                    px[x, y] = rgb(th, ts, tv * v / 0.95) + (p[3],)
                else:
                    px[x, y] = rgb(h + sk[0], s * sk[1], v * sk[2]) + (p[3],)
            elif w == 'cloth' and cl is not None:
                px[x, y] = rgb(cl, max(s, 0.35), v) + (p[3],)
    return out

man_all = {}
for rc, n in (('realm', 4), ('swamp', 3), ('wood', 2)):
    frs = frames(Image.open(F[n]).convert('RGBA'))
    fw = max(f.width for f in frs) + 6; fh = max(f.height for f in frs) + 2
    variants = [(si, ci) for si in range(len(SKIN[rc])) for ci in range(len(CLOTH[rc]))]
    sheet = Image.new('RGBA', (fw * len(frs), fh * len(variants)), (0, 0, 0, 0))
    base_y = max(f.getchannel('A').getbbox()[3] for f in frs)
    for vi, (si, ci) in enumerate(variants):
        for fi, fr in enumerate(frs):
            cell = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
            ImageDraw.Draw(cell).ellipse((fw/2 - 5, base_y - 2, fw/2 + 5, base_y + 1), fill=(20, 16, 28, 60))   # shadow
            c = recolor(fr, rc, si, ci)
            cell.alpha_composite(c, (int((fw - fr.width) / 2), 0))
            sheet.alpha_composite(cell, (fi * fw, vi * fh))
    big = sheet.resize((sheet.width * UP, sheet.height * UP), Image.NEAREST)
    big.save(f'{G}/{rc}/px_sheet.png')
    hpx = base_y - min(f.getchannel('A').getbbox()[1] for f in frs)     # figure height in pixels
    scale = hpx / 17.0 * UP                                              # the old townsfolk stood ~17 world units tall
    m = json.load(open(f'{G}/{rc}/manifest.json'))
    m['images']['px_sheet.png'] = {'w': big.width, 'h': big.height, 'ax': fw * UP / 2, 'ay': base_y * UP, 'scale': round(scale, 3),
                                   'fw': fw * UP, 'fh': fh * UP, 'frames': len(frs), 'variants': len(variants), 'pixel': True}
    json.dump(m, open(f'{G}/{rc}/manifest.json', 'w'), indent=2)
    print(rc, len(frs), 'frames', len(variants), 'variants', big.size)

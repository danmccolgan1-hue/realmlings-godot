# Rebuild 4-view standing reference strips (front, 3/4 right, profile right, back) from the installed unit frames.
import sys, os
from PIL import Image
R = sys.argv[1]; OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
UNITS = {'realm': ['d_sword','d_spear','d_club','d_rider','rng_realm','mage_a','mason_a','pioneer_b'],
         'swamp': ['d_sw_axe','d_sw_club','d_sw_spear','d_sw_ogre','mage_a','rng_swamp','mason_a','pioneer_b','thug_a','d_sw_axe_dw','d_sw_club_dw'],
         'wood':  ['d_wd_champ','d_wd_sword','d_wd_spear','d_wd_club','mage_a','rng_wood','mason_a','pioneer_b','wd_elem']}
def block(im):
    px = im.load(); W, H = im.size
    for k in range(6, 1, -1):
        if W % k or H % k: continue
        if all(px[x, y] == px[x - x % k, y - y % k] for y in range(H) for x in range(W)): return k
    return 1
def frame(path):
    im = Image.open(path).convert('RGBA'); k = block(im)
    im = im.resize((im.width // k, im.height // k), Image.NEAREST)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] < 120: px[x, y] = (0, 0, 0, 0)      # drop the added shadow
    return im.crop(im.getbbox())
for race, names in UNITS.items():
    for n in names:
        figs = [frame(f'{R}/assets/art/units/{race}/{n}_{d}.png') for d in ('d0', 'd7', 'd6', 'd3')]
        gap = 6; H = max(f.height for f in figs); W = sum(f.width for f in figs) + gap * 5
        can = Image.new('RGBA', (W, H + 2), (0, 0, 0, 0)); x = gap
        for f in figs: can.alpha_composite(f, (x, H - f.height)); x += f.width + gap
        can.save(f'{OUT}/{race}_{n}.png'); print(race, n, can.size)

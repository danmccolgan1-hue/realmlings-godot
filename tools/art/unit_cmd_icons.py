"""2026-12-04 (2026-12-06: Spells and Back to the army, for an army's spell page): command-card pictures made from the units' own art: Join army (a soldier beside a Mage), Detach
(the Mage walking away), Thugs step out (a Thug walking away) and the Grand Elemental's spell (the Elemental).
Written per race (icons/<race>/cmd_*.png; the Realmlings' in icons/common)."""
import json, os
from PIL import Image
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art')
SOLDIER = {'realm': 'd_sword', 'swamp': 'd_sw_axe', 'wood': 'd_wd_sword'}


def fig(race, name, d):
    p = os.path.join(A, 'units', race, f'{name}_{d}.png')
    im = Image.open(p).convert('RGBA')
    a = im.getchannel('A').point(lambda v: 255 if v > 120 else 0)   # (not the soft shadow)
    im = im.crop(a.getbbox())
    sc = json.load(open(os.path.join(A, 'units', race, 'manifest.json')))['images'][f'{name}_{d}.png']['scale']
    k = 3.0 / sc     # (each to the same size on the map: 3 image pixels a world unit)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.BOX)


CAST_FRAME = {'realm': 3, 'swamp': 3, 'wood': 5}   # (mid-cast: the spell leaving the hand or staff)


def cast_fig(race):
    """The Mage mid-cast, from the cast row of his sheet, at the same size as fig() would give."""
    mf = json.load(open(os.path.join(A, 'units', race, 'manifest.json')))['images']['mage_a_anim.png']
    sheet = Image.open(os.path.join(A, 'units', race, 'mage_a_anim.png')).convert('RGBA')
    fw, fh, pad = mf['fw'], mf['fh'], mf['pad']
    row = mf['rows'].index('cast'); f = CAST_FRAME[race]
    im = sheet.crop((f * (fw + pad), row * (fh + pad), f * (fw + pad) + fw, row * (fh + pad) + fh))
    a = im.getchannel('A').point(lambda v: 255 if v > 120 else 0)
    im.putalpha(Image.composite(im.getchannel('A'), Image.new('L', im.size, 0), a))
    im = im.crop(a.getbbox())
    k = 3.0 / mf['scale']
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.BOX)


def fit(parts, size=88, gap=2):
    h = max(p.height for p in parts); w = sum(p.width for p in parts) + gap * (len(parts) - 1)
    k = (size - 8) / max(h, w)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0)); x = (size - w * k) / 2
    for p in parts:
        q = p.resize((max(1, round(p.width * k)), max(1, round(p.height * k))), Image.BOX)
        out.alpha_composite(q, (int(x), int(size - 4 - q.height)))
        x += (p.width + gap) * k
    return out


def save(race, name, im):
    d = os.path.join(A, 'icons', 'common' if race == 'realm' else race)
    im.save(os.path.join(d, name))


for race in ('realm', 'swamp', 'wood'):
    save(race, 'cmd_join.png', fit([fig(race, SOLDIER[race], 'd1'), fig(race, 'mage_a', 'd1')]))
    save(race, 'cmd_detach.png', fit([fig(race, 'mage_a', 'd3')]))
for race in ('realm', 'swamp'):
    save(race, 'cmd_thugout.png', fit([fig(race, 'thug_a', 'd3')]))
for race in ('realm', 'wood'):
    save(race, 'cmd_gelem.png', fit([fig('wood', 'wd_elem', 'd1')]))
for race in ('realm', 'swamp', 'wood'):
    save(race, 'cmd_spells.png', fit([cast_fig(race)]))
    save(race, 'cmd_armycmds.png', fit([fig(race, SOLDIER[race], 'd1')]))
print('ok')

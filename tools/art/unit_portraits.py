# Unit portraits (icons/<race>/unit_*.png) from the pixel-art units: the whole figure turned three-quarters, 64x64.
import json, os, glob
from PIL import Image
A = '/home/claude/realmlings-godot/assets/art'
ARMY = {'realm': 'd_sword', 'swamp': 'd_sw_axe', 'wood': 'd_wd_sword'}
done = []
for race in ('realm', 'swamp', 'wood'):
    for f in sorted(glob.glob(f'{A}/icons/{race}/unit_*.png')):
        key = os.path.basename(f)[5:-4]
        if key == 'army': key = ARMY[race]
        if key.startswith('m_'):
            d, name = 'common', f'monster_{key}_d2.png'
        else:
            d, name = race, f'{key}_d1.png'
        man = json.load(open(f'{A}/units/{d}/manifest.json'))['images']
        e = man.get(name)
        if e is None or not e.get('pixel'):
            continue
        im = Image.open(f'{A}/units/{d}/{name}').convert('RGBA')
        k = max(1, round(e['scale'] / (e['scale'] / max(1, int(round(im.width / e['w'] * 1)) or 1))))
        # back to one image pixel per art pixel: find the block size the picture was enlarged by
        for b in (6, 5, 4, 3, 2, 1):
            if im.width % b == 0 and im.height % b == 0 and im.resize((im.width // b, im.height // b), Image.NEAREST).resize(im.size, Image.NEAREST).tobytes() == im.tobytes():
                break
        nat = im.resize((im.width // b, im.height // b), Image.NEAREST)
        nat = nat.crop(nat.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox())
        fit = 60 / max(nat.size)
        s = int(fit) if fit >= 1 else fit
        big = nat.resize((max(1, int(nat.width * s)), max(1, int(nat.height * s))), Image.NEAREST)
        out = Image.new('RGBA', (64, 64), (0, 0, 0, 0))
        out.alpha_composite(big, ((64 - big.width) // 2, 64 - big.height - 2))
        out.save(f)
        done.append(f'{race}/{os.path.basename(f)}')
print(len(done), done)

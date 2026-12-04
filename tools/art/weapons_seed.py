"""2026-12-04: makes the editable weapons folder, assets/art/weapons/: one upright picture per weapon (the Armory's
pictures stood upright: they are drawn leaning 45 degrees), the bow, crossbow and sling, and the shields, plus
weapons.json (each weapon's grip as a fraction of its picture, the pose family it is held in, a size multiplier)
and the poses. The game draws these in the units' fists frame by frame (Art.draw_unit), so a picture edited here
shows in the game after Godot re-imports it. Run once; after that the folder is Daniel's to edit (this script does
not overwrite a picture that is already there unless given --force)."""
import json, os, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import unitlib as U

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
A = os.path.join(ROOT, 'assets', 'art')
OUT = os.path.join(A, 'weapons')
UA = '/home/claude/ua'
FAM_POSE = {'pole': 'spear', 'blunt': 'club', 'axe': 'axe', 'sword': 'sword', 'thrust': 'sword'}
GRIP = {'sword': [0.5, 0.86], 'club': [0.5, 0.86], 'axe': [0.45, 0.84], 'spear': [0.5, 0.62], 'bow': [0.55, 0.5],
        'crossbow': [0.3, 0.62], 'sling': [0.5, 0.06], 'shield': [0.5, 0.5]}
# angle: degrees, counter-clockwise from upright; mirror: flip the picture; behind: drawn under the body;
# swing: extra degrees when the hand is swung back (walking away). dr = walking toward you (down-right), ur = away.
POSES = {
    'dr': {'sword': {'angle': -95}, 'club': {'angle': -90}, 'axe': {'angle': -95}, 'spear': {'angle': -30},
           'bow': {'angle': 0}, 'crossbow': {'angle': 0}, 'sling': {'angle': 0}, 'shield': {'angle': 0}},
    'ur': {'sword': {'angle': -25, 'mirror': True, 'swing': 12}, 'club': {'angle': -30, 'mirror': True, 'swing': 12},
           'axe': {'angle': -25, 'swing': 12}, 'spear': {'angle': -30, 'mirror': True}, 'bow': {'angle': 0, 'mirror': True},
           'crossbow': {'angle': 0, 'behind': True}, 'sling': {'angle': 0, 'mirror': True}, 'shield': {'angle': 0, 'mirror': True, 'hide': True}},
}


def upright(icon):
    """An Armory picture (leaning 45 degrees) stood upright: turned smoothly at 4x, shrunk back, hard edges again
    and snapped to its own colours. Most lean right; one that comes out lying down leaned left, so it turns the
    other way."""
    a = _turn(icon, 45)
    return a if a.height >= a.width else _turn(icon, -45)


def _turn(icon, deg):
    big = icon.resize((icon.width * 4, icon.height * 4), Image.NEAREST).rotate(deg, resample=Image.BICUBIC, expand=True)
    b = big.resize((big.width // 4, big.height // 4), Image.BOX)
    px = b.load()
    for y in range(b.height):
        for x in range(b.width):
            c = px[x, y]
            px[x, y] = c[:3] + (255,) if c[3] >= 128 else (0, 0, 0, 0)
    b = U.Snapper(U.palette([icon], 1))(b)
    return b.crop(b.getbbox())


def main(force):
    os.makedirs(OUT, exist_ok=True)
    W = json.load(open(os.path.join(ROOT, 'data', 'web', 'equip.json')))
    meta = {}

    def put(name, im, pose, grip=None, scale=1.0):
        p = os.path.join(OUT, name + '.png')
        if force or not os.path.exists(p):
            im.save(p)
        meta[name] = {'file': name + '.png', 'pose': pose, 'grip': grip or GRIP[pose], 'scale': scale}

    for k, w in W['WEAPONS'].items():
        ic = os.path.join(A, 'icons', 'common', f'gear_weapon_{k}.png')
        if not os.path.exists(ic):
            print('no picture for', k); continue
        put(k, upright(Image.open(ic).convert('RGBA')), FAM_POSE.get(w.get('fam'), 'sword'))
    for name, n in (('bow', 142), ('crossbow', 140), ('sling', 139)):     # (the art model's own, doubled to unit size)
        f = [x for x in os.listdir(UA) if x.endswith(f'-{n}.png')][0]
        im = Image.open(os.path.join(UA, f)).convert('RGBA'); im = im.crop(im.getbbox())
        put(name, im.resize((im.width * 2, im.height * 2), Image.NEAREST), name)
    for k in W['SHIELD_DEFS']:
        ic = os.path.join(A, 'icons', 'common', f'gear_shield_{k}.png')
        if os.path.exists(ic):
            im = Image.open(ic).convert('RGBA'); im = im.crop(im.getbbox())
            put('shield_' + k, im, 'shield', scale=0.75)
    json.dump({'note': 'Weapons drawn in the units\' fists. grip: where the fist holds the picture (0-1 across, 0-1 down); '
                       'pose: which pose in "poses" it is held in; scale: size multiplier. Pictures are upright, '
                       'at the units\' own pixel size.', 'weapons': meta, 'poses': POSES},
              open(os.path.join(OUT, 'weapons.json'), 'w'), indent=1)
    print(len(meta), 'weapons in', OUT)


if __name__ == '__main__':
    main('--force' in sys.argv)

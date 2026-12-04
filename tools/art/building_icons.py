"""2026-12-04: the building pictures in menus and panels (icons/<race>/build_<type>[_l<n>].png, 84x84) remade from
the map's pixel-art buildings (buildings/<race>/<type>_v<n>.png or _lv<n>.png), so the plot menu and the province
panel show the same buildings as the map. Each is the building cut to its own outline, fitted with a 2 px margin."""
import glob, os, re
from PIL import Image

A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art')


def source(race, name):
    m = re.match(r'build_(\w+?)(?:_l(\d))?\.png$', name)
    typ, lv = m.group(1), m.group(2)
    d = os.path.join(A, 'buildings', race)
    for cand in ([f'{typ}_lv{lv or 1}.png'] + [f'{typ}_v{v}.png' for v in range(4)]):
        if os.path.exists(os.path.join(d, cand)):
            return os.path.join(d, cand)
    return None


def icon(src, size):
    im = Image.open(src).convert('RGBA')
    a = im.getchannel('A').point(lambda v: 255 if v > 40 else 0)
    im = im.crop(a.getbbox())
    s = (size - 4) / max(im.size)
    im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.BOX)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return out


if __name__ == '__main__':
    n = 0
    for race in ('realm', 'swamp', 'wood'):
        for f in sorted(glob.glob(os.path.join(A, 'icons', race, 'build_*.png'))):
            src = source(race, os.path.basename(f))
            if src is None:
                print('no map art for', race, os.path.basename(f)); continue
            size = Image.open(f).size[0]
            icon(src, size).save(f); n += 1
    print('written', n)

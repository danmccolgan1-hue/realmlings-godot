"""2026-12-06: Daniel marks which pixels of each house take the nation's colour (its roof, thatch or leaves).

  python3 tools/art/house_roofs.py export <folder>
      Writes <folder>/<race>/house_vN.png (the house at its own pixel size, 18 in all) and beside each
      <folder>/<race>/house_vN roof.png: the same size, transparent, with magenta (#ff00ff) on the pixels the game
      colours now (the installer's guess: the main bright colour in the top part of the picture). Paint more magenta
      where the colour should go, erase it where it shouldn't, keep the picture's size.

  python3 tools/art/house_roofs.py install <folder>
      For every house with a roof mask: its nation-colour copies (house_vN_r<colour>.png) are made again, colouring
      exactly the magenta pixels, light and shade kept (each pixel keeps its brightness against the masked pixels'
      average). The plain house_vN.png is left as it is.
"""
import colorsys, json, os, sys
from PIL import Image

G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art', 'houses')
RACES = ('realm', 'swamp', 'wood')
MAGENTA = (255, 0, 255, 255)


def k_of(im):
    """How many screen pixels one art pixel is (the pictures are their art scaled up by a whole number)."""
    for k in (6, 5, 4, 3, 2):
        if im.width % k or im.height % k:
            continue
        small = im.resize((im.width // k, im.height // k), Image.NEAREST)
        if small.resize(im.size, Image.NEAREST).tobytes() == im.tobytes():
            return k
    return 1


def guess(im, region=0.62):
    """The pixels tools/art/install_map_pixel.py recolor() picks: the main saturated hue in the top part."""
    b = im.getbbox(); top = b[1] + int((b[3] - b[1]) * region)
    px = im.load(); hist = {}
    for y in range(b[1], top):
        for x in range(b[0], b[2]):
            r, g, bl, a = px[x, y]
            if a < 128:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, bl / 255)
            if s > 0.3 and v > 0.25:
                hist[round(h * 36) % 36] = hist.get(round(h * 36) % 36, 0) + 1
    sel = set()
    if not hist:
        return sel
    peak = max(hist, key=hist.get) / 36
    for y in range(b[1], top):
        for x in range(b[0], b[2]):
            r, g, bl, a = px[x, y]
            if a < 128:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, bl / 255)
            if s > 0.22 and min(abs(h - peak), 1 - abs(h - peak)) < 0.07:
                sel.add((x, y))
    return sel


def recolor(im, sel, hex_):
    px = im.load()
    vals = [colorsys.rgb_to_hsv(*[c / 255 for c in px[x, y][:3]])[2] for x, y in sel]
    out = im.copy()
    if not vals:
        return out
    po = out.load(); mv = max(0.01, sum(vals) / len(vals))
    th, ts, tv = colorsys.rgb_to_hsv(*[int(hex_[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    for x, y in sel:
        v = colorsys.rgb_to_hsv(*[c / 255 for c in px[x, y][:3]])[2]
        r, g, b = colorsys.hsv_to_rgb(th, max(ts, 0.15) if ts > 0.05 else ts, max(0.0, min(1.0, tv * v / mv)))
        po[x, y] = (int(r * 255), int(g * 255), int(b * 255), px[x, y][3])
    return out


def base(race, v):
    im = Image.open(os.path.join(G, race, f'house_v{v}.png')).convert('RGBA')
    k = k_of(im)
    return im.resize((im.width // k, im.height // k), Image.NEAREST), k


def export(folder):
    n = 0
    for race in RACES:
        os.makedirs(os.path.join(folder, race), exist_ok=True)
        for v in range(6):
            small, k = base(race, v)
            small.save(os.path.join(folder, race, f'house_v{v}.png'))
            mask = Image.new('RGBA', small.size, (0, 0, 0, 0))
            for p in guess(small):
                mask.putpixel(p, MAGENTA)
            mask.save(os.path.join(folder, race, f'house_v{v} roof.png'))
            n += 1
    open(os.path.join(folder, 'README.txt'), 'w').write(__doc__.split('\n\n')[0] + '\n\n' + __doc__.split('\n\n')[1] + '\n\n'
        'When you are done, ask Claude to install your house roof masks.\n')
    print('exported', n, 'houses to', folder)


def install(folder):
    done = []
    for race in RACES:
        man = json.load(open(os.path.join(G, race, 'manifest.json')))
        for v in range(6):
            mp = os.path.join(folder, race, f'house_v{v} roof.png')
            if not os.path.exists(mp):
                continue
            small, k = base(race, v)
            mask = Image.open(mp).convert('RGBA')
            if mask.size != small.size:
                print('skipped', race, v, ': the mask is', mask.size, 'the house', small.size)
                continue
            mpx = mask.load()
            sel = {(x, y) for y in range(mask.height) for x in range(mask.width)
                   if mpx[x, y][3] > 128 and mpx[x, y][0] > 200 and mpx[x, y][1] < 80 and mpx[x, y][2] > 200
                   and small.getpixel((x, y))[3] > 0}
            if sel == guess(small):
                continue   # (unchanged: the copies stay exactly as they are)
            for name, e in man['images'].items():
                if name.startswith(f'house_v{v}_r') and e.get('roof'):
                    im = recolor(small, sel, e['roof'])
                    im.resize((im.width * k, im.height * k), Image.NEAREST).save(os.path.join(G, race, name))
                    done.append(f'{race}/{name}')
    print('installed', len(done), 'pictures')


if __name__ == '__main__':
    if len(sys.argv) >= 3 and sys.argv[1] in ('export', 'install'):
        (export if sys.argv[1] == 'export' else install)(sys.argv[2])
    else:
        print(__doc__)

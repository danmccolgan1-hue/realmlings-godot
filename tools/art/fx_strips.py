# Effect strips: frame boxes erased, each strip saved with its frame count (assets/art/fx/common/).
import glob, re, json
from PIL import Image
B = '/home/claude/fx_in/b1'; G = '/home/claude/realmlings-godot/assets/art/fx/common'
F = {int(re.search(r'-(\d+)\.png$', f).group(1)): f for f in glob.glob(B + '/*.png')}
def unbox(im, n, is_line):
    px = im.load(); cw = im.width // n
    for c in range(n):
        x0 = c * cw
        for y in range(im.height):
            row = [x for x in range(x0, x0 + cw) if px[x, y][3] > 100 and is_line(px[x, y])]
            if len(row) > cw * 0.5:
                for x in row: px[x, y] = (0, 0, 0, 0)
        for x in range(x0, x0 + cw):
            col = [y for y in range(im.height) if px[x, y][3] > 100 and is_line(px[x, y])]
            if len(col) > im.height * 0.5:
                for y in col: px[x, y] = (0, 0, 0, 0)
    return im
dark = lambda p: sum(p[:3]) < 45
blue = lambda p: abs(p[0] - 146) < 22 and abs(p[1] - 164) < 22 and abs(p[2] - 186) < 22
# name: (picture, frames, world size of a frame's longer side, frames per second)
FX = {'hit': (29, 4, 14, 14), 'slash': (28, 4, 22, 14), 'dust': (27, 6, 26, 10), 'smoke': (19, 6, 14, 8),
      'fire': (25, 6, 12, 10), 'explosion': (22, 6, 60, 12), 'magic': (20, 6, 34, 12), 'projectiles': (23, 4, 12, 0)}
man = {"note": "Effect strips: frames side by side (fw x fh each); world: a frame's longer side in world units.", "images": {}}
for name, (n, frames, world, fps) in FX.items():
    im = Image.open(F[n]).convert('RGBA')
    if name == 'dust':
        unbox(im, frames, dark); px = im.load()
        for _ in range(2):
            for y in range(im.height):
                for x in range(1, im.width - 1):
                    if px[x, y][3] > 100 and dark(px[x, y]) and px[x-1, y][3] < 100 and px[x+1, y][3] < 100: px[x, y] = (0, 0, 0, 0)
    if name == 'slash': unbox(im, frames, blue)
    fw, fh = im.width // frames, im.height
    k = 4
    big = im.resize((im.width * k, im.height * k), Image.NEAREST)
    big.save(f'{G}/{name}.png')
    man['images'][name + '.png'] = {'w': big.width, 'h': big.height, 'ax': fw * k / 2, 'ay': fh * k / 2,
        'scale': round(max(fw, fh) * k / world, 4), 'frames': frames, 'fw': fw * k, 'fh': fh * k, 'fps': fps, 'pixel': True}
json.dump(man, open(f'{G}/manifest.json', 'w'), indent=2)
print('ok')

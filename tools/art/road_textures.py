"""2026-12-06: the gravel road (Gravel Roads) made from the dirt road (assets/art/ground/common/road.png): the same
ruts, the earth turned a pale grey-brown, and small pebbles scattered over it (the same every run).
Writes assets/art/ground/common/road_gravel.png."""
import os, random
from PIL import Image

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art', 'ground', 'common')
src = Image.open(os.path.join(D, 'road.png')).convert('RGBA')
W, H = src.size
out = Image.new('RGBA', (W, H))
px, po = src.load(), out.load()
for y in range(H):
    for x in range(W):
        r, g, b, a = px[x, y]
        lum = 0.3 * r + 0.59 * g + 0.11 * b
        # a pale, grey-brown earth: mostly the dirt's light and shade, little of its red
        k = 0.35
        po[x, y] = (int(lum * (1 - k) + r * k + 38), int(lum * (1 - k) + g * k + 34), int(lum * (1 - k) + b * k + 30), a)
rnd = random.Random(7)
PEBBLES = [(196, 190, 178), (160, 154, 144), (122, 116, 108), (214, 208, 196)]
for _ in range(W * H // 9):
    x, y = rnd.randrange(W), rnd.randrange(H)
    c = rnd.choice(PEBBLES)
    po[x, y] = c + (255,)
    if rnd.random() < 0.35:   # a few pebbles two pixels wide, darker underneath
        po[(x + 1) % W, y] = c + (255,)
        sx, sy = x % W, (y + 1) % H
        r, g, b, a = po[sx, sy]
        po[sx, sy] = (int(r * 0.7), int(g * 0.7), int(b * 0.7), a)
out.save(os.path.join(D, 'road_gravel.png'))
print('ok', W, H)

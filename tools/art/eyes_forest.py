"""2026-12-06: Daniel's Eyes of the Forest marker (tools/art/fx_src/eyes_forest_src.png, drawn on white) made
transparent: the white connected to the picture's edges is taken away (the eye's own white is pale green and stays).
Writes assets/art/marks/common/eyes_forest.png."""
import os
from collections import deque
from PIL import Image

H = os.path.dirname(os.path.abspath(__file__))
im = Image.open(os.path.join(H, 'fx_src', 'eyes_forest_src.png')).convert('RGBA')
W, Ht = im.size
px = im.load()
white = lambda c: c[3] > 0 and min(c[:3]) >= 240
seen = set()
q = deque([(x, y) for x in range(W) for y in (0, Ht - 1)] + [(x, y) for y in range(Ht) for x in (0, W - 1)])
while q:
    x, y = q.popleft()
    if (x, y) in seen or not (0 <= x < W and 0 <= y < Ht) or not white(px[x, y]):
        continue
    seen.add((x, y))
    px[x, y] = (0, 0, 0, 0)
    q.extend([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
im = im.crop(im.getbbox())
im.save(os.path.join(H, '..', '..', 'assets', 'art', 'marks', 'common', 'eyes_forest.png'))
print('ok', im.size, len(seen), 'pixels cleared')

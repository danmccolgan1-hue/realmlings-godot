"""2026-12-04: Death Mountain without its platform: the slab's side faces and outline cut away, and the edge of its top
face dithered out over a band, so the volcano stands straight on the ash ground. Keeps death_mountain_platform.png
(the original) beside it; run again from that."""
import os, shutil
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art', 'landmarks', 'common')
src = os.path.join(D, 'death_mountain_platform.png')
if not os.path.exists(src):
    shutil.copy(os.path.join(D, 'death_mountain.png'), src)
a = np.asarray(Image.open(src).convert('RGBA')).copy()
H, W = a.shape[:2]
rgb = a[..., :3].astype(int)
SIDE = np.array([22, 20, 30])
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
FADE = 30
for x in range(W):
    ys = np.where(a[:, x, 3] > 0)[0]
    if len(ys) == 0:
        continue
    y = ys.max(); n = 0
    # the side face and its outlines, from the bottom up
    while y >= 0 and n < 30 and a[y, x, 3] > 0 and (np.abs(rgb[y, x] - SIDE).sum() < 12 or rgb[y, x].sum() < 40 or (rgb[y, x] == 255).all()):
        a[y, x, 3] = 0; y -= 1; n += 1
    bottom = y
    # the top face's edge: dithered out over FADE pixels (only the flat slab's greys, not the mountain or lava)
    for k in range(FADE):
        yy = bottom - k
        if yy < 0 or a[yy, x, 3] == 0:
            break
        c = rgb[yy, x]
        flat = max(c) < 80 and max(c) - min(c) < 16
        if not flat:
            break
        if BAYER[yy % 4, x % 4] > k / FADE:
            a[yy, x, 3] = 0
Image.fromarray(a).save(os.path.join(D, 'death_mountain.png'))
print('ok')

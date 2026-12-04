"""2026-12-04: Death Mountain (and its small peaks, death_peak.png) without its platform: the slab's side faces and outline cut away, and the edge of its top
face dithered out over a band, so the volcano stands straight on the ash ground. Keeps death_mountain_platform.png
(the original) beside it; run again from that."""
import os, shutil
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art', 'landmarks', 'common')


def strip(name, FADE, side):
    src = os.path.join(D, name + '_platform.png')
    if not os.path.exists(src):
        shutil.copy(os.path.join(D, name + '.png'), src)
    a = np.asarray(Image.open(src).convert('RGBA')).copy()
    H, W = a.shape[:2]
    rgb = a[..., :3].astype(int)
    for x in range(W):
        ys = np.where(a[:, x, 3] > 0)[0]
        if len(ys) == 0:
            continue
        y = ys.max(); n = 0
        while y >= 0 and n < 30 and a[y, x, 3] > 0 and (np.abs(rgb[y, x] - np.array(side)).sum() < 14 or rgb[y, x].sum() < 40 or (rgb[y, x] == 255).all()):
            a[y, x, 3] = 0; y -= 1; n += 1
        bottom = y
        for k in range(FADE):
            yy = bottom - k
            if yy < 0 or a[yy, x, 3] == 0:
                break
            c = rgb[yy, x]
            if not (max(c) < 80 and max(c) - min(c) < 16):
                break
            if BAYER[yy % 4, x % 4] > k / FADE:
                a[yy, x, 3] = 0
    Image.fromarray(a).save(os.path.join(D, name + '.png'))


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
strip('death_mountain', 30, (22, 20, 30))
strip('death_peak', 12, (30, 28, 37))
print('ok')

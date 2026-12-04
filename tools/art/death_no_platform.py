"""2026-12-04: Death Mountain (and its small peaks, death_peak.png) without its platform: the slab's side faces and outline cut away, and the edge of its top
face dithered out over a band, so the volcano stands straight on the ash ground. Keeps death_mountain_platform.png
(the original) beside it; run again from that."""
import os, shutil
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'art', 'landmarks', 'common')


def debone(a):
    """The bones painted out (2026-12-04): their light pixels and a 2-pixel ring round them (the outline) are filled
    from the colours around them, the commonest neighbour each time, so the rock's own pixels close over them."""
    rgb = a[..., :3].astype(int)
    mx = rgb.max(2); mn = rgb.min(2)
    light = (a[..., 3] > 0) & (mx > 120) & ((mx - mn) < 0.36 * mx + 1) & (rgb[..., 0] >= rgb[..., 2]) & ~((rgb[..., 0] > 200) & (rgb[..., 2] < 120))
    from scipy import ndimage
    lab, n = ndimage.label(light, structure=np.ones((3, 3)))
    sizes = ndimage.sum(light, lab, range(1, n + 1))
    bone = np.isin(lab, [i + 1 for i, sz in enumerate(sizes) if sz >= 2])
    hole = ndimage.binary_dilation(bone, iterations=3) & (a[..., 3] > 0)
    H, W = hole.shape
    for _ in range(40):
        if not hole.any():
            break
        new = hole.copy()
        for y, x in zip(*np.where(hole)):
            seen = {}
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if (dy or dx) and 0 <= yy < H and 0 <= xx < W and not hole[yy, xx]:
                        c = tuple(a[yy, xx]) if a[yy, xx, 3] > 0 else (0, 0, 0, 0)
                        seen[c] = seen.get(c, 0) + 1
            if sum(seen.values()) >= 3:
                a[y, x] = max(seen.items(), key=lambda t: t[1])[0]
                new[y, x] = False
        hole = new
    return a


def strip(name, FADE, side):
    src = os.path.join(D, name + '_platform.png')
    if not os.path.exists(src):
        shutil.copy(os.path.join(D, name + '.png'), src)
    a = debone(np.asarray(Image.open(src).convert('RGBA')).copy())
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
